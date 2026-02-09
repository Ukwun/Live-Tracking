# TASK 10: Testing Instructions

## Quick Start (2 minutes)

```bash
cd c:\DEV.2\Steve_Finder
flutter pub get        # Fetch dependencies (done previously)
flutter run --no-fast-start     # Start app on emulator/device
```

---

## Test Suite 1: Session Persistence ✅

### Objective
Verify users stay logged in when app restarts (no forced re-login).

### Prerequisites
- Have a test account already created in Firebase Auth
- Know the test email and password

### Steps

1. **Login Test**
   ```
   a) See IntroScreen
   b) Tap "Sign In" tab
   c) Enter test email (e.g., test@example.com)
   d) Enter password (e.g., Test123!)
   e) Tap "Sign In"
   f) ✅ Should see HomeScreen with contacts list
   ```

2. **Session Persistence Test**
   ```
   a) From HomeScreen, close app completely (swipe up on Android/iOS)
   b) Wait 2 seconds
   c) Reopen app
   d) ✅ Should see HomeScreen immediately (NOT IntroScreen)
   e) ✅ Should NOT be asked to log in again
   ```

3. **Logout Test**
   ```
   a) From HomeScreen, go to ProfileScreen (tap Profile button)
   b) Scroll down and tap "Logout" button
   c) ✅ Should see IntroScreen
   d) Close and reopen app
   e) ✅ Should still see IntroScreen (not logged in anymore)
   ```

### Expected Results
- ✅ Users stay logged in after restart
- ✅ Logout actually logs out
- ✅ No forced re-authentication

### If Test Fails
```
Symptom: Always see IntroScreen even after login
  └─ Check: AuthCheckScreen added correctly
  └─ Check: SteveFinder widget uses AuthCheckScreen as home
  └─ Check: Firebase initialized before AuthCheckScreen

Symptom: Logout doesn't work
  └─ Check: locationService.stopContinuousLocationUpdates() exists
  └─ Check: _auth.signOut() is called
```

---

## Test Suite 2: Phone Calling 📞

### Objective
Verify phone calling opens the actual phone dialer.

### Prerequisites
- Be on HomeScreen with at least one contact
- Contact should have a phone number (emergency contacts list shows phone)

### Steps

1. **Find a Contact**
   ```
   a) HomeScreen shows list of contacts (tracked people)
   b) Look for a contact with a phone number
   c) Tap on any contact to open detail modal
   d) ✅ Should see contact details with Call, Message, Map buttons
   ```

2. **Test Phone Call**
   ```
   a) In contact detail modal, tap "Call" button
   b) Wait 1-2 seconds
   c) ✅ Phone dialer should open
   d) ✅ Phone number should be pre-filled
   e) Do NOT tap call (testing only)
   f) Hit back to return to app
   ```

3. **Test Error Handling (Optional)**
   ```
   a) Edit a contact to have empty phone number (if possible)
   b) Tap Call again
   c) ✅ Should see error snackbar: "Could not call {name}"
   ```

### Expected Results
- ✅ Call button shows "Calling {name}..." snackbar
- ✅ Phone dialer opens with contact's number pre-filled
- ✅ Back returns to app
- ✅ Errors show red snackbar

### If Test Fails
```
Symptom: Nothing happens when tapping Call
  └─ Check: url_launcher: ^6.2.0 added to pubspec.yaml
  └─ Check: makePhoneCall() method exists in FirebaseService
  └─ Check: Android permission CALL_PHONE added
  └─ Try: flutter pub get

Symptom: Error snackbar shows but phone doesn't open
  └─ Check: Phone number has digits (try: 555-1234 format)
  └─ Check: Phone is enabled on device
```

---

## Test Suite 3: SMS Sending 💬

### Objective
Verify SMS sends pre-filled SOS message.

### Prerequisites
- Be on HomeScreen with at least one contact
- Contact should have a phone number

### Steps

