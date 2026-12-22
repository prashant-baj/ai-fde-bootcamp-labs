<#
Fixes "CERTIFICATE_VERIFY_FAILED ... self-signed certificate in certificate chain" on a company laptop.

Many company networks inspect HTTPS traffic and re-sign it with the company's own root certificate.
Windows trusts that certificate; the Azure CLI and Python do not, because they carry their own list.
This script builds one certificate bundle: the Azure CLI's own list plus the root certificates this
Windows already trusts (which include your company's), and points the Azure CLI, the Azure SDKs and
Python's HTTP clients at it. It adds no certificate that Windows does not already trust, and it does
not turn certificate checking off. No administrator rights needed.

    .\readiness\0-fix-certificates.ps1          # once per laptop; then open a NEW terminal
    .\readiness\0-fix-certificates.ps1 -Undo    # remove the settings again

Run it again if your company changes its certificate, or after reinstalling the Azure CLI.
#>
param([switch]$Undo)
$ErrorActionPreference = 'Stop'
$out = Join-Path $env:USERPROFILE '.ca-bundle-with-corporate.pem'

if ($Undo) {
    foreach ($name in 'REQUESTS_CA_BUNDLE', 'SSL_CERT_FILE') {
        [Environment]::SetEnvironmentVariable($name, $null, 'User')
        Remove-Item "Env:$name" -ErrorAction SilentlyContinue
    }
    Remove-Item $out -ErrorAction SilentlyContinue
    Write-Host 'Removed. Open a new terminal.' -ForegroundColor Green
    return
}

# The Azure CLI's own list, so nothing it trusted before stops working.
$cliBundle = @(
    "$env:ProgramFiles\Microsoft SDKs\Azure\CLI2\Lib\site-packages\certifi\cacert.pem",
    "${env:ProgramFiles(x86)}\Microsoft SDKs\Azure\CLI2\Lib\site-packages\certifi\cacert.pem"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

$pem = [Text.StringBuilder]::new()
if ($cliBundle) {
    [void]$pem.Append((Get-Content $cliBundle -Raw))
    Write-Host "Azure CLI list: $cliBundle"
} else {
    Write-Host 'Azure CLI list not found (is the Azure CLI installed?): using the Windows certificates only.' -ForegroundColor Yellow
}

# Every root (and intermediate) certificate Windows trusts for this user and this machine.
$count = 0
foreach ($store in 'Cert:\LocalMachine\Root', 'Cert:\CurrentUser\Root', 'Cert:\LocalMachine\CA', 'Cert:\CurrentUser\CA') {
    foreach ($cert in (Get-ChildItem $store -ErrorAction SilentlyContinue)) {
        if ($cert.NotAfter -lt (Get-Date)) { continue }   # skip expired ones
        $b64 = [Convert]::ToBase64String($cert.RawData)
        $lines = ($b64 -split '(.{64})' | Where-Object { $_ }) -join "`n"
        [void]$pem.Append("`n-----BEGIN CERTIFICATE-----`n$lines`n-----END CERTIFICATE-----`n")
        $count++
    }
}
Set-Content -Path $out -Value $pem.ToString() -Encoding ascii
Write-Host "Added $count certificates trusted by Windows."

# Azure CLI and Azure SDKs read REQUESTS_CA_BUNDLE; Python's openai and httpx clients read SSL_CERT_FILE.
foreach ($name in 'REQUESTS_CA_BUNDLE', 'SSL_CERT_FILE') {
    [Environment]::SetEnvironmentVariable($name, $out, 'User')
    Set-Item "Env:$name" $out
}
Write-Host "Saved: $out" -ForegroundColor Green

# Check it, using the Azure CLI's own Python if we can find it.
$az = (Get-Command az -ErrorAction SilentlyContinue).Source
$py = if ($az) { Join-Path (Split-Path (Split-Path $az)) 'python.exe' }
if ($py -and (Test-Path $py)) {
    $check = "import ssl,urllib.request; urllib.request.urlopen('https://login.microsoftonline.com', context=ssl.create_default_context(cafile=r'$out'), timeout=20); print('ok')"
    $result = & $py -I -c $check 2>&1
    if ("$result" -match 'ok') { Write-Host 'Check: the Azure sign-in page now opens with certificate checking on.' -ForegroundColor Green }
    else {
        Write-Host "Check failed: $result" -ForegroundColor Yellow
        Write-Host 'Your company may use a certificate that is not in the Windows store. Ask your IT team for the certificate bundle for developer tools, or tell your programme coordinator.' -ForegroundColor Yellow
    }
}
Write-Host "`nNow close this terminal (and VS Code), open a new one, and run the sign-in again." -ForegroundColor Cyan
