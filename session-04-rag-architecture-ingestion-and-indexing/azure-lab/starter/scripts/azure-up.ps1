<#
Start of every session: bring your Azure resources up and write .env. Safe to run again at any time.

    .\scripts\azure-up.ps1 -Group a -Initials pb            # every session, first thing
    .\scripts\azure-up.ps1 -Group a -Initials pb -Ingest    # also rebuild your index from data/docs

The lab subscription is cleared between sessions, so this script creates what is missing and keeps
what is there:

  Resource group           rg-fde-group-<g>
  Model resource           aoai-fde-group-<g>-<initials>-<run>    deployments: chat, embed
  Search service (Free)    srch-fde-group-<g>-<initials>-<run>    Entra sign-in on, so no key on your laptop
  Document Intelligence    docint-fde-group-<g>-<initials>-<run>  (skip with -SkipDocIntel)

<run> is four new characters each time a resource is created. A brand-new name has never been
looked up by your laptop or router, so no old "does not exist" answer can be cached anywhere.
You never type these names: the script writes them into .env.

Before it says READY, it waits until public DNS answers for every name, and then checks the model.
Sign in first:  az config set core.enable_broker_on_windows=false ; az login
#>
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-e]$')][string]$Group,
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-z]{2,4}$')][string]$Initials,
    [string]$Location = 'eastus2',
    [ValidateSet('free', 'basic')][string]$SearchSku = 'free',
    [string[]]$SearchRegions = @('eastus', 'centralus', 'westus2', 'westus3', 'southcentralus', 'canadacentral'),
    [switch]$SkipDocIntel,
    [switch]$Ingest
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
# The Azure CLI prints build logs that Windows' default console encoding cannot show, and then crashes.
$env:PYTHONIOENCODING = 'utf-8'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$root = Split-Path $PSScriptRoot -Parent
$envFile = Join-Path $root '.env'
$rg = "rg-fde-group-$Group"
$prefix = "fde-group-$Group-$Initials"
$started = Get-Date

function Step($text) { Write-Host "`n==== $text" -ForegroundColor Cyan }
function Invoke-Az {
    # Runs az; on failure shows Azure's own message and, for an MFA prompt, the exact sign-in fix.
    $ErrorActionPreference = 'Continue'   # az writes warnings to stderr; Windows PowerShell must not stop on them
    $all = & az.cmd @args 2>&1
    $code = $LASTEXITCODE
    $errs = @($all | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] } | ForEach-Object { $_.ToString() })
    $outs = @($all | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
    if ($code -eq 0) { if ($outs.Count -eq 1) { return $outs[0] }; return $outs }
    $text = ($errs + $outs) -join "`n"
    $what = "az $($args[0..2] -join ' ')"
    if ($text -match 'AADSTS50076|AADSTS50079|AADSTS130507|AADSTS700082|AADSTS50173|claims-challenge|InteractionRequired|multi-factor|authenticate interactively') {
        $login = ($text -split "`n" | Where-Object { $_ -match '^\s*az login ' } | Select-Object -First 1)
        if (-not $script:MfaDone -and $login -match '--tenant "?([^" ]+)"?.*--scope "?([^" ]+)"?') {
            # Azure wants a fresh sign-in (MFA, or an expired access pass): sign in again as it asks, then retry once.
            $script:MfaDone = $true
            $loginArgs = @('login', '--tenant', $Matches[1], '--scope', $Matches[2], '-o', 'none')
            if ($login -match '--claims-challenge "?([^" ]+)"?') { $loginArgs += @('--claims-challenge', $Matches[1]) }
            Write-Host "`n$what needs a fresh sign-in. A browser opens: sign in as your lab user and approve in Microsoft Authenticator." -ForegroundColor Yellow
            & az.cmd logout 2>$null | Out-Null
            & az.cmd @loginArgs
            if ($LASTEXITCODE -eq 0) { Write-Host 'signed in with MFA; carrying on' -ForegroundColor Green; return (Invoke-Az @args) }
        }
        Write-Host "`n$what needs a fresh sign-in with MFA. Run these, approve in Microsoft Authenticator, then run this script again:" -ForegroundColor Yellow
        Write-Host '  az logout'
        if ($login) { Write-Host "  $($login.Trim())" } else { Write-Host '  az login' }
        throw "$what stopped: MFA sign-in needed (see above)."
    }
    Write-Host "`n$text" -ForegroundColor Red
    if ($text -match 'CERTIFICATE_VERIFY_FAILED|self.signed certificate') {
        throw "$what failed: your network inspects HTTPS traffic. Run session 1's readiness\0-fix-certificates.ps1 once, open a new terminal, and run this again."
    }
    throw "$what failed: Azure's message is printed above."
}
function Try-Az { $ErrorActionPreference = 'Continue'; $out = & az.cmd @args 2>$null; if ($LASTEXITCODE -ne 0) { return $null }; return $out }
function Test-Az { $ErrorActionPreference = 'Continue'; & az.cmd @args 2>$null | Out-Null; return ($LASTEXITCODE -eq 0) }
function New-Run { -join ((97..122) + (48..57) | Get-Random -Count 4 | ForEach-Object { [char]$_ }) }

