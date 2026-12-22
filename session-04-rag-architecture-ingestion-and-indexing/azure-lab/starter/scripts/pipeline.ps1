<#
Session 4, lab 1: your deployment pipeline, as one script.
The same three stages as the Azure DevOps template (pipelines/azure-pipelines.yml), run from your laptop:

  1. Test    pytest must pass, or nothing is deployed
  2. Deploy  build the image in Azure, run it in Container Apps, keys as secrets
  3. Smoke   /health answers, then every request in smoke.json gets the expected status

    .\scripts\pipeline.ps1 -Group a
    .\scripts\pipeline.ps1 -Group a -SkipDeploy   # tests and smoke test only

Run azure-up.ps1 first in every session: the pipeline deploys to the resources it wrote in .env.
#>
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-e]$')][string]$Group,
    [string]$Initials = '',   # not needed any more; accepted so older commands still work
    [string]$Location = 'eastus2',
    [switch]$SkipDeploy
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
# The Azure CLI prints build logs that Windows' default console encoding cannot show, and then crashes.
$env:PYTHONIOENCODING = 'utf-8'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$rg = "rg-fde-group-$Group"; $app = "app-fde-group-$Group"
$root = Split-Path $PSScriptRoot -Parent
$started = Get-Date

function Stage($n, $text) { Write-Host "`n==== Stage ${n}: $text" -ForegroundColor Cyan }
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
function Fail($why) { Write-Host "`nPIPELINE FAILED: $why" -ForegroundColor Red; exit 1 }

# Settings from .env (the same file the app uses locally)
$envFile = Join-Path $root '.env'
if (-not (Test-Path $envFile)) { Fail "no .env in ${root}: run azure-up.ps1 first" }
$cfg = @{}
Get-Content $envFile | Where-Object { $_ -match '^\s*[A-Z_]+=' } | ForEach-Object { $k, $v = $_ -split '=', 2; $cfg[$k.Trim()] = $v.Trim() }
if (-not $cfg['AZURE_OPENAI_ENDPOINT']) { Fail 'AZURE_OPENAI_ENDPOINT missing from .env: run azure-up.ps1 first' }
$aoai = ([uri]$cfg['AZURE_OPENAI_ENDPOINT']).Host.Split('.')[0]   # the model resource azure-up created

# ---- Stage 1: test
Stage 1 'Test'
Push-Location $root
& python -m pytest -q
$testsPassed = ($LASTEXITCODE -eq 0)
Pop-Location
if (-not $testsPassed) { Fail 'tests failed: nothing was deployed. Fix the tests, then run the pipeline again.' }
Write-Host 'tests passed' -ForegroundColor Green

# ---- Stage 2: build and deploy
if (-not $SkipDeploy) {
    Stage 2 'Build in Azure and deploy (5 to 10 minutes the first time, 2 to 3 after)'
    Invoke-Az extension add --name containerapp --upgrade --only-show-errors -o none
    Invoke-Az provider register --namespace Microsoft.App --wait -o none
    Invoke-Az provider register --namespace Microsoft.OperationalInsights --wait -o none

    $settings = @()
    foreach ($k in 'AZURE_OPENAI_ENDPOINT', 'AZURE_OPENAI_CHAT_DEPLOYMENT', 'AZURE_OPENAI_API_VERSION', 'PROMPT_VERSION',
                   'AZURE_OPENAI_EMBEDDING_DEPLOYMENT', 'EMBEDDING_DIMENSIONS', 'AZURE_SEARCH_ENDPOINT', 'AZURE_SEARCH_INDEX',
                   'DOCUMENT_INTELLIGENCE_ENDPOINT', 'TOP_K') {
        if ($cfg[$k]) { $settings += "$k=$($cfg[$k])" }
    }
    # The registry that builds and stores the image. The app pulls from it with the registry's own
    # login (stored as a Container App secret): lab accounts cannot give the app a role to pull with.
    $acr = Invoke-Az acr list -g $rg --query "[0].name" -o tsv
    if (-not $acr) {
        $acr = "acrfde$Group" + (-join ((97..122) + (48..57) | Get-Random -Count 6 | ForEach-Object { [char]$_ }))
        Invoke-Az acr create -g $rg -n $acr -l $Location --sku Basic --admin-enabled true -o none
        Write-Host "registry $acr created"
    } else {
        Invoke-Az acr update -n $acr --admin-enabled true -o none
    }
    $acrUser = Invoke-Az acr credential show -n $acr --query username -o tsv
    $acrPass = Invoke-Az acr credential show -n $acr --query "passwords[0].value" -o tsv

    # An app made by an earlier run may still be set to pull with a role: switch it to the registry login.
    if (Invoke-Az containerapp list -g $rg --query "[?name=='$app'].name" -o tsv) {
        Invoke-Az containerapp registry set -n $app -g $rg --server "$acr.azurecr.io" --username $acrUser --password $acrPass -o none
    }

    # Streamed straight to the screen, so you can watch the image build in Azure.
    $ErrorActionPreference = 'Continue'
    & az.cmd containerapp up --name $app --resource-group $rg --location $Location --source $root `
        --registry-server "$acr.azurecr.io" --registry-username $acrUser --registry-password $acrPass `
        --ingress external --target-port 8000 --env-vars @settings
    Remove-Variable acrPass
    $deployed = ($LASTEXITCODE -eq 0); $ErrorActionPreference = 'Stop'
    if (-not $deployed) { Fail 'build or deploy failed: read the lines above. Fix it, then run the pipeline again; what already exists is reused.' }

    # Keys as secrets: the deployed app has no az login, and lab accounts cannot give it a role.
    $secrets = @("aoai-key=$(Invoke-Az cognitiveservices account keys list -g $rg -n $aoai --query key1 -o tsv)")
    $refs = @('AZURE_OPENAI_API_KEY=secretref:aoai-key')
    if ($cfg['AZURE_SEARCH_ENDPOINT']) {
        $searchName = ([uri]$cfg['AZURE_SEARCH_ENDPOINT']).Host.Split('.')[0]
        $secrets += "search-key=$(Invoke-Az search admin-key show -g $rg --service-name $searchName --query primaryKey -o tsv)"
        $refs += 'AZURE_SEARCH_KEY=secretref:search-key'
    }
    Invoke-Az containerapp secret set -n $app -g $rg --secrets @secrets -o none
    Invoke-Az containerapp update -n $app -g $rg --set-env-vars @refs -o none
    Remove-Variable secrets
    Write-Host 'deployed; keys stored as Container App secrets' -ForegroundColor Green
} else {
    Write-Host "`n==== Stage 2: Deploy skipped (-SkipDeploy)" -ForegroundColor Yellow
}

