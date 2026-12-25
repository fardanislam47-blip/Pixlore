param(
    [int]$Port = 8766,
    [string]$Notes = "Bug fixes and improvements."
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$ver = Get-Content -Raw (Join-Path $root "version.json") | ConvertFrom-Json
$vName = $ver.versionName
$vCode = [int]$ver.versionCode

$ip = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notmatch '^127\.|^169\.254\.' -and $_.InterfaceAlias -notmatch 'vEthernet|Loopback' } |
    Select-Object -First 1 -ExpandProperty IPAddress)
if (-not $ip) { $ip = "127.0.0.1" }

$distDir = Join-Path $root "update-server"
New-Item -ItemType Directory -Path $distDir -Force | Out-Null

$apkSrc = Join-Path $root "releases\Pixlore-v$vName.apk"
$apkName = "Pixlore-v$vName.apk"
if (Test-Path $apkSrc) {
    Copy-Item -Path $apkSrc -Destination (Join-Path $distDir $apkName) -Force
}
Copy-Item -Path (Join-Path $root "Pixlore.html") -Destination (Join-Path $distDir "Pixlore.html") -Force

$manifest = @{
    versionName = $vName
    versionCode = $vCode
    notes = $Notes
    apkUrl = "http://${ip}:${Port}/${apkName}"
    webUrl = "http://${ip}:${Port}/Pixlore.html"
} | ConvertTo-Json
[System.IO.File]::WriteAllText((Join-Path $distDir "update.json"), $manifest, (New-Object System.Text.UTF8Encoding($false)))

$jwebserver = "C:\Program Files\Android\Android Studio\jbr\bin\jwebserver.exe"
if (!(Test-Path $jwebserver)) {
    throw "jwebserver.exe not found at $jwebserver"
}

Write-Output "============================================="
Write-Output "Pixlore Update Server running for v$vName"
Write-Output "Paste this URL inside your phone app's Updates field:"
Write-Output "  http://${ip}:${Port}/update.json"
Write-Output "Press Ctrl+C to stop."
Write-Output "============================================="

& $jwebserver -b 0.0.0.0 -p $Port -d $distDir
