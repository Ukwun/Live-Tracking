# Location Tracking & Real-Time Map Setup Guide

## Overview
Steve Finder now includes real-time location tracking with Google Maps integration. The app will:
- Display a live Google Map showing the user's current location
- Track the user's real-time location when "GO LIVE" button is activated
- Show a polyline path of the user's movement while tracking is active
- Display contact avatars with online status indicators
- Allow emergency panic alerts

## Setup Instructions

### 1. Google Maps API Key

#### Android Setup:
1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select an existing one
3. Enable the "Maps SDK for Android" API
4. Create an API key (Restricted to Android apps)
5. Add your app's SHA-1 certificate fingerprint:
   ```bash
   cd android
   ./gradlew signingReport
   ```
6. Add the API key to `android/app/src/main/AndroidManifest.xml`:
   ```xml
   <application>
       ...
       <meta-data
           android:name="com.google.android.geo.API_KEY"
           android:value="YOUR_API_KEY_HERE"/>
   </application>
   ```

#### iOS Setup:
1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Enable the "Maps SDK for iOS" API
3. Create an API key (Restricted to iOS apps)
4. Add your bundle identifier
5. Add the API key to `ios/Runner/AppDelegate.swift`:
   ```swift
   import GoogleMaps
   
   GMSServices.provideAPIKey("YOUR_API_KEY_HERE")
   ```

### 2. Location Permissions

#### Android (`android/app/src/main/AndroidManifest.xml`):
```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION" />
```

#### iOS (`ios/Runner/Info.plist`):
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Steve Finder needs access to your location to provide real-time tracking</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>Steve Finder needs access to your location for emergency tracking</string>
<key>NSLocationAlwaysUsageDescription</key>
<string>Steve Finder needs background location access for continuous tracking</string>
```

### 3. Flutter Dependencies

All required dependencies have been added to `pubspec.yaml`:
- `google_maps_flutter: ^2.5.0` - Google Maps widget
- `geolocator: ^10.1.0` - Location services
- `permission_handler: ^11.4.4` - Permission handling

Run `flutter pub get` to install dependencies.

### 4. Features

#### GO LIVE Button
- **Tap to Start**: Begins real-time location tracking
- **Visual Indicator**: Button changes from outlined to filled red when tracking is active
- **Status Display**: "Live Tracking Active" indicator appears at the bottom
- **Polyline Path**: A red line shows the user's movement history
- **Tap to Stop**: Tap again to stop tracking

#### Map Display
- Shows user's current location with a marker (green when idle, red when tracking)
- Displays contact avatars with online status indicators
- Shows tracking history as a red polyline
- Includes zoom controls and compass

#### Permissions
The app automatically requests location permissions on first use. Users can grant permissions for:
- **While Using**: Location access only when app is in use
- **Always**: Background location tracking for emergency situations

### 5. Real-Time Tracking Details

**Update Frequency**: Every 10 meters of movement
**Accuracy**: High accuracy GPS
**History**: Stores full tracking path during active tracking session

## Testing

To test the location tracking:

1. **Emulator**: Use Android Studio's virtual location feature or Xcode's location simulation
2. **Device**: Grant location permissions and move around with the app open
3. **GO LIVE Button**: Toggle to start/stop tracking
4. **Path Visualization**: Watch the polyline update as you move

## Architecture

The tracking system uses:
- `Geolocator.getPositionStream()` for continuous location updates
- `GoogleMap` widget for map display
- `Marker` and `Polyline` for location visualization
- State management with `StatefulWidget` for UI updates

## Troubleshooting

### Map not showing
- Verify Google Maps API key is correctly configured
- Check AndroidManifest.xml for API key placement
- Ensure location permissions are granted

### Location not updating
- Verify `ACCESS_FINE_LOCATION` permission is granted
- Check that location services are enabled on device
- Ensure you're moving more than 10 meters between updates

### Permissions not requested
- Grant permissions manually in device settings
- Reinstall the app to retrigger permission prompt

## Future Enhancements

Potential features for future versions:
- Backend integration to store tracking history
- Share location with trusted contacts
- Geofence alerts
- Custom tracking intervals
- Tracking history playback
- Battery optimization for long tracking sessions