# ---- Stage 3: smoke test
Stage 3 'Smoke test'
# Wait until the newest revision (with this run's settings and secrets) is the one serving traffic.
foreach ($i in 1..24) {
    $rev = Invoke-Az containerapp show -n $app -g $rg --query "[properties.latestRevisionName, properties.latestReadyRevisionName]" -o tsv
    $rev = @(("$rev" -split '\s+') | Where-Object { $_ })   # tsv gives the two names on one line or two
    if ($rev.Count -eq 2 -and $rev[0] -eq $rev[1]) { Write-Host "serving revision $($rev[0])"; break }
    if ($i -eq 1) { Write-Host -NoNewline 'waiting for the new revision ' }
    Write-Host -NoNewline '.'; Start-Sleep -Seconds 5
}
$fqdn = Invoke-Az containerapp show -n $app -g $rg --query properties.configuration.ingress.fqdn -o tsv
$url = "https://$fqdn"
$healthy = $false
foreach ($i in 1..12) {
    try { $h = Invoke-RestMethod "$url/health" -TimeoutSec 10; Write-Host "GET /health: $($h.status), prompt $($h.prompt_version)"; $healthy = $true; break }
    catch { Start-Sleep -Seconds 10 }
}
if (-not $healthy) { Fail "$url/health did not answer within two minutes" }

$smokeFile = Join-Path $root 'smoke.json'
$failures = 0
if (Test-Path $smokeFile) {
    foreach ($t in (Get-Content $smokeFile -Raw | ConvertFrom-Json)) {
        $status = 0; $text = ''
        try {
            $r = Invoke-WebRequest -Uri "$url$($t.path)" -Method Post -ContentType 'application/json' `
                -Body ($t.body | ConvertTo-Json -Depth 10 -Compress) -TimeoutSec 90 -UseBasicParsing
            $status = [int]$r.StatusCode; $text = $r.Content
        } catch {
            if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
            if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $text = $_.ErrorDetails.Message }
        }
        $ok = ($status -eq [int]$t.expect)
        if ($ok -and $t.contains -and ($text -notmatch [regex]::Escape($t.contains))) { $ok = $false }
        if (-not $ok) { $failures++ }
        $what = if ($t.contains) { "status $($t.expect) and '$($t.contains)'" } else { "status $($t.expect)" }
        Write-Host ("{0}  {1}  {2}: got {3}, expected {4}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $t.name, $t.path, $status, $what)
        if (-not $ok -and $text) { Write-Host "      the app said: $($text.Substring(0, [math]::Min(400, $text.Length)))" -ForegroundColor Yellow }
    }
} else {
    Write-Host 'no smoke.json: only /health was checked. Copy smoke.example.json to smoke.json and add your own requests.' -ForegroundColor Yellow
}
if ($failures -gt 0) { Fail "$failures smoke request(s) failed. The new version is live: fix it and run the pipeline again." }

Set-Content -Path (Join-Path $root 'deployed-url.txt') -Value $url -Encoding ascii
$mins = [math]::Round(((Get-Date) - $started).TotalMinutes, 1)
Write-Host "`nPIPELINE PASSED in $mins min. Your app: $url" -ForegroundColor Green
