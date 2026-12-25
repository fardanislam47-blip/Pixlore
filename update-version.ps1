param(
    [string]$VersionName,
    [int]$VersionCode = 0
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$verFile = Join-Path $root "version.json"
$srcHtml = Join-Path $root "src\index.html"
$winHtml = Join-Path $root "Pixlore.html"
$androidHtml = Join-Path $root "android\app\src\main\assets\index.html"
$gradleFile = Join-Path $root "android\app\build.gradle"

$ver = Get-Content -Raw $verFile | ConvertFrom-Json

if ($VersionName) {
    $ver.versionName = $VersionName
    if ($VersionCode -gt 0) {
        $ver.versionCode = $VersionCode
    } else {
        $ver.versionCode = [int]$ver.versionCode + 1
    }
    $ver | ConvertTo-Json | Set-Content -Path $verFile -Encoding UTF8
}

$vName = $ver.versionName
$vCode = [int]$ver.versionCode

# 1. Update APP_VERSION & APP_VERSION_CODE inside src/index.html
$html = Get-Content -Raw $srcHtml -Encoding UTF8
$html = [regex]::Replace($html, "const APP_VERSION = '[^']+';", "const APP_VERSION = '$vName';")
$html = [regex]::Replace($html, "const APP_VERSION_CODE = \d+;", "const APP_VERSION_CODE = $vCode;")
[System.IO.File]::WriteAllText($srcHtml, $html, (New-Object System.Text.UTF8Encoding($false)))

# 2. Sync to Windows Pixlore.html and Android assets/index.html
$androidAssetsDir = Split-Path -Parent $androidHtml
if (!(Test-Path $androidAssetsDir)) {
    New-Item -ItemType Directory -Path $androidAssetsDir -Force | Out-Null
}
Copy-Item -Path $srcHtml -Destination $winHtml -Force
Copy-Item -Path $srcHtml -Destination $androidHtml -Force

# 3. Update Android build.gradle versionCode & versionName
$gradle = Get-Content -Raw $gradleFile -Encoding UTF8
$gradle = [regex]::Replace($gradle, "versionCode\s+\d+", "versionCode $vCode")
$gradle = [regex]::Replace($gradle, 'versionName\s+"[^"]+"', "versionName `"$vName`"")
[System.IO.File]::WriteAllText($gradleFile, $gradle, (New-Object System.Text.UTF8Encoding($false)))

Write-Output "Synced Pixlore v$vName (versionCode $vCode) to Windows and Android."
