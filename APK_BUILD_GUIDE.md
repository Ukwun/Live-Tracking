# APK Build & Installation Quick Guide

## Quick Start (5 minutes)

### Build APK
```powershell
cd C:\DEV.2\Steve_Finder
flutter build apk --release
```

**Output:** `build/app/outputs/flutter-apk/app-release.apk`

### Install on Device

**Option 1: Via Flutter (Easiest)**
```powershell
flutter install
```

**Option 2: Via ADB**
```powershell
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

### Verify Installation
```powershell
adb shell pm list packages | findstr stevefinder
# Should output: package:com.stevefinder.app
```

---

## Full Build Process (30 minutes)

### Step 1: Clean & Prepare
```powershell
cd C:\DEV.2\Steve_Finder

# Clean previous builds
flutter clean

# Get dependencies
flutter pub get

# Analyze code
flutter analyze
```

### Step 2: Build APK
```powershell
# Build release APK (optimized)
flutter build apk --release -v

# Build debug APK (for development)
flutter build apk --debug -v
```

### Step 3: Sign & Verify
```powershell
# List APK file
Get-ChildItem -Path "build/app/outputs/flutter-apk/" -Filter "*.apk"

# Verify signature
jarsigner -verify -verbose build/app/outputs/flutter-apk/app-release.apk
```

### Step 4: Connect Android Device
```powershell
# List connected devices
flutter devices

# If not showing:
# 1. Enable USB Debugging (Settings > Developer Options)
# 2. Connect via USB
# 3. Accept debugging permission on device
# 4. Try again
```

### Step 5: Install APK

```powershell
# Install with auto-launch
flutter install

# Install without launching
adb install -r build\app\outputs\flutter-apk\app-release.apk

# Verify installation
adb shell pm list packages | findstr steve
```

### Step 6: Launch App
```powershell
# Launch app
flutter run

# Or from device home screen
# Tap app icon: Steve Finder
```

---

## Device Setup Checklist

Before installing, ensure device is ready:

- [ ] USB Debugging enabled
- [ ] USB cable connected
- [ ] Developer Options visible in Settings
- [ ] Device recognized by adb: `adb devices`
- [ ] At least 100MB free space
- [ ] Location services enabled
- [ ] Google Play Services updated
- [ ] Connected to WiFi (for Firebase)

---

## Installation Troubleshooting

### Device Not Recognized
```powershell
# Restart adb
adb kill-server
adb start-server

# Check devices
adb devices

# If still not showing:
# 1. Disconnect and reconnect USB
# 2. Accept debugging permission on device
# 3. Try again
```

### APK Install Failed
```powershell
# Remove existing app
adb uninstall com.stevefinder.app

# Install clean
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Check logs for errors
adb logcat | findstr "ERROR"
```

### Insufficient Storage
```powershell
# Check device storage
adb shell df

# Clear app cache if needed
adb shell pm clear com.stevefinder.app

# Uninstall and reinstall
adb uninstall com.stevefinder.app
flutter install
```

### Signing Issues
```powershell
# For release builds, ensure keystore exists
# Check: android/app/key.jks

# If missing, Flutter will create one automatically
# Or create manually:
keytool -genkey -v -keystore key.jks `
  -keyalg RSA -keysize 2048 -validity 10000 `
  -alias steve-finder-key
```

---

## Post-Installation Verification

```powershell
# Verify app installed
adb shell pm list packages | findstr stevefinder

# Get app info
adb shell dumpsys package com.stevefinder.app | findstr "versionName\|versionCode\|packageName"

# Check app files
adb shell ls -la /data/app/com.stevefinder.app*

# Monitor app startup logs
adb logcat | findstr "flutter"
```

---

## Size & Performance

### APK Size
```powershell
# Check APK size
(Get-Item "build/app/outputs/flutter-apk/app-release.apk").Length / 1MB

# Expected: 50-120 MB
```

### Build Time
- Clean build: 5-10 minutes
- Incremental build: 2-3 minutes
- APK optimization: 1-2 minutes

---

## Build Options

### Debug APK (Development)
```powershell
flutter build apk --debug

# Faster build, larger size
# Good for testing before release
```

### Release APK (Production)
```powershell
flutter build apk --release

# Optimized, smaller size
# Code obfuscation enabled
# Ready for Play Store
```

### Verbose Output (Troubleshooting)
```powershell
flutter build apk --release -v

# Shows all build steps and errors
# Useful for debugging build issues
```

---

## Multiple Devices

### Install on All Connected Devices
```powershell
# Install on each device
adb devices -l | findstr "device" | ForEach-Object {
    adb install -r build\app\outputs\flutter-apk\app-release.apk
}
```

### Install on Specific Device
```powershell
# List devices with serial numbers
adb devices -l

# Install on specific device
adb -s <serial_number> install -r build\app\outputs\flutter-apk\app-release.apk
```

---

## Continuous Installation (Auto-Install on Changes)

```powershell
# Watch for changes and rebuild
flutter run --release

# This automatically:
# 1. Rebuilds APK on file changes
# 2. Installs to device
# 3. Launches app
# 4. Shows logs
```

---

## Play Store Preparation

### Before Uploading
```powershell
# Build final release APK
flutter build apk --release

# Verify signing
jarsigner -verify -verbose build/app/outputs/flutter-apk/app-release.apk

# Get APK signature (for Play Store)
keytool -list -v -keystore android/app/key.jks -alias steve-finder-key
```

### Upload to Play Store

1. Go to [Google Play Console](https://play.google.com/console)
2. Select "Steve Finder" app
3. Go to "Testing" > "Internal Testing"
4. Click "New release"
5. Upload APK: `build/app/outputs/flutter-apk/app-release.apk`
6. Fill in:
   - Release notes
   - Version name: `1.0.0`
   - Version code: `1`
7. Click "Review release"
8. Click "Start rollout to Internal testing"

---

## Environment Variables

For custom builds with environment-specific settings:

```powershell
# Build with environment variables
flutter build apk --release `
  --dart-define-from-file=.env.json

# Or individual vars:
flutter build apk --release `
  --dart-define=FLUTTERWAVE_PUBLIC_KEY=YOUR_KEY `
  --dart-define=FIREBASE_PROJECT_ID=steve-finder-app
```

---

## CI/CD Integration (Optional)

### GitHub Actions Example

Create `.github/workflows/build.yml`:

```yaml
name: Build APK

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main, develop]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      
      - name: Setup Flutter
        uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.x'
      
      - name: Get dependencies
        run: flutter pub get
      
      - name: Build APK
        run: flutter build apk --release
      
      - name: Upload to artifacts
        uses: actions/upload-artifact@v2
        with:
          name: app-release.apk
          path: build/app/outputs/flutter-apk/app-release.apk
```

---

## References

- [Flutter Build Documentation](https://flutter.dev/docs/deployment/android)
- [APK Building Guide](https://flutter.dev/docs/deployment/android#building-aabs-or-apks)
- [Signing Android Apps](https://flutter.dev/docs/deployment/android#signing-the-app)
