<# Replaced by azure-up.ps1, which creates everything at the start of every session. Kept so old instructions still work. #>
param([Parameter(Mandatory = $true)][string]$Group, [Parameter(Mandatory = $true)][string]$Initials, [string]$Location = 'eastus2', [string]$SearchSku = 'free', [switch]$SkipDocIntel)
Write-Host 'setup-search.ps1 is replaced by azure-up.ps1. Running that instead.' -ForegroundColor Yellow
& (Join-Path $PSScriptRoot 'azure-up.ps1') -Group $Group -Initials $Initials -Location $Location -SearchSku $SearchSku -SkipDocIntel:$SkipDocIntel
