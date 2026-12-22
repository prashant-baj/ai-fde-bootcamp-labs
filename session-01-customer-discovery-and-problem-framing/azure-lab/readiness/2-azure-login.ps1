<#
.SYNOPSIS
  Step 2 of 3: sign in to Azure with your vLabs lab account (Windows).
.DESCRIPTION
  Start your lab in the vLabs portal first and keep the lab details page open.
  The script asks for these vLabs fields: loginId, eaTenantId and eaSubscriptionGuid,
  saves them to readiness/lab-config.json, and opens the Microsoft sign-in, where you
  enter loginId and loginpassword (and complete MFA if the lab tenant asks for it).

    powershell -ExecutionPolicy Bypass -File readiness/2-azure-login.ps1
    ...\2-azure-login.ps1 -All          also asks for your group's resource details (for step 3)
    ...\2-azure-login.ps1 -DeviceCode   sign in with a code in a private browser window
    ...\2-azure-login.ps1 -UsePassword  type loginpassword here instead (only for lab tenants
                                        without MFA; tokens from it fail where MFA is required)

  The password is never written to disk.
  Next: python readiness/3-check-azure-access.py
#>
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'lab-config.json'),
    [switch]$All,
    [switch]$DeviceCode,
    [switch]$UsePassword
)

function Stop-WithMessage($msg) { Write-Host $msg -ForegroundColor Red; exit 1 }
function Is-Set($v) { return ($v -and "$v" -notlike '*<*') }

# Ask for a value, showing the saved one as the default (Enter keeps it).
function Ask($cfg, $key, $label, [switch]$Required) {
    $cur = $cfg.$key
    $prompt = if (Is-Set $cur) { "$label [$cur]" } else { $label }
    $val = (Read-Host $prompt).Trim()
    if ($val) { $cfg.$key = $val; return $true }
    if ($Required -and -not (Is-Set $cur)) { Stop-WithMessage "$label is required. Copy it from the vLabs lab details page." }
    return $false
}

Write-Host ''
Write-Host 'Before you continue:' -ForegroundColor Cyan
Write-Host '  1. Open the vLabs portal and START your lab. Wait until it shows as running.'
Write-Host '  2. Keep the lab details page open: you will copy values from it.'
Write-Host '  3. Use the LAB account, never your work account.'
Write-Host ''
$ans = Read-Host 'Is your vLabs lab started and running? (y/n)'
if ($ans -notmatch '^[yY]') { Stop-WithMessage 'Start the lab in the vLabs portal, then run this script again.' }

# Azure CLI, even if this terminal's PATH is stale (common in VS Code after an install)
if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
    $azKnown = @("$env:ProgramFiles\Microsoft SDKs\Azure\CLI2\wbin",
                 "${env:ProgramFiles(x86)}\Microsoft SDKs\Azure\CLI2\wbin",
                 "$env:LOCALAPPDATA\Programs\Microsoft SDKs\Azure\CLI2\wbin") | Where-Object { $_ -and (Test-Path "$_\az.cmd") } | Select-Object -First 1
    if ($azKnown) { $env:Path = "$azKnown;$env:Path"; Write-Host 'Azure CLI found outside this terminal''s PATH; using it for this run. Restart VS Code fully to fix it permanently.' -ForegroundColor Yellow }
    else { Stop-WithMessage 'Azure CLI not found. Run step 1 first.' }
}

# --- Collect the vLabs details --------------------------------------------
if (-not (Test-Path $ConfigPath)) { Copy-Item (Join-Path $PSScriptRoot 'lab-config.example.json') $ConfigPath }
$cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
foreach ($k in @('lab_username')) { if (-not ($cfg.PSObject.Properties.Name -contains $k)) { $cfg | Add-Member -NotePropertyName $k -NotePropertyValue '' } }

Write-Host ''
Write-Host 'Copy these fields from the vLabs lab details page (Enter keeps the value in brackets):' -ForegroundColor Cyan
Write-Host '  loginId, eaTenantId, eaSubscriptionGuid. Keep loginpassword ready for the sign-in window.' -ForegroundColor Cyan
Ask $cfg 'lab_username'    'loginId (lab user name)'    -Required | Out-Null
$secure = if ($UsePassword) { Read-Host 'loginpassword (not saved)' -AsSecureString } else { $null }
Ask $cfg 'tenant_id'       'eaTenantId'                 -Required | Out-Null
Ask $cfg 'subscription_id' 'eaSubscriptionGuid'         -Required | Out-Null
if (-not (Is-Set $cfg.expected_user_domain) -and $cfg.lab_username -match '@(.+)$') { $cfg.expected_user_domain = $Matches[1] }

if ($All) {
    Write-Host ''
    Write-Host "Your group's details, from your programme coordinator's message (Enter skips):" -ForegroundColor Cyan
    $fields = [ordered]@{
        resource_group = 'Resource group'; openai_endpoint = 'Azure OpenAI endpoint (https://...openai.azure.com)'
        chat_deployment = 'Chat deployment name'; embedding_deployment = 'Embedding deployment name'
        search_endpoint = 'AI Search endpoint (https://...search.windows.net)'
        document_intelligence_endpoint = 'Document Intelligence endpoint'
        storage_account = 'Storage account name'; storage_container = 'Storage container'
        acr_name = 'Container registry name'; container_app = 'Container App name'
        devops_org_url = 'Azure DevOps organisation URL (https://dev.azure.com/...)'
        devops_project = 'Azure DevOps project'; devops_repo = 'Your group repository'; devops_pipeline = 'Your group pipeline'
    }
    foreach ($k in $fields.Keys) { Ask $cfg $k $fields[$k] | Out-Null }
}

