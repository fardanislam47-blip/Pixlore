# Pixlore — Project Summary

## Overview
**Pixlore** (`v1.3.1`, `versionCode: 11`) is a cross-platform stock metadata generator powered by Google Gemini AI. A single shared web app (`src/index.html`) powers both a standalone **Windows Desktop Application** (`Pixlore.exe`, C# WinForms + Microsoft Edge WebView2) and an **Android WebView APK** (`com.pixlore.app`).

## Tech Stack
- **Core UI & Logic:** Single-file HTML5, CSS3 (liquid-glass dark & light themes), Vanilla JavaScript (ES6+)
- **AI Provider:** Google Gemini REST API (`generativelanguage.googleapis.com/v1beta`), default model `gemini-3.5-flash-lite` with automatic 404 model replacement fallback and 3-tier 400 request fallback (`schema` → `json` → `minimal`)
- **Windows Desktop Host:** C# (.NET Framework 4.8, compiled via `csc.exe`, C# 5 syntax) + `Microsoft.Web.WebView2` (single-file self-contained `Pixlore.exe` with embedded DLLs, icon, and HTML)
- **Android Host:** Java (`MainActivity.java`, `androidx.core:core:1.13.1`, Gradle `9.3.1`, AGP `9.1.1`, `compileSdk 37`, `minSdk 24`, `targetSdk 36`)
- **CI/CD:** GitHub Actions (`.github/workflows/build-apk.yml`)

## Project Structure
```text
Pixlore/
├── src/
│   └── index.html                 # Master application source (edit here)
├── desktop/
│   └── PixloreApp.cs              # C# WebView2 desktop host + self-updater
├── android/
│   ├── build.gradle
│   ├── settings.gradle
│   ├── gradle.properties
│   └── app/
│       ├── build.gradle
│       ├── proguard-rules.pro
│       └── src/main/
│           ├── AndroidManifest.xml
│           ├── assets/index.html  # Synced copy of src/index.html
│           ├── java/com/pixlore/app/MainActivity.java
│           └── res/               # Icons, strings, themes, file_paths
├── .github/workflows/build-apk.yml
├── Pixlore.html                   # Synced root HTML copy
├── Pixlore.ico                    # App icon (orange rounded 'P')
├── Pixlore-Windows.bat            # Legacy Edge app-mode launcher
├── version.json                   # Single source of versionName & versionCode
├── update.json                    # Update manifest checked by in-app updater
├── update-version.ps1             # Syncs version & HTML to Windows & Android
├── build-desktop.ps1              # Compiles standalone Pixlore.exe
├── install-windows-shortcut.ps1   # Installs Pixlore.exe + Desktop/Start Menu shortcuts
├── build-apk.ps1                  # Syncs version & builds Android debug APK
├── serve-update.ps1               # Local Wi-Fi update server for Android testing
├── export-project-zip.ps1         # Packages clean project-export.zip to Desktop
└── README.md
```

## Build, Run & Update Commands (PowerShell)
1. **Sync version & HTML across targets:**
   ```powershell
   .\update-version.ps1 -VersionName "1.1.1"
   ```
2. **Build standalone Windows Desktop `Pixlore.exe`** *(requires `desktop/webview2` NuGet DLLs — download `Microsoft.Web.WebView2` from nuget.org if absent)*:
   ```powershell
   .\build-desktop.ps1 -VersionName "1.1.1" -Notes "Release notes"
   ```
3. **Install Windows Desktop app & shortcuts (Desktop + Start Menu):**
   ```powershell
   .\install-windows-shortcut.ps1
   ```
4. **Build Android APK** *(requires Android Studio / JDK + Android SDK)*:
   ```powershell
   .\build-apk.ps1 -VersionName "1.1.1"
   ```
5. **Export clean project ZIP to Desktop:**
   ```powershell
   .\export-project-zip.ps1
   ```

## Environment Variables & Secrets
- **No `.env` files or hardcoded secrets** are used in this repository.
- Users paste their **Google Gemini API Key** inside the app's **Connect AI** screen. It is stored locally in `localStorage` (`pixlore_gemini_key`, inside `%LocalAppData%\Pixlore\UserData` on Windows).
- Optional OAuth placeholders (`AUTH_CONFIG.googleClientId`, `AUTH_CONFIG.facebookAppId`) live in `src/index.html` for future live Google/Facebook sign-in integration.

## Current Features (`v1.3.1`)
- **6 Export Platforms:** General, Adobe Stock, Shutterstock, Freepik, Vecteezy, Pond5 (platform-specific CSV columns & keyword caps)
- **Supported File Formats (Max 1000 files/batch):**
  - Images: `JPG`, `JPEG`, `PNG`, `WebP`
  - Vectors: `SVG` (canvas render), `EPS`, `AI` (embedded JPEG preview scan + filename fallback)
  - Photoshop: `PSD` (embedded JPEG preview scan + filename fallback)
  - Videos: `MP4`, `MOV` (real video frame extraction via `<video>` + `<canvas>`)
- **Dark / Light Mode Switch** (persisted in `localStorage`)
- **Gemini AI Integration:** Auto model discovery (`/v1beta/models`), paste button, key auto-clean, save-without-test option, 3-tier 400 fallback, parallel batch processing (`CONCURRENCY = 3`), Stop button, per-card Retry
- **In-App Self-Updater:** Automatic check on launch + `↻ Updates` sidebar button, live progress bar (`0% → 100%`), seamless reload on Windows (via local `update.json` or remote GitHub URL) and native APK install on Android
- **Login / Sign-Up System & View-Only Gate:** Gmail/Email + Password (SHA-256 hashed in `localStorage`), persistent session across all app updates until explicit Log Out, preview-only access until signed in
- **Android Native Bridge:** Multi-image gallery picker (`onShowFileChooser`), native HTTPS bridge (`nativeHttpAsync`), native CSV save/share (`MediaStore` + `FileProvider`), and in-app APK updater (`REQUEST_INSTALL_PACKAGES`)

## Known Limitations / Incomplete Parts
- **Live Google & Facebook OAuth** buttons currently show a setup notice until real OAuth / Firebase Auth credentials (`googleClientId` / `facebookAppId`) are connected.
- **User accounts & sessions** are stored locally in browser/WebView `localStorage` (not yet synced to a cloud database).
- **Binary EPS/AI/PSD files** without an embedded JPEG preview fall back to badge thumbnails and filename-based Gemini metadata generation.
- **Windows `desktop/webview2` binaries** are excluded from this clean ZIP; restore `Microsoft.Web.WebView2` NuGet package before running `build-desktop.ps1` on a fresh machine.
