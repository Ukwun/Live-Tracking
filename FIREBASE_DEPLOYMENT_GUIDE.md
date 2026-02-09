# Firebase Deployment & Configuration Guide

## Overview
This guide covers deploying Firestore Security Rules and optionally updating Firebase Project settings to match the new package name `com.stevefinder.app`.

---

## Part 1: Deploy Firestore Security Rules (REQUIRED)

### Prerequisites
```powershell
# Install Firebase CLI (if not already installed)
npm install -g firebase-tools

# Verify installation
firebase --version
```

### Step 1: Authenticate with Firebase

```powershell
# Login to Firebase
firebase login

# You will be directed to browser for authentication
# Follow the prompts and return to terminal

# Verify authentication
firebase projects:list
```

### Step 2: Set Project

```powershell
cd C:\DEV.2\Steve_Finder

# Set Firebase project
firebase use steve-finder-app

# Or select interactively
firebase use

# Verify selected project
firebase projects:list
# Output should show:
# Projects on account:
# - steve-finder-app (CURRENT)
```

### Step 3: Deploy Security Rules

```powershell
# Preview changes (recommended)
firebase deploy --only firestore:rules --dry-run

# Deploy rules (production)
firebase deploy --only firestore:rules

# Expected output:
# i  deploying firestore
# i  cloud firestore rules written
# ✔ Deploy complete!
```

### Step 4: Verify Rules Deployment

```powershell
# View deployed rules
firebase firestore:indexes-list

# Check in Firebase Console:
# 1. Go to https://console.firebase.google.com
# 2. Select "steve-finder-app" project
# 3. Navigate to Firestore > Rules tab
# 4. Should show the deployed rules with timestamp
```

### Step 5: Test Rules in Firestore Emulator (Optional)

```powershell
# Start emulator
firebase emulators:start --only firestore

# In new terminal, test rules
firebase emulators:exec "npm test"

# Stop emulator
# Press Ctrl+C in emulator terminal
```

---

## Part 2: Update Firebase Project Settings (OPTIONAL)

⚠️ **Only if you want to update the Android package name in Firebase Console**

### Option A: Add New Android App to Firebase Project

#### Step 1: Log into Firebase Console

