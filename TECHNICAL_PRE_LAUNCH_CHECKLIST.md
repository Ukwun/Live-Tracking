# 🔧 STEVE FINDER - TECHNICAL PRE-LAUNCH CHECKLIST

## BUILD & COMPILATION ✅/⚠️

### Flutter & Dart
- [x] Flutter SDK version: 3.9.2+
- [x] Dart SDK compatible
- [x] No analyzer warnings in main.dart
- [ ] Run: `flutter clean && flutter pub get`
- [ ] Run: `flutter analyze` - should have 0 errors
- [ ] Run: `flutter test` (if tests exist)

### Android Configuration
- [ ] Check `android/app/build.gradle.kts`:
  ```
  compileSdk = 34              ✓
  minSdkVersion = 21           ✓
  targetSdkVersion = 34        ✓
  versionCode = 1              ✓
  versionName = "1.0.0"        ✓
  ```
- [ ] Check `android/build.gradle.kts` - Gradle plugins
- [ ] Check Gradle wrapper version (latest stable)

### Dependencies
- [x] firebase_core: ^2.24.2
- [x] firebase_auth: ^4.15.3
- [x] cloud_firestore: ^4.14.0
- [x] firebase_messaging: ^14.6.8
- [x] geolocator: ^10.1.0
- [x] google_maps_flutter: ^2.5.0
- [x] permission_handler: ^12.0.1
- [x] flutter_local_notifications: ^17.0.0
- [ ] Run: `flutter pub upgrade` to get latest compatible versions

---

## PERMISSIONS & MANIFEST ✅/⚠️

### AndroidManifest.xml
- [x] `INTERNET` - For Firebase & Maps API
- [x] `ACCESS_COARSE_LOCATION` - For device location
- [x] `ACCESS_FINE_LOCATION` - For precise GPS
- [x] `ACCESS_BACKGROUND_LOCATION` - For background tracking
- [x] Google Maps API key embedded
- [ ] **IMPORTANT**: Restrict API key in Google Cloud Console
  1. Go to Google Cloud Console
  2. Select your Maps API key
  3. Set restrictions:
     - Application type: Android apps
     - Add your app package + SHA-1 fingerprint
     - This prevents unauthorized use

### Permissions Runtime (Handled in code)
- [x] Location permission request shown
- [x] Notification permission request shown
- [x] Graceful handling of permission denial
- [x] Re-request logic when denied

### Services
- [x] Foreground service for background location (recommended)
- [ ] Verify FOREGROUND_SERVICE permission if using background service

---

## FIREBASE SETUP ✅/⚠️

### Firebase Project
- [x] Firebase project created
- [x] Firebase Core initialized in main.dart
- [ ] Check Firebase Console for enabled services:
  - [x] Authentication (Email/Password)
  - [x] Cloud Firestore
  - [x] Cloud Messaging
  - [x] Analytics
  - [x] Crash Reporting

### Firebase Configuration
- [x] google-services.json in android/app/
- [ ] Verify package name in google-services.json matches app
- [ ] Check Android API key fingerprint registered

### Firestore Security Rules
- [ ] **CRITICAL**: Verify security rules in Firebase Console
  ```
  Current rules should allow:
  ✓ Users can read/write their own documents
  ✓ Users can read/write their sub-collections
  ✗ No public access to location data
  ✗ No access to other users' data
  ```
- [ ] Test rules with Firebase Emulator

### Authentication
- [x] Email/Password auth enabled
- [ ] Verify Firebase project allows Email/Password signup
- [ ] Optional: Enable Google Sign-In for easier login
- [ ] Optional: Add password reset functionality

---

## LOCATION TRACKING ✅/⚠️

### Geolocator Setup
- [x] Package added to pubspec.yaml
- [x] Location permission handling implemented
- [x] Real-time location stream active
- [ ] Test on device:
  - [ ] Request location permission
  - [ ] Verify location updates every 30 seconds
  - [ ] Check location accuracy (5-20m typical)
  - [ ] Monitor battery usage (background)
  - [ ] Test in different GPS conditions

### Location Accuracy
- [x] High accuracy mode enabled
- [x] 10-meter distance filter (efficiency)
- [x] 30-second update interval
- [ ] Note: GPS accuracy degrades in:
  - Dense urban areas (buildings)
  - Underground/indoors
  - Tunnels
  - Cloudy weather

