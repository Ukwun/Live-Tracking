# Quick Setup Guide - Steve Finder

## Current Status
✅ **All core features implemented and ready to use**

---

## What You Have

### 1. **Complete UI Framework**
- 7 Screens (Intro, Auth, Onboarding, Home, Map, Contacts, etc.)
- Beautiful dark theme with red/pink accents
- Responsive design for all devices

### 2. **Core Services**
- Location tracking (real-time)
- Firebase authentication
- Firestore database
- Emergency contact management
- SOS alert system

### 3. **Database Structure**
```
Firestore:
  ├── users/
  │   ├── {userId}
  │   │   ├── email
  │   │   ├── fullName
  │   │   ├── latitude/longitude
  │   │   ├── lastLocationUpdate
  │   │   └── emergencyContacts/
  │   │       └── {contactId}
  │   │           ├── name
  │   │           ├── phone
  │   │           └── addedAt
  │
  └── sosAlerts/
      ├── userId
      ├── latitude/longitude
      ├── timestamp
      └── contactsNotified
```

---

## To Get Started

### Step 1: Setup Firebase
1. Go to [Firebase Console](https://console.firebase.google.com)
2. Create new project → "steve_finder"
3. Enable Authentication (Email/Password)
4. Create Firestore Database (production mode)
5. Download google-services.json (Android) / GoogleService-Info.plist (iOS)
6. Add files to respective platform folders

### Step 2: Setup Google Maps
1. Go to [Google Cloud Console](https://console.cloud.google.com)
2. Enable Maps SDK for Android and iOS
3. Get API key
4. Add to:
   - `android/app/src/main/AndroidManifest.xml`:
   ```xml
   <meta-data android:name="com.google.android.geo.API_KEY" 
              android:value="YOUR_API_KEY"/>
   ```
   - `ios/Runner/Info.plist`:
   ```xml
   <key>GMSApiKey</key>
   <string>YOUR_API_KEY</string>
   ```

### Step 3: Get Dependencies
```bash
cd Steve_Finder
flutter pub get
```

### Step 4: Run the App
```bash
flutter run
```

---

## Features Overview

### 🏠 **Home Screen**
- View all tracked contacts
- Real-time location updates
- Quick call/SMS buttons
- Emergency SOS button
- Contact details modal

### 🗺️ **Map Screen**
- Live map with contact markers
- Your location (blue marker)
- Contact locations (red markers)
- Zoom and pan controls

### 📞 **Emergency Contacts**
- Add emergency contacts
- Delete contacts
- Real-time sync with Firestore
- Used for SOS alerts

### 🆘 **SOS Alert**
- One-tap emergency alert
- Sends your location to all contacts
- Logged in database
- Contact count tracked

### 🔐 **Authentication**
- Email/password signup
- User login
- Profile creation
- Onboarding flow

---

## File Organization

```
lib/
├── main_backup.dart             # Main app entry point
├── models/
│   ├── user_model.dart          # User & EmergencyContact
│   └── location_model.dart      # LocationData & SOSAlert
└── services/
    ├── auth_service.dart        # Auth operations
    ├── location_service.dart    # Location tracking
    └── database_service.dart    # Firestore operations
```

---

## Environment Setup

### Android
1. Min SDK: 21
2. Target SDK: 33+
3. Add to AndroidManifest.xml:
```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION" />
<uses-permission android:name="android.permission.INTERNET" />
```

### iOS
1. Min deployment: 11.0
2. Add to Info.plist:
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>We need your location to track and help you</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>We need background location access for tracking</string>
```

---

## Common Tasks

### Add a New Feature
1. Create service in `lib/services/`
2. Add models in `lib/models/` if needed
3. Build UI in `main_backup.dart`
4. Use service in widget

### Update Firestore Structure
1. Edit DatabaseService in `lib/services/database_service.dart`
2. Update models accordingly
3. Update security rules in Firebase Console

### Test Location Feature
1. Android: Use Android Emulator with location mock
2. iOS: Use Xcode simulator with location simulation
3. Real device: Grant location permissions

### Deploy to Play Store
```bash
flutter build appbundle --release
# Upload to Play Console
```

### Deploy to App Store
```bash
flutter build ios --release
# Use Xcode to submit
```

---

## Key Classes & Methods

### LocationService
```dart
LocationService().getCurrentLocation()      // Get current location
LocationService().getLocationStream()       // Stream of location updates
LocationService().calculateDistance()       // Distance between points
```

### AuthService
```dart
AuthService().signUp()                      // Register user
AuthService().login()                       // Login user
AuthService().logout()                      // Logout user
```

### DatabaseService
```dart
DatabaseService().addEmergencyContact()    // Add contact
DatabaseService().removeEmergencyContact() // Remove contact
DatabaseService().getEmergencyContacts()   // Get stream of contacts
DatabaseService().sendSOSAlert()           // Send emergency alert
```

---

## Troubleshooting

### Location Permission Issues
- Check AndroidManifest.xml permissions
- Check Info.plist iOS permissions
- Request permissions at runtime
- Test on real device (emulator may have issues)

### Map Not Displaying
- Verify Google Maps API key
- Check internet connection
- Ensure location permission granted
- Check Maps SDK is enabled

### Firebase Connection Issues
- Verify google-services.json/GoogleService-Info.plist
- Check Firebase project ID
- Ensure auth method is enabled
- Check Firestore rules allow access

### Real-time Updates Not Working
- Verify Firestore rules allow reading
- Check internet connection
- Ensure StreamBuilder is used
- Check Firestore has data

---

## Next Steps

1. ✅ Test all screens and features
2. ✅ Setup Firebase and Google Maps
3. ✅ Test location tracking
4. ✅ Add more emergency contacts
5. ✅ Test SOS functionality
6. ⏭️ Phase 2: Add notifications
7. ⏭️ Phase 3: Deploy to app stores

---

## Support Files

- **DEVELOPMENT_ROADMAP.md** - Detailed roadmap and timeline
- **IMPLEMENTATION_COMPLETE.md** - What was completed
- **README.md** - Original project info

---

## Questions?

Refer to:
- Flutter docs: https://flutter.dev
- Firebase docs: https://firebase.google.com/docs
- Google Maps Flutter: https://pub.dev/packages/google_maps_flutter
- Geolocator: https://pub.dev/packages/geolocator

---

**Ready to launch! 🚀**