1. **Test SMS Send**
   ```
   a) Open contact detail modal (tap on contact)
   b) Tap "Message" button (blue sms icon)
   c) Wait 1-2 seconds
   d) ✅ SMS app should open
   e) ✅ Phone number should be pre-filled (in To: field)
   f) ✅ Message should be pre-filled: 
      "Hi {name}, this is an SOS message from Steve Finder App. I need help!"
   g) Do NOT send SMS (testing only)
   h) Hit back to return to app
   ```

2. **Verify Message Text**
   ```
   a) Look in SMS app body field
   b) ✅ Should contain: "SOS message from Steve Finder App"
   c) ✅ Should have contact name in greeting
   ```

### Expected Results
- ✅ SMS app opens immediately
- ✅ Phone number pre-filled
- ✅ SOS message pre-filled
- ✅ User can edit and send or go back

### If Test Fails
```
Symptom: SMS app doesn't open
  └─ Check: sendSMS() method exists
  └─ Check: Phone number is valid
  └─ Check: SMS app installed on device

Symptom: Phone number not pre-filled
  └─ Check: contact.phone is not null
  └─ Check: Phone number format valid
```

---

## Test Suite 4: Onboarding Data Persistence 💾

### Objective
Verify user profile data is saved to Firestore after signup.

### Prerequisites
- Have access to Firebase Console to check Firestore
- Have a new test email ready (not previously signed up)

### Steps

1. **Create New Account with Onboarding**
   ```
   a) Logout (if logged in)
   b) See IntroScreen
   c) Tap "Sign Up" tab
   d) Fill in form:
      - Email: newtestuser@example.com
      - Password: Test123!
      - Confirm password: Test123!
   e) Tap "Sign Up"
   f) ✅ Should see OnboardingScreen (full name, email, phone)
   ```

2. **Fill Onboarding**
   ```
   a) Full Name: John Test User
   b) Phone: 555-1234567
   c) ✅ All fields required (can't continue with blanks)
   d) Tap "Continue"
   e) ✅ Should show loading spinner while saving
   f) ✅ Should navigate to HomeScreen
   ```

3. **Verify Data in Firestore**
   ```
   a) Go to Firebase Console (console.firebase.google.com)
   b) Select your project
   c) Go to Firestore Database
   d) Collection: "users"
   e) Document: (should match user UID)
   f) ✅ Check fields exist:
      {
        "uid": "...",
        "email": "newtestuser@example.com",
        "fullName": "John Test User",        ← NEW! ✅
        "phone": "555-1234567",              ← NEW! ✅
        "latitude": ...,
        "longitude": ...,
        "lastLocationUpdate": ...
      }
   ```

4. **Test Error Handling**
   ```
   a) Create another new account
   b) Get to onboarding
   c) Leave one field empty (e.g., phone)
   d) Tap Continue
   e) ✅ Should see error: "Please fill in all fields"
   f) ✅ Should NOT navigate away
   ```

### Expected Results
- ✅ Onboarding screen appears after signup
- ✅ All fields are required
- ✅ Loading spinner shows while saving
- ✅ Data appears in Firestore (fullName, phone)
- ✅ Empty fields show validation error

### If Test Fails
```
Symptom: Firestore shows permission-denied error
  └─ Check: Firestore security rules are updated
  └─ Check: Rule allows authenticated users to write to their own doc
  └─ This requires user to update rules in Firebase Console

Symptom: Data saved but fields missing
  └─ Check: updateUserProfile() called with correct parameters
  └─ Check: fullName and phone not trimmed incorrectly

Symptom: Can continue with empty fields
  └─ Check: Validation check in _handleContinue()
  └─ Check: isEmpty() check for all fields
```

---

## Test Suite 5: Logout Cleanup 🔌

### Objective
Verify location tracking stops when user logs out.

### Prerequisites
- Permissions already granted (location access)
- Be logged in and on HomeScreen

### Steps