# Windows PowerShell 5.1 escapes < > ' & as \u003c and so on: write them back as plain characters.
($cfg | ConvertTo-Json -Depth 5) -replace '\\u003c','<' -replace '\\u003e','>' -replace '\\u0027',"'" -replace '\\u0026','&' | Set-Content $ConfigPath -Encoding UTF8
Write-Host "Saved to $ConfigPath (no password)." -ForegroundColor Green

# --- Sign in --------------------------------------------------------------
# A company network that inspects HTTPS makes every Azure CLI call fail with CERTIFICATE_VERIFY_FAILED.
# Check that first, with the Azure CLI's own Python, so nobody is told to check their password.
$azCmdPath = (Get-Command az -ErrorAction SilentlyContinue).Source
$azPython = if ($azCmdPath) { Join-Path (Split-Path (Split-Path $azCmdPath)) 'python.exe' }
if ($azPython -and (Test-Path $azPython)) {
    $probe = "import os,ssl,certifi,urllib.request; ca=os.environ.get('REQUESTS_CA_BUNDLE') or certifi.where(); urllib.request.urlopen('https://login.microsoftonline.com', context=ssl.create_default_context(cafile=ca), timeout=20); print('ok')"
    $eap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $probeOut = (& $azPython -I -c $probe 2>&1) | Out-String
    $ErrorActionPreference = $eap
    if ($probeOut -match 'CERTIFICATE_VERIFY_FAILED|self.signed certificate') {
        Stop-WithMessage "Your network inspects HTTPS traffic, so the Azure CLI does not trust its certificate. Fix it once on this laptop: run .\readiness\0-fix-certificates.ps1, close this terminal and VS Code, open a new terminal, and run this script again."
    }
}

Write-Host ''
Write-Host "Signing in as $($cfg.lab_username) ..." -ForegroundColor Cyan
$signedIn = $false
$plain = if ($secure) { [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)) } else { $null }
if ($UsePassword -and -not $DeviceCode -and $plain) {
    # az.cmd is a batch file: cmd.exe mangles passwords with & | < > ^ % !. Call the CLI's own
    # Python directly (what az.cmd does internally) so the password is passed unchanged.
    $azCmd = (Get-Command az -ErrorAction SilentlyContinue).Source
    $azPy = if ($azCmd) { Join-Path (Split-Path (Split-Path $azCmd)) 'python.exe' }
    if ($azPy -and (Test-Path $azPy) -and $plain -notmatch '"') {
        & $azPy -IBm azure.cli login --username $cfg.lab_username --password=$plain --tenant $cfg.tenant_id --only-show-errors --output none 2>$null
        $signedIn = ($LASTEXITCODE -eq 0)
    } elseif ($plain -notmatch '[&|<>^%!"]') {
        az login --username $cfg.lab_username --password=$plain --tenant $cfg.tenant_id --only-show-errors --output none 2>$null
        $signedIn = ($LASTEXITCODE -eq 0)
    } else {
        Write-Host 'Password has characters the command line cannot pass safely; using interactive sign-in instead.' -ForegroundColor Yellow
    }
    if (-not $signedIn) { Write-Host 'Direct sign-in was not accepted (often because the tenant requires MFA). Opening interactive sign-in.' -ForegroundColor Yellow }
}
$plain = $null; $secure = $null
if (-not $signedIn) {
    Write-Host "Sign in as $($cfg.lab_username) (loginId) with the loginpassword from vLabs, and complete MFA if asked." -ForegroundColor Cyan
    Write-Host "  If a Windows 'Sign in' window lists your own accounts, do NOT pick them: choose 'Work or school account' under 'Use a different account'." -ForegroundColor Cyan
    Write-Host "  In a browser, choose 'Use another account'." -ForegroundColor Cyan
    $loginArgs = @('login', '--tenant', $cfg.tenant_id, '--only-show-errors', '--output', 'none')
    if ($DeviceCode) { $loginArgs += '--use-device-code' }
    & az @loginArgs
    if ($LASTEXITCODE -ne 0) { Stop-WithMessage 'Sign-in failed. If the red text above says CERTIFICATE_VERIFY_FAILED, run .\readiness\0-fix-certificates.ps1 and open a new terminal. Otherwise check the lab user name and password, and that the lab is still running.' }
}

az account set --subscription $cfg.subscription_id 2>$null
if ($LASTEXITCODE -ne 0) { Stop-WithMessage "Signed in, but subscription $($cfg.subscription_id) is not visible to this account. Is the lab still running?" }

$acct = az account show -o json | ConvertFrom-Json
Write-Host ''
Write-Host 'Signed in:' -ForegroundColor Green
Write-Host "  User         : $($acct.user.name)"
Write-Host "  Tenant       : $($acct.tenantId)"
Write-Host "  Subscription : $($acct.name) ($($acct.id))"
if ($acct.user.name -ne $cfg.lab_username) {
    Stop-WithMessage "Signed in as $($acct.user.name), not the lab account $($cfg.lab_username). Run 'az logout', then run this script again with -DeviceCode in a private browser window."
}

if ((Is-Set $cfg.devops_org_url) -and (Is-Set $cfg.devops_project)) {
    az devops configure --defaults organization=$($cfg.devops_org_url) project=$($cfg.devops_project) 2>$null
    if ($LASTEXITCODE -eq 0) { Write-Host "  Azure DevOps : $($cfg.devops_org_url) / $($cfg.devops_project)" }
}

Write-Host ''
if (-not $All) { Write-Host "Before step 3: run this script with -All once, or fill the rest of $ConfigPath, using your programme coordinator's message." -ForegroundColor Yellow }
Write-Host "Next: python $(Join-Path $PSScriptRoot '3-check-azure-access.py')" -ForegroundColor Cyan
