$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$distDir = Join-Path $root "desktop\dist"
$exeSrc = Join-Path $distDir "Pixlore.exe"
if (!(Test-Path $exeSrc)) { throw "Pixlore.exe not found. Run build-desktop.ps1 first." }

$installDir = Join-Path $env:LOCALAPPDATA "Pixlore"
$installAppDir = Join-Path $installDir "app"
New-Item -ItemType Directory -Path $installAppDir -Force | Out-Null

# Stop running Pixlore instances if any before overwriting
Get-Process Pixlore -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 300

Copy-Item $exeSrc $installDir -Force
Copy-Item (Join-Path $distDir "Pixlore.ico") $installDir -Force
Copy-Item (Join-Path $distDir "app\index.html") $installAppDir -Force
Copy-Item (Join-Path $distDir "app\version.json") $installAppDir -Force

$installedExe = Join-Path $installDir "Pixlore.exe"
$installedIco = Join-Path $installDir "Pixlore.ico"

$desktopDir = [Environment]::GetFolderPath('Desktop')
if (-not $desktopDir -or -not (Test-Path $desktopDir)) {
    $desktopDir = Join-Path $env:USERPROFILE "Desktop"
}

# Remove any stale/partial Pixlore.exe copy on Desktop so the shortcut works cleanly
$strayDesktopExe = Join-Path $desktopDir "Pixlore.exe"
if (Test-Path $strayDesktopExe) {
    Remove-Item $strayDesktopExe -Force -ErrorAction SilentlyContinue
}

$startPrograms = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
$shell = New-Object -ComObject WScript.Shell

$targets = @(
    (Join-Path $desktopDir "Pixlore.lnk"),
    (Join-Path $startPrograms "Pixlore.lnk")
)

foreach ($lnkPath in $targets) {
    $parent = Split-Path -Parent $lnkPath
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }

    $sc = $shell.CreateShortcut($lnkPath)
    $sc.TargetPath = $installedExe
    $sc.Arguments = ""
    $sc.WorkingDirectory = $installDir
    $sc.Description = "Pixlore — Metadata, Beautifully Written"
    $sc.IconLocation = "$installedIco,0"
    $sc.Save()
    Write-Output "Installed shortcut: $lnkPath -> $installedExe"
}