1. Navigate to [Google Firebase Console](https://console.firebase.google.com)
2. Select project: **steve-finder-app**
3. Click **⚙️ Project Settings** (top-left, next to "steve-finder-app")

#### Step 2: Add Android App

1. In Project Settings, go to **Your apps** section
2. Click **Add app** or **Add Android app** (if not visible)
3. Select **Android** as platform

#### Step 3: Register Android App

**Required Information:**
```
Package Name: com.stevefinder.app
App Nickname: Steve Finder (Android)
Debug SHA-1: [Get from step below]
```

**Get Debug SHA-1 Fingerprint:**

```powershell
cd C:\DEV.2\Steve_Finder\android\app

# Generate keystore if needed
# (Usually already exists from previous builds)

# Get SHA-1 from keystore
keytool -list -v -keystore .\key.jks
# OR if using release keystore:
keytool -list -v -keystore .\release.jks

# Look for "SHA1:" in output
# Copy the SHA1 fingerprint
```

If keystore doesn't exist, create one:

```powershell
# Create new keystore
keytool -genkey -v -keystore steve-finder-key.jks `
  -keyalg RSA -keysize 2048 -validity 10000 `
  -alias steve-finder-key `
  -dname "CN=Steve Finder, O=Your Company, L=Lagos, ST=Lagos, C=NG"

# Get SHA-1
keytool -list -v -keystore steve-finder-key.jks

# Store password securely (save in local.properties)
```

#### Step 4: Download google-services.json

1. Click **Continue to console** after adding app
2. Download **google-services.json**
3. Place in: `android/app/google-services.json`
4. Commit to version control (in build exclusions)

#### Step 5: Update Android Build Configuration

**File: `android/app/build.gradle.kts`**

Ensure it includes:

```gradle
// At top of file
plugins {
    id("com.google.gms.google-services")
}

// In dependencies
dependencies {
    implementation("com.google.firebase:firebase-core:X.X.X")
}

// At bottom
apply("com.google.gms.google-services")
```

#### Step 6: Update app/build.gradle

```gradle
android {
    namespace = "com.stevefinder.app"
    
    compileSdk = 34
    
    defaultConfig {
        applicationId = "com.stevefinder.app"
        minSdk = 21
        targetSdk = 34
        versionCode = 1
        versionName = "1.0.0"
    }
}
```

### Option B: Update Existing Android App in Firebase

If app already registered with old package name:

1. Go to Firebase Console > Project Settings
2. Click on Android app
3. Edit settings
4. Update package name: `com.stevefinder.app`
5. Update SHA-1 fingerprint if needed
6. Download updated `google-services.json`

---

## Part 3: Cloud Functions Deployment (OPTIONAL)

If using Twilio integration for SOS calls:

### Step 1: Deploy Functions

```powershell
cd C:\DEV.2\Steve_Finder

# Deploy Cloud Functions
firebase deploy --only functions

# Expected output should show:
# ✔ Deploy complete!
# i  "functions" resources deployed successfully
```

### Step 2: Verify Function URLs

```powershell
# Get function details
firebase functions:list

# Should show:
# getTwilioToken
# initiateSOSCall
# initiateSOSCallToAll
```

### Step 3: Check Function Logs

```powershell
# Watch function logs
firebase functions:log -n 50

# Filter by severity
firebase functions:log -n 50 --severity=error
```

---

## Part 4: Verification Checklist

### ✅ Firestore Security Rules

- [ ] Rules deployed to production
- [ ] timestamp in console shows recent deployment
- [ ] Test rules with sample data:

```javascript
// In Firestore Console, try these:

// Should ALLOW (authenticated user reading own data):
db.collection("users").doc(request.auth.uid).get()

// Should DENY (unauthenticated):
db.collection("users").doc("any_uid").get()

// Should DENY (user reading other user's data):
db.collection("users").doc("other_uid").get()
```

### ✅ Android App Registration

- [ ] App registered in Firebase Console
- [ ] Package name: `com.stevefinder.app`
- [ ] SHA-1 fingerprint configured
- [ ] `google-services.json` downloaded and placed in `android/app/`
- [ ] `google-services.json` is NOT in version control (.gitignore)

### ✅ Cloud Functions

- [ ] Functions deployed (if using Twilio)
- [ ] URLs working (test from app)
- [ ] Logs show successful executions
- [ ] Error handling works correctly

### ✅ Firebase Features Enabled

In Firebase Console, verify:

- [ ] **Authentication**: Email/Password provider enabled
- [ ] **"Firestore Database**: Projects and database created
- [ ] **Cloud Storage**: Bucket created (if needed for media)
- [ ] **Cloud Messaging**: FCM enabled for notifications
- [ ] **Cloud Functions**: Runtime and permissions configured

---

## Part 5: Monitoring & Maintenance

### Monitor Firestore Usage

```powershell
# Check Firestore stats
firebase firestore:indexes-list

# View quota usage
firebase firestore:indexes-list --pretty
```

### Monitor Deployed Functions

```powershell
# Real-time logs
firebase functions:log --follow

# Specific function logs
firebase functions:log --follow | findstr "getTwilioToken"

# Error logs only
firebase functions:log | findstr "ERROR\|error"
```

### Set Up Alerts (Optional)

In Google Cloud Console:

1. Go to Monitoring > Alert policies
2. Create alert for:
   - Firestore errors > 10/min
   - Function execution time > 30s
   - Function error rate > 5%

---

## Troubleshooting

### Issue: "Could not find the .firebase directory"

```powershell
# Solution:
firebase login
firebase use steve-finder-app
firebase init
```

### Issue: "Insufficient permissions to deploy Firestore rules"

```powershell
# Solution:
firebase logout
firebase login
# Make sure you're logged in as someone with Editor role
firebase projects:list
```

### Issue: "Invalid rules" deployed

```powershell
# Solution:
# Check syntax in firestore.rules file
# Validate before deploying:
firebase deploy --only firestore:rules --dry-run

# Look for syntax errors in output
```

### Issue: "APK not installing with new package name"

```powershell
# Solution: Uninstall old version first
adb uninstall com.stevefinder.app
adb uninstall com.example.steve_finder  # Old package

# Clean and rebuild
flutter clean
flutter pub get
flutter build apk --release
```

### Issue: "SHA-1 mismatch" error

```powershell
# Get installed keystore SHA-1:
keytool -list -v -keystore C:\Users\[USER]\.android\debug.keystore -alias androiddebugkey

# Or for release:
keytool -list -v -keystore android/app/key.jks -alias steve-finder-key

# Update in Firebase Console with correct SHA-1
```

---

## Production Checklist

Before publishing to Play Store:

- [ ] Firestore rules deployed and tested
- [ ] Android app registered in Firebase
- [ ] `google-services.json` configured correctly
- [ ] Cloud Functions deployed (if needed)
- [ ] Real device testing completed (all test cases passed)
- [ ] Debug mode disabled in app
- [ ] API keys restricted in Cloud Console
- [ ] Error logging configured
- [ ] Monitoring and alerts set up
- [ ] Backup and disaster recovery plan documented
- [ ] Privacy policy updated for new package name
- [ ] App signing configured for Play Store

---

## Deployment Timeline

**Estimated Total Time: 1-2 hours**

| Task | Time | Status |
|------|------|--------|
| Deploy Firestore Rules | 5 min | ⏱️ |
| Verify Rules | 10 min | ⏱️ |
| Update Firebase Project | 20 min | ⏱️ (Optional) |
| Deploy Cloud Functions | 10 min | ⏱️ (If needed) |
| Real Device Testing | 2-3 hours | ⏱️ (Done separately) |
| Upload to Play Store Internal | 20 min | ⏱️ (Final step) |

---

## Post-Deployment

1. **Monitor Logs**
   ```powershell
   firebase functions:log -n 100
   ```

2. **Check Metrics**
   - Firestore read/write operations
   - Function execution times
   - Error rates

3. **User Feedback**
   - Collect feedback from test users
   - Monitor crash reports
   - Check performance metrics

4. **Iterate if Needed**
   - Fix any issues found
   - Redeploy rules/functions
   - Re-test on devices

---

## Quick Reference Commands

```powershell
# Login
firebase login

# Select project
firebase use steve-finder-app

# Deploy rules
firebase deploy --only firestore:rules

# Deploy functions
firebase deploy --only functions

# View logs
firebase functions:log -n 50

# List functions
firebase functions:list

# Logout
firebase logout
```

---

## Support & Resources

- [Firebase Documentation](https://firebase.google.com/docs)
- [Firestore Security Rules](https://firebase.google.com/docs/firestore/security/start)
- [Cloud Functions for Firebase](https://firebase.google.com/docs/functions)
- [Android Firebase Setup](https://firebase.google.com/docs/android/setup)
