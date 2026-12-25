param(
    [string]$VersionName
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

if ($VersionName) {
    & (Join-Path $root "update-version.ps1") -VersionName $VersionName
} else {
    & (Join-Path $root "update-version.ps1")
}

$ver = Get-Content -Raw (Join-Path $root "version.json") | ConvertFrom-Json
$vName = $ver.versionName

$jbr = "C:\Program Files\Android\Android Studio\jbr"
if (Test-Path $jbr) {
    $env:JAVA_HOME = $jbr
}

$androidDir = Join-Path $root "android"
Push-Location $androidDir
try {
    & ".\gradlew.bat" assembleDebug --no-daemon
    if ($LASTEXITCODE -ne 0) { throw "Gradle build failed." }
} finally {
    Pop-Location
}

$apkSrc = Join-Path $androidDir "app\build\outputs\apk\debug\app-debug.apk"
$releasesDir = Join-Path $root "releases"
New-Item -ItemType Directory -Path $releasesDir -Force | Out-Null
$apkDst = Join-Path $releasesDir "Pixlore-v$vName.apk"
Copy-Item -Path $apkSrc -Destination $apkDst -Force

Write-Output "APK ready: $apkDst"