function Find-Existing($kind, $listArgs, $query = "[].name") {
    # The resource of this kind for you in the resource group, whatever its <run> suffix.
    $names = Try-Az @listArgs -g $rg --query $query -o tsv
    return ($names | Where-Object { $_ -eq "$kind-$prefix" -or $_ -like "$kind-$prefix-*" } | Select-Object -First 1)
}

function Test-PublicDns($hostName) {
    # Ask public DNS over HTTPS, never this laptop's own resolver, so nothing wrong gets cached here.
    # Returns 'yes', 'no', or 'blocked' when neither service can be reached (common on company networks).
    $reached = $false
    foreach ($url in "https://dns.google/resolve?name=$hostName&type=A", "https://cloudflare-dns.com/dns-query?name=$hostName&type=A") {
        try {
            $r = Invoke-RestMethod $url -Headers @{ accept = 'application/dns-json' } -TimeoutSec 10
            $reached = $true
            if ($r.Status -eq 0 -and $r.Answer) { return 'yes' }
        } catch { }
    }
    if ($reached) { return 'no' } else { return 'blocked' }
}

$script:DnsWaited = $false
function Wait-PublicDns($hostName) {
    if ($script:DnsWaited) { return }   # public DNS is blocked here and we already gave Azure time
    Write-Host -NoNewline "waiting for $hostName in public DNS "
    foreach ($i in 1..48) {
        $state = Test-PublicDns $hostName
        if ($state -eq 'yes') { Write-Host ' ok' -ForegroundColor Green; return }
        if ($state -eq 'blocked') {
            # This network blocks public DNS over HTTPS, so it cannot be asked. Give Azure's DNS time
            # instead; check_model.py below retries if the name is still not there.
            Write-Host ''
            Write-Host 'public DNS cannot be reached from this network: waiting 90 seconds for Azure instead' -ForegroundColor Yellow
            Start-Sleep -Seconds 90
            $script:DnsWaited = $true
            return
        }
        Write-Host -NoNewline '.'; Start-Sleep -Seconds 5
    }
    Write-Host ''
    throw "$hostName is not in public DNS after 4 minutes. Run this script again; it keeps what exists."
}

# ---- 0. Signed in?
Step 'Signed in as'
$who = Try-Az account show --query "{user:user.name, subscription:name}" -o tsv
if (-not $who) { throw 'Not signed in. Run: az config set core.enable_broker_on_windows=false ; az login' }
Write-Host $who
# A cached sign-in can look fine and still be expired: ask for a token now, so any re-sign-in happens here.
Invoke-Az account get-access-token --query expiresOn -o tsv | Out-Null
$run = New-Run

