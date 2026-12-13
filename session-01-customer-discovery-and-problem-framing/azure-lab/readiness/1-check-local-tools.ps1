<#
.SYNOPSIS
  Step 1 of 3: local tooling check (Windows).
.DESCRIPTION
  Checks the tools and network access the labs need. Changes nothing on your machine.
  Run from the repository root:
    powershell -ExecutionPolicy Bypass -File readiness/1-check-local-tools.ps1
  Next: readiness/2-azure-login.ps1
#>

$results = @()
function Add-Result($Check, $Status, $Detail) {
    $script:results += [pscustomobject]@{ Check = $Check; Status = $Status; Detail = $Detail }
}

function Test-Tool($Name, $Command, $Required, $Hint) {
    if (Get-Command $Command -ErrorAction SilentlyContinue) {
        $ver = (& $Command --version 2>$null | Select-Object -First 1)
        Add-Result $Name 'PASS' "$ver"
        return $true
    }
    if ($Required) { Add-Result $Name 'FAIL' $Hint } else { Add-Result $Name 'WARN' $Hint }
    return $false
}

# --- Tools ---------------------------------------------------------------
Test-Tool 'git'     'git'  $true  'Install Git for Windows: https://git-scm.com/download/win' | Out-Null
Test-Tool 'VS Code' 'code' $false 'Recommended editor: https://code.visualstudio.com' | Out-Null

# Python 3.11+ with venv
$py = $null
foreach ($c in @('python', 'py')) { if (Get-Command $c -ErrorAction SilentlyContinue) { $py = $c; break } }
if ($py) {
    $v = & $py -c "import sys;print('%d.%d.%d' % sys.version_info[:3])" 2>$null
    $parts = $v.Split('.')
    if ([int]$parts[0] -eq 3 -and [int]$parts[1] -ge 11) { Add-Result 'Python 3.11+' 'PASS' "Python $v ($py)" }
    else { Add-Result 'Python 3.11+' 'FAIL' "Found $v. Install 3.11 or later: https://www.python.org/downloads/" }
    if ((& $py -c "import venv; print('ok')" 2>$null) -eq 'ok') { Add-Result 'Python venv' 'PASS' 'venv module available' }
    else { Add-Result 'Python venv' 'FAIL' 'The venv module is missing from this Python install.' }
} else {
    Add-Result 'Python 3.11+' 'FAIL' 'Python not found. Install 3.11 or later: https://www.python.org/downloads/'
}

# Azure CLI and the Azure DevOps extension.
# VS Code terminals keep the PATH from when VS Code was started, so a CLI installed later
# is missing there until VS Code is fully restarted. Detect that case and say so.
$azKnown = @("$env:ProgramFiles\Microsoft SDKs\Azure\CLI2\wbin\az.cmd",
             "${env:ProgramFiles(x86)}\Microsoft SDKs\Azure\CLI2\wbin\az.cmd",
             "$env:LOCALAPPDATA\Programs\Microsoft SDKs\Azure\CLI2\wbin\az.cmd") | Where-Object { $_ -and (Test-Path $_) }
if (-not (Get-Command az -ErrorAction SilentlyContinue) -and $azKnown) {
    $azDir = Split-Path ($azKnown | Select-Object -First 1)
    $env:Path = "$azDir;$env:Path"   # for this run only
    $hint = if ($env:TERM_PROGRAM -eq 'vscode') { 'Installed, but not on the PATH of this VS Code terminal. Close ALL VS Code windows and reopen VS Code.' }
            else { 'Installed, but not on PATH in this terminal. Open a new terminal.' }
    Add-Result 'Azure CLI on PATH' 'WARN' $hint
}
if (Test-Tool 'Azure CLI' 'az' $true 'Required from session 3. Ask your IT team to install it: https://learn.microsoft.com/cli/azure/install-azure-cli-windows') {
    $ext = az extension list --query "[?name=='azure-devops'].version" -o tsv 2>$null
    if ($ext) { Add-Result 'az devops extension' 'PASS' "version $ext" }
    else { Add-Result 'az devops extension' 'FAIL' 'Run: az extension add --name azure-devops' }
}

# --- Network -------------------------------------------------------------
$hosts = @(
    @{ Name = 'GitHub';                 Url = 'https://github.com' },
    @{ Name = 'Python packages';        Url = 'https://pypi.org/simple/openai/' },
    @{ Name = 'Package downloads';      Url = 'https://files.pythonhosted.org' },
    @{ Name = 'Microsoft sign-in';      Url = 'https://login.microsoftonline.com' },
    @{ Name = 'Azure portal';           Url = 'https://portal.azure.com' },
    @{ Name = 'Azure Resource Manager'; Url = 'https://management.azure.com' },
    @{ Name = 'Microsoft Foundry';      Url = 'https://ai.azure.com' },
    @{ Name = 'Azure DevOps';           Url = 'https://dev.azure.com' }
)
foreach ($h in $hosts) {
    try {
        Invoke-WebRequest -Uri $h.Url -Method Head -TimeoutSec 15 -UseBasicParsing -ErrorAction Stop | Out-Null
        Add-Result "Reach $($h.Name)" 'PASS' $h.Url
    } catch {
        # Any HTTP response (even 401/403/405) proves the host is reachable.
        if ($_.Exception.Response) { Add-Result "Reach $($h.Name)" 'PASS' "$($h.Url) (HTTP response received)" }
        else { Add-Result "Reach $($h.Name)" 'FAIL' "$($h.Url) not reachable. Check proxy or firewall." }
    }
}

# --- Report --------------------------------------------------------------
$results | Format-Table -AutoSize -Wrap
$fails = ($results | Where-Object Status -eq 'FAIL').Count
$warns = ($results | Where-Object Status -eq 'WARN').Count
if ($fails -gt 0) {
    Write-Host "$fails check(s) failed. Fix these, then run this script again." -ForegroundColor Red
    exit 1
}
if ($warns -gt 0) { Write-Host "Local tools ready, with $warns warning(s)." -ForegroundColor Yellow }
else { Write-Host 'Local tools ready.' -ForegroundColor Green }
Write-Host 'Next: start your lab in the vLabs portal, then run readiness/2-azure-login.ps1'
