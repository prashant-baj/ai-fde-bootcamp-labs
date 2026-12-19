<#
Session 3, lab 2: build your app in Azure and run it in Azure Container Apps.
Reads .env (written by setup-azure.ps1), deploys, gives the app the model key as a secret,
checks /health and prints the URL. Run it again after every change.

    .\scripts\deploy-azure.ps1 -Group a -Initials pb

Sign in first with: az login
#>
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-e]$')][string]$Group,
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-z]{2,4}$')][string]$Initials,
    [string]$Location = 'eastus2'
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$rg = "rg-fde-group-$Group"
$aoai = "aoai-fde-group-$Group-$Initials"
$app = "app-fde-group-$Group"
$root = Split-Path $PSScriptRoot -Parent

function Step($text) { Write-Host "`n== $text" -ForegroundColor Cyan }
function Invoke-Az { $out = & az.cmd @args; if ($LASTEXITCODE -ne 0) { throw "az $($args -join ' ') failed: read the error above" }; return $out }

Step "Reading .env"
$envFile = Join-Path $root '.env'
if (-not (Test-Path $envFile)) { throw "No .env in $root. Do lab 1 first: setup-azure.ps1 writes it." }
$cfg = @{}
Get-Content $envFile | Where-Object { $_ -match '^\s*[A-Z_]+=' } | ForEach-Object { $k, $v = $_ -split '=', 2; $cfg[$k.Trim()] = $v.Trim() }
foreach ($k in 'AZURE_OPENAI_ENDPOINT', 'AZURE_OPENAI_CHAT_DEPLOYMENT') { if (-not $cfg[$k] -or $cfg[$k] -like '*<*') { throw "$k is missing in .env" } }
if (-not $cfg['AZURE_OPENAI_API_VERSION']) { $cfg['AZURE_OPENAI_API_VERSION'] = '2025-04-01-preview' }
if (-not $cfg['PROMPT_VERSION']) { $cfg['PROMPT_VERSION'] = 'v1' }
Write-Host "endpoint $($cfg['AZURE_OPENAI_ENDPOINT']), deployment $($cfg['AZURE_OPENAI_CHAT_DEPLOYMENT']), prompt $($cfg['PROMPT_VERSION'])"

Step "Signed in as"
Invoke-Az account show --query "{user:user.name, subscription:name}" -o table

Step "Azure CLI extension and providers (first time only, a few minutes)"
Invoke-Az extension add --name containerapp --upgrade --only-show-errors -o none
Invoke-Az provider register --namespace Microsoft.App --wait -o none
Invoke-Az provider register --namespace Microsoft.OperationalInsights --wait -o none
Write-Host "ready"

Step "Build in Azure and deploy $app (5 to 10 minutes the first time)"
Invoke-Az containerapp up --name $app --resource-group $rg --location $Location --source $root `
    --ingress external --target-port 8000 `
    --env-vars "AZURE_OPENAI_ENDPOINT=$($cfg['AZURE_OPENAI_ENDPOINT'])" "AZURE_OPENAI_CHAT_DEPLOYMENT=$($cfg['AZURE_OPENAI_CHAT_DEPLOYMENT'])" `
               "AZURE_OPENAI_API_VERSION=$($cfg['AZURE_OPENAI_API_VERSION'])" "PROMPT_VERSION=$($cfg['PROMPT_VERSION'])"

Step "Give the app the model key, as a secret"
$key = Invoke-Az cognitiveservices account keys list -g $rg -n $aoai --query key1 -o tsv
Invoke-Az containerapp secret set -n $app -g $rg --secrets "aoai-key=$key" -o none
Invoke-Az containerapp update -n $app -g $rg --set-env-vars "AZURE_OPENAI_API_KEY=secretref:aoai-key" -o none
Remove-Variable key
Write-Host "done: the key is stored in the app, not in your code or your folder"

Step "Checking the deployed app"
$fqdn = Invoke-Az containerapp show -n $app -g $rg --query properties.configuration.ingress.fqdn -o tsv
$url = "https://$fqdn"
$healthy = $false
foreach ($i in 1..12) {
    try { $h = Invoke-RestMethod "$url/health" -TimeoutSec 10; Write-Host "health: $($h.status), prompt $($h.prompt_version)"; $healthy = $true; break }
    catch { Start-Sleep -Seconds 10 }
}
if (-not $healthy) { Write-Host "No answer from $url/health yet. Wait a minute and open it in a browser." -ForegroundColor Yellow }

Set-Content -Path (Join-Path $root 'deployed-url.txt') -Value $url -Encoding ascii
Write-Host "`nYour app: $url" -ForegroundColor Green
Write-Host "Call it:  python scripts\try.py --url $url --customer CUST-ACME --email `"Where is 4471?`"" -ForegroundColor Cyan