1. **Baseline Location Check**
   ```
   a) Be on HomeScreen
   b) Wait 30 seconds (location update cycle)
   c) Go to Firestore Console
   d) Check user document "latitude" and "longitude" fields
   e) ✅ Location should be updating every ~30 seconds
   ```

2. **Logout and Check**
   ```
   a) From HomeScreen, go to ProfileScreen
   b) Scroll down, tap "Logout"
   c) ✅ Should return to IntroScreen immediately
   d) Wait 2 minutes
   e) Go to Firestore Console
   f) Check user document again
   g) ✅ Location should NOT have updated (same as before logout)
   h) ✅ Location tracking stopped ✓
   ```

3. **Re-login and Check**
   ```
   a) Log back in with same account
   b) Get to HomeScreen
   c) Wait 30 seconds
   d) Go to Firestore Console
   e) ✅ Location should be updating again
   ```

### Expected Results
- ✅ Location updates every 30 seconds while logged in
- ✅ Location stops updating after logout
- ✅ Location resumes when logging back in
- ✅ Battery and GPS not wasted after logout

### If Test Fails
```
Symptom: Location still updating after logout
  └─ Check: LocationService().stopContinuousLocationUpdates() exists
  └─ Check: Called in logout() before signOut()
  └─ Check: LocationService._updateTimer is cancelled

Symptom: Firestore permission-denied error
  └─ Check: Security rules allow user to update their own document
```

---

## Test Suite 6: Error Handling 🚨

### Objective
Verify user sees meaningful error messages on failures.

### Prerequisites
- Be on HomeScreen
- Have Firestore rules NOT updated (to trigger permission errors)

### Steps

1. **Test Missing Phone Number**
   ```
   a) Find/Create contact with empty phone number
   b) Tap Call
   c) ✅ Should see red snackbar: "Could not call {name}"
   ```

2. **Test Missing Name**
   ```
   a) Try to add emergency contact with empty name
   b) ✅ Should see validation error before saving
   ```

3. **Test Network Error (Optional)**
   ```
   a) Turn off WiFi/Mobile data
   b) Try to save emergency contact
   c) ✅ Should see error snackbar about network
   d) Turn connection back on
   ```

4. **Test Firestore Permission Error**
   ```
   a) Try to add emergency contact (if Firestore rules not updated)
   b) ✅ Should see error snackbar with "permission-denied"
   c) User knows to update Firestore rules
   ```

### Expected Results
- ✅ All failures show error snackbar
- ✅ User knows what went wrong
- ✅ No silent failures
- ✅ Can retry after fixing issue

### If Test Fails
```
Symptom: No error shown, app just hangs
  └─ Check: try-catch blocks exist
  └─ Check: Error snackbars shown in catch blocks
  └─ Check: UI updated with setState after error

Symptom: Error message is too vague
  └─ Check: Error message includes exception details
  └─ Consider improving error messaging in future tasks
```

---

## Complete Test Checklist

Print this out and check off as you test:

### Authentication
- [ ] New user signup works
- [ ] User can fill onboarding
- [ ] User data saves to Firestore
- [ ] Existing user can login
- [ ] User stays logged in after restart
- [ ] Logout returns to IntroScreen
- [ ] Cannot re-login after logout

### Phone Features
- [ ] Call button opens phone dialer
- [ ] Call with empty number shows error
- [ ] SMS button opens SMS app
- [ ] SMS pre-fills phone number
- [ ] SMS pre-fills SOS message

### Data & Location
- [ ] User profile shows saved name/phone
- [ ] Location updates every 30 seconds
- [ ] Location stops after logout
- [ ] Location resumes after re-login

### Error Handling
- [ ] Missing fields show validation error
- [ ] Call/SMS failures show snackbar
- [ ] Firestore permission error shows message
- [ ] No crashes on any error
- [ ] All errors are recoverable

