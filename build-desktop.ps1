param(
    [string]$VersionName,
    [string]$Notes = "Bug fixes and improvements."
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
$vCode = [int]$ver.versionCode

$updateManifest = @{
    versionName = $vName
    versionCode = $vCode
    notes = $Notes
    apkUrl = ""
    webUrl = "https://raw.githubusercontent.com/fardanislam47-blip/Pixlore/main/src/index.html"
} | ConvertTo-Json
[System.IO.File]::WriteAllText((Join-Path $root "update.json"), $updateManifest, (New-Object System.Text.UTF8Encoding($false)))

$csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (!(Test-Path $csc)) { throw "csc.exe not found at $csc" }

$wv2Dir = Join-Path $root "desktop\webview2"
$coreDll = Join-Path $wv2Dir "lib\net462\Microsoft.Web.WebView2.Core.dll"
$wfDll = Join-Path $wv2Dir "lib\net462\Microsoft.Web.WebView2.WinForms.dll"
$loaderDll = Join-Path $wv2Dir "runtimes\win-x64\native\WebView2Loader.dll"

$outDir = Join-Path $root "desktop\dist"
$outAppDir = Join-Path $outDir "app"
New-Item -ItemType Directory -Path $outAppDir -Force | Out-Null

$exeOut = Join-Path $outDir "Pixlore.exe"
$csFile = Join-Path $root "desktop\PixloreApp.cs"
$icoFile = Join-Path $root "Pixlore.ico"
$srcHtml = Join-Path $root "src\index.html"
$verJson = Join-Path $root "version.json"

& $csc /nologo /target:winexe /platform:x64 /optimize+ `
    "/win32icon:$icoFile" `
    "/out:$exeOut" `
    "/r:System.dll" `
    "/r:System.Drawing.dll" `
    "/r:System.Windows.Forms.dll" `
    "/r:System.Web.Extensions.dll" `
    "/r:$coreDll" `
    "/r:$wfDll" `
    "/resource:$coreDll,Microsoft.Web.WebView2.Core.dll" `
    "/resource:$wfDll,Microsoft.Web.WebView2.WinForms.dll" `
    "/resource:$loaderDll,WebView2Loader.dll" `
    "/resource:$srcHtml,index.html" `
    "/resource:$verJson,version.json" `
    "/resource:$icoFile,Pixlore.ico" `
    $csFile

if ($LASTEXITCODE -ne 0) { throw "Desktop build failed." }

Copy-Item $coreDll -Destination $outDir -Force
Copy-Item $wfDll -Destination $outDir -Force
Copy-Item $loaderDll -Destination $outDir -Force
Copy-Item $icoFile -Destination $outDir -Force
Copy-Item $srcHtml -Destination (Join-Path $outAppDir "index.html") -Force
Copy-Item $verJson -Destination (Join-Path $outAppDir "version.json") -Force

Write-Output "Built standalone Pixlore Desktop v$vName at $exeOut ($((Get-Item $exeOut).Length) bytes)"
