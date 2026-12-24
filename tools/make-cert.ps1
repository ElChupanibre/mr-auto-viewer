param(
    [string]$Ip = '192.168.1.100'
)

# Regenerate the self-signed HTTPS certificate for the MR Viewer server.
# Requires OpenSSL (Git for Windows or any openssl.exe in PATH).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$certDir = Join-Path $root 'certs'
New-Item -ItemType Directory -Force -Path $certDir | Out-Null

$openssl = $null
$candidates = @(
    'C:\Program Files\Git\usr\bin\openssl.exe',
    'C:\Program Files\Git\mingw64\bin\openssl.exe'
)
foreach ($c in $candidates) {
    if (Test-Path -LiteralPath $c) { $openssl = $c; break }
}
if (-not $openssl) {
    $cmd = Get-Command openssl.exe -ErrorAction SilentlyContinue
    if ($cmd) { $openssl = $cmd.Source }
}
if (-not $openssl) {
    Write-Error 'openssl.exe not found. Install Git for Windows or add OpenSSL to PATH.'
}

$key = Join-Path $certDir 'server.key'
$crt = Join-Path $certDir 'server.crt'
& $openssl req -x509 -newkey rsa:2048 -nodes -keyout $key -out $crt -days 825 `
    -subj "/CN=MR Viewer Local ($Ip)" `
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1,IP:$Ip"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Certificate written: $crt"
Write-Host "Restart server.mjs, then open https://${Ip}:8443/ on the headset and accept the certificate."