### Background Location
- [x] Background location enabled
- [x] Location sync even when app closed
- [ ] Battery impact acceptable (~15-20% per hour)
- [ ] User can toggle on/off in settings

---

## GEOFENCING ✅/⚠️

### Safe Zone Detection
- [x] SafeZone model implemented
- [x] Distance calculation using Geolocator
- [x] Entry/exit detection logic
- [ ] Test on device:
  - [ ] Create safe zone (home)
  - [ ] Walk away ~200 meters
  - [ ] Verify "exit" notification appears
  - [ ] Walk back
  - [ ] Verify "entry" notification appears
  - [ ] Check Firestore geofenceEvents collection

### Accuracy Considerations
- [x] Check geofence every 30 seconds
- [x] 100-meter default radius for zones
- ⚠️ Accuracy depends on GPS signal
  - Good signal: ±5-10 meters
  - Poor signal: ±20-50 meters
  - Indoor: Unreliable (use WiFi+Bluetooth)

---

## NOTIFICATIONS ✅/⚠️

### Push Notifications (FCM)
- [x] Firebase Messaging initialized
- [x] Device token registration
- [ ] Test on device:
  - [ ] Send test message from Firebase Console
  - [ ] Verify notification appears even if app closed
  - [ ] Verify notification tap navigates to correct screen
  - [ ] Check notification permission was granted

### Local Notifications
- [x] flutter_local_notifications package added
- [x] Notifications shown for:
  - [x] SOS alerts
  - [x] Zone entry/exit
  - [x] Emergency contact alerts
- [ ] Test on device:
  - [ ] Send SOS - see local notification
  - [ ] Enter geofence - see notification
  - [ ] Tap notification - correct navigation

### Notification Handling
- [ ] Background message handler defined
- [ ] Foreground message handler defined
- [ ] Notification tap/action handlers implemented
- [ ] No crashes when notifications received

---

## UI/UX VERIFICATION ✅/⚠️

### Screen Functionality
- [ ] IntroScreen - Auto-advances every 9 seconds
- [ ] AuthScreen - Login/signup works
- [ ] OnboardingScreen - User data saved
- [ ] **HomeScreen** - Contacts list, SOS button, real-time updates
- [ ] **MapScreen** - Map loads, location shows, contacts visible
- [ ] **ContactsScreen** - Add/remove contacts, real-time sync
- [ ] **GeofencingScreen** - Create zones, see list, delete zones
- [ ] **HistoryScreen** - View events, SOS alerts, geofence history
- [ ] **ProfileScreen** - User info, settings, logout

### Navigation
- [ ] Bottom navigation works (all 5 tabs)
- [ ] Tab transitions smooth
- [ ] Back button handling correct
- [ ] No navigation stack leaks

