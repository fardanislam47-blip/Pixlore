param(
    [string]$OutputZip = "C:\Users\theva\OneDrive\Desktop\project-export.zip"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

$parent = Split-Path -Parent $OutputZip
if (!(Test-Path $parent)) {
    $OutputZip = Join-Path ([Environment]::GetFolderPath('Desktop')) "project-export.zip"
}

$stageDir = Join-Path ([System.IO.Path]::GetTempPath()) ("pixlore-export-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

$excludeDirPattern = '\\(node_modules|dist|build|out|\.next|target|venv|\.venv|__pycache__|\.git|\.cache|nuget|webview2|releases|update-server|\.gradle|logs)(\\|$)'
$excludeFilePattern = '(\.env(\..+)?$|\.(log|tmp|jks|keystore|pem|key|pfx|p12|apk|exe|dll|zip|nupkg)$|^local\.properties$)'

try {
    Get-ChildItem -Path $root -Recurse -File -Force | ForEach-Object {
        $rel = $_.FullName.Substring($root.Length)
        if ($rel -match $excludeDirPattern) { return }
        if ($_.Name -match $excludeFilePattern) { return }

        $dest = Join-Path $stageDir $rel.TrimStart('\')
        $destDir = Split-Path -Parent $dest
        if (!(Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        Copy-Item -Path $_.FullName -Destination $dest -Force
    }

    if (Test-Path $OutputZip) {
        Remove-Item -Path $OutputZip -Force
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory($stageDir, $OutputZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)

    $info = Get-Item $OutputZip
    Write-Output "ZIP_PATH=$($info.FullName)"
    Write-Output "ZIP_SIZE=$($info.Length)"
} finally {
    if (Test-Path $stageDir) {
        Remove-Item -Path $stageDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
