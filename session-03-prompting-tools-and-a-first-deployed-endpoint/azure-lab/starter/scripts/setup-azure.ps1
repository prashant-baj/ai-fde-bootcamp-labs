<#
Session 3, step 0a: create your group's resource group, Azure OpenAI resource and chat deployment,
then write .env. Safe to run again: anything that exists is kept, and an old .env is saved as .env.bak.

    .\scripts\setup-azure.ps1 -Group a -Initials pb
    .\scripts\setup-azure.ps1 -Group a -Initials pb -WithKey   # also put the API key in .env (fallback only)

Sign in first with: az login
#>
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-e]$')][string]$Group,
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-z]{2,4}$')][string]$Initials,
    [string]$Location = 'eastus2',
    [string]$Model = 'gpt-5.4-mini',
    [string]$ModelVersion = '2026-03-17',
    [int]$Capacity = 10,
    [switch]$WithKey
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$rg = "rg-fde-group-$Group"
$aoai = "aoai-fde-group-$Group-$Initials"
$dep = 'chat'

function Step($text) { Write-Host "`n== $text" -ForegroundColor Cyan }
function Invoke-Az { $out = & az.cmd @args; if ($LASTEXITCODE -ne 0) { throw "az $($args -join ' ') failed: read the error above" }; return $out }

Step "Signed in as"
Invoke-Az account show --query "{user:user.name, subscription:name}" -o table

Step "Resource group $rg ($Location)"
if ((Invoke-Az group exists -n $rg) -eq 'true') { Write-Host "exists, kept" }
else { Invoke-Az group create -n $rg -l $Location --tags programme=fde group=$Group -o none; Write-Host "created" }

Step "Azure OpenAI resource $aoai"
$found = Invoke-Az cognitiveservices account list -g $rg --query "[?name=='$aoai'].name" -o tsv
if ($found) { Write-Host "exists, kept" }
else {
    Invoke-Az cognitiveservices account create -g $rg -n $aoai -l $Location --kind OpenAI --sku S0 --custom-domain $aoai --yes -o none
    Write-Host "created"
}

Step "Chat deployment $dep ($Model $ModelVersion)"
$found = Invoke-Az cognitiveservices account deployment list -g $rg -n $aoai --query "[?name=='$dep'].name" -o tsv
if ($found) { Write-Host "exists, kept" }
else {
    try {
        Invoke-Az cognitiveservices account deployment create -g $rg -n $aoai --deployment-name $dep --model-name $Model `
            --model-version $ModelVersion --model-format OpenAI --sku-name GlobalStandard --sku-capacity $Capacity -o none
    } catch {
        Write-Host "capacity $Capacity refused, trying 1" -ForegroundColor Yellow
        Invoke-Az cognitiveservices account deployment create -g $rg -n $aoai --deployment-name $dep --model-name $Model `
            --model-version $ModelVersion --model-format OpenAI --sku-name GlobalStandard --sku-capacity 1 -o none
    }
    Write-Host "created (allow a few minutes before the first call)"
}

$endpoint = Invoke-Az cognitiveservices account show -g $rg -n $aoai --query properties.endpoint -o tsv
$lines = @(
    "AZURE_OPENAI_ENDPOINT=$endpoint",
    "AZURE_OPENAI_CHAT_DEPLOYMENT=$dep",
    "AZURE_OPENAI_API_VERSION=2025-04-01-preview",
    "PROMPT_VERSION=v1"
)
if ($WithKey) {
    $key = Invoke-Az cognitiveservices account keys list -g $rg -n $aoai --query key1 -o tsv
    $lines += "AZURE_OPENAI_API_KEY=$key"
}

Step "Writing .env"
$envPath = Join-Path (Split-Path $PSScriptRoot -Parent) '.env'
if (Test-Path $envPath) { Copy-Item $envPath "$envPath.bak" -Force; Write-Host "old .env kept as .env.bak" }
Set-Content -Path $envPath -Value $lines -Encoding ascii
Write-Host "wrote $envPath"
if ($WithKey) { Write-Host "it holds the API key: never commit it, paste it or share a screenshot of it" -ForegroundColor Yellow }
else { Write-Host "keyless: the app uses your az login, no key needed" -ForegroundColor Green }

ipconfig /flushdns 2>&1 | Out-Null   # needs administrator on some laptops; harmless if refused
Write-Host "`nNext: python scripts\check_model.py   (wait 2 to 3 minutes if the deployment was just created)" -ForegroundColor Cyan