### Dark Theme
- [ ] Text readable on dark background
- [ ] Buttons clearly visible
- [ ] Icons have good contrast
- [ ] Red accents (#D32F2F, #FF2E9E) visible

### Responsive Design
- [ ] Layouts work on different screen sizes
- [ ] Text not cut off on smaller screens
- [ ] Buttons easily tappable (48dp minimum)
- [ ] No horizontal scrolling needed

---

## ERROR HANDLING & LOGGING ✅/⚠️

### Error Handling
- [x] Try-catch blocks in async operations
- [x] FirebaseAuthException handling
- [x] FirebaseException handling
- [ ] Network error handling (no connection)
- [ ] Permission denial handling
- [ ] GPS unavailable handling

### Logging & Debugging
- [x] Debug prints throughout app
- [x] Firebase Crash Reporting enabled
- [ ] Check Firebase Console for errors:
  - [ ] No crashes reported
  - [ ] No uncaught exceptions
  - [ ] All errors are logged
- [ ] Run with: `flutter run -v` to see verbose logs

### Memory & Performance
- [ ] No memory leaks (StreamSubscriptions disposed)
- [ ] Streams properly cancelled on screen exit
- [ ] Controllers properly disposed
- [ ] Images optimized (not too large)
- [ ] Database queries optimized (use indexes)

---

## API KEYS & SECRETS 🔐

### Google Maps API
- [x] API key generated in Google Cloud Console
- [x] Key embedded in AndroidManifest.xml
- [ ] **BEFORE LAUNCH**: Restrict API key
  1. Google Cloud Console
  2. APIs & Services → Credentials
  3. Click your Maps key
  4. Add restrictions:
     - Application: Android apps
     - Package: com.example.steve_finder
     - SHA-1 Fingerprint: [YOUR_APP_SHA1]
  5. Save changes

### Firebase Credentials
- [x] google-services.json in place
- [ ] Package name matches configuration
- [ ] Firebase project ID verified
- [ ] No sensitive data in code (use env vars for production)

### API Key Fingerprint
- [ ] Get release keystore SHA-1:
  ```
  keytool -list -v -keystore steve_finder.jks -alias steve_finder_key
  ```
- [ ] Copy SHA-1 fingerprint
- [ ] Add to Google Cloud Console restrictions

---

## TESTING PROCEDURES 🧪

### Device Testing (Minimum)
- [ ] Test on Android 8.0 (API 26) device
- [ ] Test on Android 10 (API 29) device
- [ ] Test on Android 12+ (API 31+) device
- [ ] Test on tablet (landscape + portrait)

### Feature Testing
**Authentication:**
- [ ] Signup with new email
- [ ] Login with existing account
- [ ] Logout clears data
- [ ] Session persists after app restart

**Location Tracking:**
- [ ] Permission request shown
- [ ] Location updates on map (wait 30 sec)
- [ ] Location stored in Firestore
- [ ] Battery usage acceptable

**Emergency Contacts:**
- [ ] Add contact - appears in list
- [ ] Contact saved to Firestore
- [ ] Delete contact - removed from list
- [ ] SOS sends to all contacts

**SOS/Panic:**
- [ ] SOS button tapped
- [ ] Notification shown
- [ ] Message sent to Firebase
- [ ] Timestamp recorded

**Geofencing:**
- [ ] Create safe zone
- [ ] Zone saved to Firestore
- [ ] Leave zone - exit notification
- [ ] Enter zone - entry notification
- [ ] Delete zone - removed from list

**Maps:**
- [ ] Map loads without crashing
- [ ] User location visible (blue marker)
- [ ] Contact locations visible (red markers)
- [ ] Map interactive (zoom, pan)
- [ ] Updates real-time as location changes

**Notifications:**
- [ ] Foreground notification shown
- [ ] Background notification delivered
- [ ] Notification tap navigates to screen
- [ ] Sound/vibration works

### Edge Cases
- [ ] No internet connection - graceful degradation
- [ ] GPS unavailable - show error message
- [ ] Permission denied - show explanation dialog
- [ ] Low battery - app continues to work
- [ ] Screen lock - background tracking continues
- [ ] App killed - data persists in Firestore
- [ ] Multiple rapid SOS taps - handled correctly
- [ ] Multiple zones overlapping - both detected

---

## RELEASE BUILD 📦

### Build Release APK
```bash
# Clean previous builds
flutter clean

# Get dependencies
flutter pub get

# Build release APK
flutter build apk --release

# Output location:
# build/app/outputs/apk/release/app-release.apk
```

### Build App Bundle (Preferred)
```bash
# Build App Bundle for Play Store
flutter build appbundle --release

# Output location:
# build/app/outputs/bundle/release/app-release.aab
```

### Size Verification
- [ ] APK size < 50 MB
- [ ] App Bundle < 40 MB
- [ ] No unused assets included
- [ ] ProGuard/R8 minification enabled

### Release Build Testing
- [ ] Install release APK on device
- [ ] All features work as expected
- [ ] No crashes or errors
- [ ] Performance acceptable
- [ ] Battery usage normal

---

## PLAY STORE COMPLIANCE ✅/⚠️

### Target API Level
- [x] API 34+ required (Android 15)
- [x] AndroidManifest.xml set to API 34
- [x] build.gradle.kts targetSdk = 34
- [ ] Test on Android 15 device/emulator

### 64-bit Support
- [x] APP uses Gradle with 64-bit support
- [ ] Test with: `adb shell pm dump <package> | grep abis`
- [ ] Should include: armeabi-v7a AND arm64-v8a

### Privacy & Permissions
- [ ] Permissions in AndroidManifest justified
- [ ] No unused permissions declared
- [ ] Location permission essential ✓
- [ ] Notification permission essential ✓
- [ ] Internet permission essential ✓

### Content Policy
- [ ] No harmful content
- [ ] No deceptive claims
- [ ] No misleading ads
- [ ] Location tracking clearly disclosed
- [ ] Emergency disclaimer present

### Data & Privacy
- [ ] Privacy policy created
- [ ] Privacy policy linked in Play Store listing
- [ ] User data only used for stated purpose
- [ ] GDPR compliance (if applicable)
- [ ] Data retention policy transparent

---

## DOCUMENTATION ✅/⚠️

### Required Documents
- [ ] Privacy Policy (hosted URL)
  - Location data collection explained
  - Data usage explained
  - User rights explained
  - Contact email for privacy concerns

- [ ] Terms of Service (hosted URL)
  - Service description
  - User responsibilities
  - Limitation of liability
  - Emergency service disclaimer (CRITICAL)

- [ ] Emergency Disclaimer (in-app notification recommended)
  > "This app is NOT a replacement for emergency services (911).
  > In life-threatening situations, always call emergency 
  > services directly. This app may experience delays or failures."

### Store Listing Documentation
- [ ] App description (clear, concise)
- [ ] Feature list (bullet points)
- [ ] Support email (for user issues)
- [ ] Website (optional)
- [ ] Screenshots with descriptions
- [ ] Screenshot text readable at thumbnail size

---

## FINAL PRE-LAUNCH VERIFICATION ✅

- [ ] All checklist items completed
- [ ] Device testing passed without crashes
- [ ] Firebase Console shows no errors
- [ ] Release APK/Bundle created successfully
- [ ] Release build tested on device
- [ ] All permissions properly requested
- [ ] API keys restricted/secured
- [ ] Privacy policy created & linked
- [ ] Terms of service created & linked
- [ ] Emergency disclaimer ready
- [ ] Store listing graphics created
- [ ] App description finalized
- [ ] Content rating questionnaire completed
- [ ] Target audience identified
- [ ] Version number set (1.0.0+1)
- [ ] Build number ready (1)

---

## POST-LAUNCH MONITORING 📊

### Firebase Console
- [ ] Monitor Crash Reporting daily for first week
- [ ] Check Analytics for user behavior
- [ ] Monitor Performance Monitoring
- [ ] Setup alerts for crash spikes
- [ ] Monitor Cloud Messaging delivery rates

### Play Store Console
- [ ] Check rating and review feedback daily
- [ ] Respond to negative reviews
- [ ] Monitor uninstall rate
- [ ] Track organic downloads/installs
- [ ] Monitor ANR rates (crashes)

### Version Management
- [ ] Keep version numbers updated
- [ ] Plan v1.1 features based on user feedback
- [ ] Create beta testing track for updates
- [ ] Maintain changelog documentation

---

## TROUBLESHOOTING QUICK REFERENCE

**Issue**: App crashes on startup
- Check Firebase initialization
- Check google-services.json in correct location
- Review Firebase Console error logs

**Issue**: Location not updating
- Check location permission granted
- Check Geolocator settings
- Verify GPS enabled on device
- Check Firestore has location data

**Issue**: SOS notification not delivered
- Check FCM enabled in Firebase
- Verify device token registered
- Check notification permissions
- Test via Firebase Console

**Issue**: Geofence not detecting entry
- Check SafeZone has valid coordinates
- Verify GPS accuracy adequate
- Check location updates happening (30-sec)
- Test with larger radius (200m) first

**Issue**: App rejected by Play Store
- Review policy violation email
- Check privacy policy is comprehensive
- Add emergency disclaimer
- Verify no misleading claims
- Re-submit with corrections

---

## ESTIMATED TIMELINES

```
Build & Test:         2-3 hours
Account Setup:        1-2 hours
Legal Documents:      2-3 hours
Store Graphics:       2-3 hours
Store Listing:        1-2 hours
Final Submission:     1 hour
Review & Approval:    2-3 hours (automated)
─────────────────────────────
TOTAL:                11-16 hours (spread over 4-5 days)
```

---

## SIGN-OFF CHECKLIST

- [ ] I have tested all features on real Android device
- [ ] I have verified no critical crashes
- [ ] I have created all required legal documents
- [ ] I have created App Store graphics and screenshots
- [ ] I have secured API keys with restrictions
- [ ] I have built release APK/Bundle
- [ ] I am ready to submit to Play Store

**Developer Signature**: _________________ **Date**: _________

**Approval**: READY FOR PLAY STORE ✅

---

*Last Updated: February 2, 2026*
*Document Version: 1.0*