### Performance
- [ ] App loads in < 2 seconds
- [ ] Transitions are smooth
- [ ] No jank or lag
- [ ] Battery usage reasonable

---

## Performance Baseline

Check these numbers to establish baseline:

### Memory Usage
```
Before opening app: _ MB
After opening app: _ MB
After 5 min of use: _ MB
After logout: _ MB
```

### Location Update Interval
```
Check Firestore timestamp every 30 seconds
First update: __ seconds
Second update: __ seconds
Average: __ seconds
Acceptable: 25-35 seconds
```

### Battery Drain (if device shows)
```
Drain rate before login: _%/hour
Drain rate after login: _%/hour
Drain rate after logout: _%/hour
Expected: Rate should return to baseline after logout
```

---

## Troubleshooting Guide

### App Won't Start
```
Error: "No Provider of X found"
  └─ Solution: Check Firebase initialization in main()

Error: "MissingPluginException"
  └─ Solution: Run flutter clean && flutter pub get

Error: "Gradle build failed"
  └─ Solution: Check Android compileSdk and targetSdk match
```

### Phone Call Doesn't Work
```
Error: "Could not launch phone call"
  └─ Check: CALL_PHONE permission in AndroidManifest.xml
  └─ Check: Phone number has digits only (555-1234)
  └─ Check: Phone app available on device

Note: On emulator, might not have phone calling
  └─ Test on physical device for definitive result
```

### SMS Doesn't Open
```
Error: "Could not launch SMS"
  └─ Check: SMS app installed (some devices may not have)
  └─ Check: Phone number format is valid
  └─ Try: Test with actual phone number from real contact
```

### Data Not Saved to Firestore
```
Error: "permission-denied: Missing or insufficient permissions"
  └─ MUST: Update Firestore security rules in Firebase Console
  └─ See: PROJECT_ANALYSIS_EXECUTIVE_SUMMARY.md for rules

Error: "The left operand can't be null"
  └─ Check: User is actually logged in (check Firebase Auth)
  └─ Check: _firestore initialized properly
```

### User Doesn't Stay Logged In
```
Check AuthCheckScreen exists in main.dart
  └─ Should be around line 1042

Check SteveFinder widget uses AuthCheckScreen
  └─ home: const AuthCheckScreen()

Check Firebase auth initialized
  └─ FirebaseAuth.instance.authStateChanges()
```

### Location Doesn't Stop After Logout
```
Check LocationService().stopContinuousLocationUpdates() called
  └─ Should be in logout() method

Check _updateTimer is cancelled
  └─ Should be in stopContinuousLocationUpdates()
```

---

## When All Tests Pass ✅

1. **Document Results**
   - Save screenshots of successful features
   - Note any issues encountered
   - Record performance metrics

2. **Firestore Rules Update**
   - User must update Firestore rules in Firebase Console
   - Test again with rules in place
   - Verify Firestore operations work

3. **Code Review**
   - Check for any warnings from `flutter analyze`
   - Review changed code for quality
   - Ensure no regressions

4. **Ready for Production**
   - App is ready for Play Store deployment
   - All core features working
   - All blockers resolved

---

## Still Having Issues?

Check these files for more info:
- [TASK_10_CORE_FIXES_COMPLETE.md](TASK_10_CORE_FIXES_COMPLETE.md) - Detailed implementation info
- [TASK_10_BEFORE_AFTER.md](TASK_10_BEFORE_AFTER.md) - What changed and why
- [TASK_10_QUICK_REFERENCE.md](TASK_10_QUICK_REFERENCE.md) - Quick lookup guide
- [PROJECT_ANALYSIS_EXECUTIVE_SUMMARY.md](PROJECT_ANALYSIS_EXECUTIVE_SUMMARY.md) - Issues + Firestore rules

**Questions?** Check the analysis document for all 17 identified issues and solutions.

---

**Status**: Ready for testing! Run `flutter run --no-fast-start` and start with Test Suite 1.
