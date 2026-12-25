# Pixlore (Windows + Android APK)

Pixlore is a cross-platform stock metadata generator powered by Google Gemini AI, structured so **one shared codebase** (`src/index.html`) runs on both **Windows** and **Android APK** with clean versioned releases.

## Project Structure

- `src/index.html` — Master web app (edit here whenever making changes).
- `Pixlore.html` — Windows app copy (synced from `src/index.html`).
- `Pixlore-Windows.bat` — Launches Pixlore on Windows as a standalone desktop window (Edge app mode, or default browser fallback).
- `android/` — Complete Android Gradle WebView project with:
  - Multi-image gallery/file picker (`onShowFileChooser`)
  - Native Android CSV export & Share sheet (`Downloads/Pixlore/`)
  - Persistent Gemini API key (`localStorage`)
- `version.json` — Current app `versionName` and `versionCode`.
- `update-version.ps1` — Syncs `src/index.html` to Windows & Android and bumps versions.
- `.github/workflows/build-apk.yml` — Cloud build workflow that generates `.apk` and Windows `.zip` automatically on GitHub.

---

## Running on Windows

Double-click **`Pixlore-Windows.bat`** (opens as a clean standalone app window) or open **`Pixlore.html`** in any browser.

---

## Building the Android APK

### Option A: Cloud Build via GitHub Actions (No Android Studio needed on PC)
1. Upload this folder to a GitHub repository.
2. Open the **Actions** tab on GitHub (or push a version tag like `v1.0.0`).
3. Download **`Pixlore-v1.0.0.apk`** from the workflow **Artifacts** (or **Releases**) and install it on your Android phone.

### Option B: Build Locally on Windows
1. Install **Android Studio** (includes JDK 17 + Android SDK).
2. Open the `android/` folder in Android Studio.
3. Click **Build → Build Bundle(s) / APK(s) → Build APK(s)**.

---

## Releasing a New Version (e.g., `v1.1.0`)

1. Edit `src/index.html` with your new features/fixes (or ask Antigravity to update it).
2. Run in PowerShell:
   ```powershell
   .\update-version.ps1 -VersionName "1.1.0"
   ```
   This automatically:
   - Updates `version.json` (`versionName` & increments `versionCode`)
   - Updates the version badge inside the app (`v1.1.0`)
   - Syncs `Pixlore.html` (Windows) and `android/app/src/main/assets/index.html` (Android)
   - Updates `android/app/build.gradle` (`versionCode` & `versionName`)
3. Push to GitHub (and tag `v1.1.0`) or rebuild in Android Studio to get the updated `Pixlore-v1.1.0.apk`.
