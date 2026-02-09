# Steve Finder - Quick Reference Card
**Print this page for quick access during testing**

---

## 🚀 BUILD & INSTALL (5 min)

```powershell
# Build release APK
flutter build apk --release

# Install on device
flutter install

# Verify installation
adb shell pm list packages | findstr stevefinder
```

---

## 🔐 DEPLOY SECURITY RULES (5 min)

```powershell
# Select project and authenticate
firebase login
firebase use steve-finder-app

# Deploy rules
firebase deploy --only firestore:rules --dry-run
firebase deploy --only firestore:rules
```

---

## 📱 DEVICE SETUP

### Enable on Device:
- [ ] USB Debugging (Settings > Developer Options)
- [ ] Location Services
- [ ] Notifications
- [ ] All Permissions when prompted

### Verify Connection:
```powershell
adb devices
# Should show: device_name    device
```

---

## 🧪 CRITICAL TEST CASES (2-3 hours)

### 1. Installation (10 min)
- [ ] APK installs as `com.stevefinder.app`
- [ ] App launches without crashes
- [ ] Intro screens appear

### 2. Authentication (15 min)
- [ ] Sign up: new user
- [ ] Onboarding: enter profile info
- [ ] Login: existing user

### 3. Location Tracking (30 min)
- [ ] Grant location permission
- [ ] Location updates every 30 seconds
- [ ] Accuracy checked via Google Maps (±10m)

### 4. Safe Zones & Geofencing (45 min)
- [ ] Create zone "Home" with 200m radius
- [ ] Walk out of zone (>200m away)
- [ ] Verify "Exited Home" notification
- [ ] Walk into zone (<200m away)
- [ ] Verify "Entered Home" notification

### 5. Emergency Contacts (20 min)
- [ ] Add contact "Mom" with real number
- [ ] Add contact "Dad" with real number
- [ ] Call one contact (system dialer opens)
- [ ] Verify number is correct

### 6. SOS Alert (30 min)
- [ ] Press SOS button
- [ ] Confirm alert dialog
- [ ] Check Firestore: sosAlerts collection created
- [ ] Verify location captured
- [ ] Verify contactsNotified > 0

### 7. Notifications (15 min)
- [ ] Geofence notifications appear
- [ ] SOS notifications appear
- [ ] Tap notification and navigate correctly

### 8. Error Handling (20 min)
- [ ] Test with no internet (disable WiFi)
- [ ] Test with no GPS (go indoors)
- [ ] App handles gracefully, no crashes

### 9. Performance (15 min)
- [ ] CPU stays < 15% while tracking
- [ ] Memory < 200MB
- [ ] Battery drain acceptable

### 10. Security Rules (30 min)
- [ ] Create 2nd test user
- [ ] Verify 1st user can't read 2nd user's data
- [ ] Verify rules reject invalid data

### 11. Security & Privacy (20 min)
- [ ] No phone numbers in logs
- [ ] No errors exposing internal data
- [ ] Passwords not stored in logs

---

## 📊 LOGGING & MONITORING

```powershell
# View app logs
flutter logs

# View all device logs
adb logcat | findstr "flutter"

# View Firebase logs
firebase functions:log -n 50

# Monitor specific service
adb logcat | findstr "LocationService"
adb logcat | findstr "GeofenceEvent"
```

---

## 🔍 VERIFICATION CHECKS

### Firebase Console:
1. Go to: https://console.firebase.google.com
2. Select: "steve-finder-app"
3. Check:
   - [ ] Firestore > Collections > users
   - [ ] Safe zones appearing under users/{uid}/safeZones
   - [ ] Geofence events under users/{uid}/geofenceEvents
   - [ ] SOS alerts in sosAlerts collection

### Device Storage:
```powershell
# Check installed app
adb shell pm dump com.stevefinder.app | findstr "version"

# Verify package name
adb shell pm list packages | findstr steve
# Output should be: package:com.stevefinder.app
```

### Location Accuracy:
- Open Google Maps in parallel
- Compare app location with Maps
- Should be within 5-15 meters

---

## 🐛 COMMON ISSUES

| Issue | Solution |
|-------|----------|
| Device not found | Enable USB Debugging, reconnect USB |
| App crashes on launch | `flutter clean && flutter pub get` |
| Location not updating | Grant location permission, enable GPS |
| Geofence not triggering | Walk farther from zone (>200m), wait up to 1 min |
| Notification not showing | Grant notification permission, check notification settings |
| Firebase connection fails | Check internet, verify firebase project |
| SOS not sending | Verify contacts have phones, check internet |

---

## 📈 SUCCESS CHECKLIST

- [ ] All 11 test cases PASSED
- [ ] No critical bugs found
- [ ] Location accuracy verified
- [ ] Geofencing working (entry/exit)
- [ ] SOS alerts sending
- [ ] Notifications delivering
- [ ] Security rules blocking unauthorized access
- [ ] Performance acceptable
- [ ] Battery drain acceptable
- [ ] No crashes in logs

---

## ⏱️ TIME ESTIMATES

| Phase | Time |
|-------|------|
| APK Build | 10 min |
| Install | 2 min |
| Full Testing | 2-3 hours |
| Fix Bugs (if any) | 30-60 min |
| **Total** | **3-4 hours** |

---

## 📞 QUICK COMMANDS

```powershell
# Start fresh
flutter clean
flutter pub get
flutter analyze

# Build and test
flutter build apk --release
flutter install
flutter run

# Monitor device
adb logcat -c
adb logcat | findstr "flutter\|ERROR"

# Firebase
firebase login
firebase use steve-finder-app
firebase deploy --only firestore:rules
```

---

## 🎯 TESTING SEQUENCE

1. **Minute 0-15:** Install & launch
2. **Minute 15-30:** Sign up, onboarding
3. **Minute 30-45:** Login verification
4. **Minute 45-75:** Location tracking
5. **Minute 75-120:** Safe zones & geofencing
6. **Minute 120-140:** Emergency contacts
7. **Minute 140-170:** SOS functionality
8. **Minute 170-185:** Notifications
9. **Minute 185-205:** Error handling
10. **Minute 205-220:** Performance check
11. **Minute 220-250:** Security verification
12. **Minute 250-280:** Final checks & documentation

**Total: 2-3 hours of active testing**

---

## 📝 RESULTS TEMPLATE

```
TEST RESULTS - [DATE]

Device: [Brand] [Model] - Android [Version]
Package: com.stevefinder.app
Status: ✅ PASSED / ❌ FAILED

Passed Tests: [ ] / 11
Failed Tests: [ ]

Issues Found:
- [Issue 1]
- [Issue 2]

Notes:
[Any additional observations]

Tester: [Name]
Date: [Date]
Time Spent: [Hours]
```

---

## 🚀 AFTER TESTING

1. Document results using template above
2. Fix any critical bugs found
3. Re-test if bugs were fixed
4. Deploy to Play Store:
   ```powershell
   # Upload APK to Google Play Console
   # https://play.google.com/console
   ```

---

**Package Name:** `com.stevefinder.app`
**Target Android:** 8.0+ (API 21)
**Release Date:** Ready for deployment
**Status:** ✅ READY FOR TESTING

---