# ---- 1. Resource group
Step "1/5 Resource group $rg"
if ((Invoke-Az group exists -n $rg) -eq 'true') { Write-Host 'there, kept' }
else { Invoke-Az group create -n $rg -l $Location --tags programme=fde group=$Group -o none; Write-Host 'created' }

# ---- 2. Model resource with chat and embed
Step '2/5 Model resource and deployments'
$aoai = Find-Existing 'aoai' @('cognitiveservices', 'account', 'list')
if ($aoai) { Write-Host "$aoai there, kept" }
else {
    $aoai = "aoai-$prefix-$run"
    Invoke-Az cognitiveservices account create -g $rg -n $aoai -l $Location --kind OpenAI --sku S0 --custom-domain $aoai --yes -o none
    Write-Host "$aoai created"
}
$deployments = Try-Az cognitiveservices account deployment list -g $rg -n $aoai --query "[].name" -o tsv
foreach ($d in @(
        @{ name = 'chat'; model = 'gpt-5.4-mini'; version = '2026-03-17'; skus = @('GlobalStandard') },
        @{ name = 'embed'; model = 'text-embedding-3-small'; version = '1'; skus = @('GlobalStandard', 'Standard') })) {
    if ($deployments -contains $d.name) { Write-Host "deployment $($d.name) there, kept"; continue }
    $done = $false
    foreach ($sku in $d.skus) {
        foreach ($cap in 10, 1) {
            if (Test-Az cognitiveservices account deployment create -g $rg -n $aoai --deployment-name $d.name `
                    --model-name $d.model --model-version $d.version --model-format OpenAI --sku-name $sku --sku-capacity $cap -o none) { $done = $true; Write-Host "deployment $($d.name) created ($($d.model), $sku, capacity $cap)"; break }
        }
        if ($done) { break }
    }
    if (-not $done) { throw "Could not create deployment '$($d.name)'. Tell your programme coordinator; then run this script again." }
}
$aoaiEndpoint = Invoke-Az cognitiveservices account show -g $rg -n $aoai --query properties.endpoint -o tsv

# ---- 3. Search service, keyless
Step "3/5 Azure AI Search ($SearchSku)"
# Yours, in any state: a Free service still being set up counts against the one-per-subscription quota.
$search = Find-Existing 'srch' @('search', 'service', 'list')
if ($search) {
    $state = Try-Az search service show -g $rg -n $search --query provisioningState -o tsv
    if ($state -eq 'provisioning') {
        Write-Host -NoNewline "$search is still being set up by Azure "
        foreach ($i in 1..60) {
            Start-Sleep -Seconds 10; Write-Host -NoNewline '.'
            $state = Try-Az search service show -g $rg -n $search --query provisioningState -o tsv
            if ($state -ne 'provisioning') { break }
        }
        Write-Host ''
    }
    if ($state -eq 'failed') {
        Write-Host "$search failed to set up; deleting it so a new one can be made" -ForegroundColor Yellow
        Invoke-Az search service delete -g $rg -n $search --yes -o none | Out-Null
        $search = $null
    } elseif ($state -ne 'succeeded') {
        throw "$search is '$state' after 10 minutes. Run this script again in a few minutes."
    } else { Write-Host "$search there, kept" }
}
if ($search) { }
else {
    $search = "srch-$prefix-$run"
    # Free search capacity runs out region by region. The index can live in another region than the
    # model: try yours first, then nearby ones, until one has room.
    $regions = @($Location) + @($SearchRegions | Where-Object { $_ -ne $Location })
    $made = $false
    foreach ($region in $regions) {
        $search = "srch-$prefix-$(New-Run)"   # a fresh name per attempt, so a failed attempt never blocks the next
        $ErrorActionPreference = 'Continue'
        $out = & az.cmd search service create -g $rg -n $search --sku $SearchSku --location $region --partition-count 1 --replica-count 1 `
            --auth-options aadOrApiKey --aad-auth-failure-mode http401WithBearerChallenge -o none 2>&1
        $code = $LASTEXITCODE; $ErrorActionPreference = 'Stop'
        $text = ($out | ForEach-Object { $_.ToString() }) -join "`n"
        if ($code -eq 0) { $made = $true; Write-Host "created in $region"; break }
        if ($text -match 'InsufficientResourcesAvailable|out of the resources|not available in|NotAvailableForSubscription|LocationNotAvailable|RequestDisallowedByPolicy') {
            Write-Host "no room for a $SearchSku search service in $region; trying the next region" -ForegroundColor Yellow
            continue
        }
        Write-Host $text -ForegroundColor Red
        if ($text -match 'free|quota|limit') {
            $others = Try-Az search service list --query "[?sku.name=='free'].{name:name, group:resourceGroup, state:provisioningState}" -o tsv
            if ($others) { Write-Host "Free search services already in this subscription:`n$others" -ForegroundColor Yellow }
            throw 'Search service not created: the subscription already has its one Free search service (listed above, if Azure shows it). If it is yours in rg-fde-group-' + $Group + ', run this script again in a few minutes; if not, tell your programme coordinator. Do not use -SearchSku basic yourself: it costs money.'
        }
        throw "Search service not created in $region`: Azure's message is above."
    }
    if (-not $made) { throw "No region had room for a $SearchSku search service ($($regions -join ', ')). Try again in a few minutes, or tell your programme coordinator." }
    Write-Host "$search created, Entra sign-in on"
}
# Make sure Entra sign-in is on, also for a service created by an older script.
$searchKey = ''
if (-not (Test-Az search service update -g $rg -n $search --auth-options aadOrApiKey --aad-auth-failure-mode http401WithBearerChallenge -o none)) {
    Write-Host 'Entra sign-in could not be turned on for search: using its key in .env instead' -ForegroundColor Yellow
    $searchKey = Invoke-Az search admin-key show -g $rg --service-name $search --query primaryKey -o tsv
}
$searchEndpoint = "https://$search.search.windows.net"

# ---- 4. Document Intelligence
$docintEndpoint = ''; $docintKey = ''
if ($SkipDocIntel) { Step '4/5 Document Intelligence skipped: PDFs use the text-only fallback' }
else {
    Step '4/5 Document Intelligence'
    $docint = Find-Existing 'docint' @('cognitiveservices', 'account', 'list')
    if ($docint) { Write-Host "$docint there, kept" }
    else {
        $docint = "docint-$prefix-$run"
        $made = $false
        foreach ($sku in 'F0', 'S0') {
            if (Test-Az cognitiveservices account create -g $rg -n $docint -l $Location --kind FormRecognizer --sku $sku --custom-domain $docint --yes -o none) { $made = $true; Write-Host "$docint created ($sku)"; break }
        }
        if (-not $made) { $docint = $null; Write-Host 'not created: index text documents first; record scans as a known issue' -ForegroundColor Yellow }
    }
    if ($docint) {
        $docintEndpoint = Invoke-Az cognitiveservices account show -g $rg -n $docint --query properties.endpoint -o tsv
        $docintKey = Invoke-Az cognitiveservices account keys list -g $rg -n $docint --query key1 -o tsv   # no role for it yet
    }
}

# ---- 5. Public DNS for every name, then .env
Step '5/5 Waiting for the names, then writing .env'
$hosts = @(([uri]$aoaiEndpoint).Host, ([uri]$searchEndpoint).Host)
if ($docintEndpoint) { $hosts += ([uri]$docintEndpoint).Host }
foreach ($h in $hosts) { Wait-PublicDns $h }

$old = @{}
if (Test-Path $envFile) {
    Copy-Item $envFile "$envFile.bak" -Force
    Get-Content $envFile | Where-Object { $_ -match '^\s*[A-Z_]+=' } | ForEach-Object { $k, $v = $_ -split '=', 2; $old[$k.Trim()] = $v.Trim() }
}
$managed = [ordered]@{
    AZURE_OPENAI_ENDPOINT             = $aoaiEndpoint
    AZURE_OPENAI_CHAT_DEPLOYMENT      = 'chat'
    AZURE_OPENAI_API_VERSION          = '2025-04-01-preview'
    AZURE_OPENAI_EMBEDDING_DEPLOYMENT = 'embed'
    EMBEDDING_DIMENSIONS              = $(if ($old['EMBEDDING_DIMENSIONS']) { $old['EMBEDDING_DIMENSIONS'] } else { '512' })
    AZURE_SEARCH_ENDPOINT             = $searchEndpoint
    AZURE_SEARCH_INDEX                = $(if ($old['AZURE_SEARCH_INDEX']) { $old['AZURE_SEARCH_INDEX'] } else { "group-$Group-index" })
    DOCUMENT_INTELLIGENCE_ENDPOINT    = $docintEndpoint
    DOCUMENT_INTELLIGENCE_KEY         = $docintKey
}
if ($searchKey) { $managed['AZURE_SEARCH_KEY'] = $searchKey }
$dropped = @('AZURE_OPENAI_API_KEY', 'AZURE_SEARCH_KEY')   # keyless now: your az login is the credential
$keep = @()
if (Test-Path $envFile) {
    $keep = @(Get-Content $envFile | Where-Object {
        $line = $_
        -not (@($managed.Keys) + $dropped | Where-Object { $line -match "^\s*#?\s*$_=" }) -and $line -notmatch '^# (Written by azure-up|Session 4: retrieval)'
    })
}
if (-not (@($keep) -match '^PROMPT_VERSION=')) { $keep += 'PROMPT_VERSION=v1' }
$lines = @("# Written by azure-up.ps1 on $(Get-Date -Format 'yyyy-MM-dd HH:mm'). Never commit, paste or screenshot this file.")
foreach ($k in $managed.Keys) { $lines += "$k=$($managed[$k])" }
$lines += @($keep | Where-Object { $_.Trim() -ne '' })
Set-Content -Path $envFile -Value $lines -Encoding ascii
Remove-Variable docintKey, searchKey
Write-Host ".env written (old copy: .env.bak)"

# ---- Checks, and the index if asked
$py = Join-Path $root '.venv\Scripts\python.exe'
if (-not (Test-Path $py)) { $py = 'python' }
if (Test-Path (Join-Path $root 'scripts\check_model.py')) {
    Step 'Checking the model (a new deployment can take two or three minutes to answer)'
    $ok = $false
    foreach ($i in 1..6) {
        & $py (Join-Path $root 'scripts\check_model.py')
        if ($LASTEXITCODE -eq 0) { $ok = $true; break }
        Write-Host 'trying again in 30 seconds...' -ForegroundColor Yellow; Start-Sleep -Seconds 30
    }
    if (-not $ok) { throw 'The model did not answer. Read the FAIL line above; then run this script again.' }
}
if ($Ingest) {
    if (Test-Path (Join-Path $root 'retrieval\ingest.py')) {
        Step 'Rebuilding the index from data/docs'
        Push-Location $root
        & $py -m retrieval.ingest --source data/docs --recreate
        $ingested = ($LASTEXITCODE -eq 0)
        Pop-Location
        if (-not $ingested) { throw 'Ingestion failed: read the error above.' }
    } else { Write-Host 'No retrieval/ folder yet: -Ingest skipped.' -ForegroundColor Yellow }
}

$mins = [math]::Round(((Get-Date) - $started).TotalMinutes, 1)
Write-Host "`nREADY in $mins min." -ForegroundColor Green
Write-Host "  model   $aoaiEndpoint  (chat, embed)"
Write-Host "  search  $searchEndpoint  (index: $($managed['AZURE_SEARCH_INDEX']))"
if ($docintEndpoint) { Write-Host "  docint  $docintEndpoint" }
if (-not $Ingest -and (Test-Path (Join-Path $root 'retrieval\ingest.py'))) {
    Write-Host "`nYour index is empty after a clean start. Rebuild it: .\scripts\azure-up.ps1 -Group $Group -Initials $Initials -Ingest" -ForegroundColor Yellow
}
