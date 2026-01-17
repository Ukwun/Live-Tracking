# Phase 2 Next Steps - Implementation Roadmap

## Overview
Phase 2 has 6 tasks total. **Tasks 1-6 are now COMPLETE** (code structure, FCM setup, History/Profile/Settings screens, and navigation integration).

**Remaining Tasks**: 3 advanced features to implement

---

## Task 7: Notifications Handler - Local Notifications
### Status: ⏳ NOT STARTED

### Objective
Display local notifications in the app when it's running in the foreground, and handle notification taps to navigate to relevant screens.

### Implementation Details

#### Step 1: Add Dependency
```bash
flutter pub add flutter_local_notifications
```

#### Step 2: Create NotificationHandler Service
Location: Update existing NotificationService class in lib/main_backup.dart

```dart
class NotificationHandler {
  static final NotificationHandler _instance = NotificationHandler._internal();
  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  factory NotificationHandler() {
    return _instance;
  }

  NotificationHandler._internal();

  Future<void> initializeLocalNotifications() async {
    const AndroidInitializationSettings androidInitializationSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    const DarwinInitializationSettings iOSInitializationSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    final InitializationSettings initializationSettings =
        InitializationSettings(
      android: androidInitializationSettings,
      iOS: iOSInitializationSettings,
    );

    await _flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
  }

  Future<void> showSOSAlertNotification(
    String title,
    String contactName,
    int contactsNotified,
  ) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'sos_alerts',
      'SOS Alerts',
      channelDescription: 'Notifications for SOS alerts',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );

    const DarwinNotificationDetails iosPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final NotificationDetails platformChannelSpecifics =
        NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iosPlatformChannelSpecifics,
    );

    await _flutterLocalNotificationsPlugin.show(
      0,
      'SOS Alert',
      'Contact added: $contactName ($contactsNotified total)',
      platformChannelSpecifics,
      payload: 'sos_alert',
    );
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final String? payload = response.payload;
    if (payload == 'sos_alert') {
      // Navigate to HistoryScreen
    }
  }
}
```

#### Step 3: Integration
- Initialize NotificationHandler in main() after NotificationService
- Call `showSOSAlertNotification()` when SOS alert is sent
- Update FirebaseService.sendSOSAlert() to trigger local notification

### Files to Modify
- pubspec.yaml: Add flutter_local_notifications
- lib/main_backup.dart: Add NotificationHandler class, integrate with SOS flow

### Testing
- [ ] Trigger SOS alert and verify local notification shows
- [ ] Tap notification and verify navigation works
- [ ] Test with app in foreground
- [ ] Verify sound/vibration on Android and iOS

---

## Task 8: Real-time Location Sync
### Status: ⏳ NOT STARTED

### Objective
Periodically sync user's current location to Firestore every 30 seconds, enabling real-time tracking of all app users.

### Implementation Details

#### Step 1: Extend LocationService
```dart
class LocationService {
  Timer? _locationUpdateTimer;
  static const int _updateIntervalSeconds = 30;

  Future<void> startContinuousLocationUpdates(
    String userId,
    FirebaseService firebaseService,
  ) async {
    // Initial update
    await _updateLocationInFirestore(userId, firebaseService);

    // Periodic updates
    _locationUpdateTimer = Timer.periodic(
      const Duration(seconds: _updateIntervalSeconds),
      (_) async {
        await _updateLocationInFirestore(userId, firebaseService);
      },
    );
  }

  Future<void> _updateLocationInFirestore(
    String userId,
    FirebaseService firebaseService,
  ) async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      );

      await firebaseService.updateUserLocation(
        position.latitude,
        position.longitude,
      );

      print('Location synced: ${position.latitude}, ${position.longitude}');
    } catch (e) {
      print('Error updating location: $e');
    }
  }

  void stopContinuousLocationUpdates() {
    _locationUpdateTimer?.cancel();
    _locationUpdateTimer = null;
  }
}
```

#### Step 2: Integrate with AuthFlow
- Start continuous updates after successful login
- Stop updates on logout
- Add to HomeScreen initState

#### Step 3: Add Battery Optimization
- Use distance filter (10m minimum between updates)
- Adjust accuracy based on network status
- Stop updates when app is in background (optional)

### Files to Modify
- lib/main_backup.dart: 
  - Extend LocationService with startContinuousLocationUpdates()
  - Add to _HomeScreenState.initState()
  - Add to logout flow in ProfileScreen

### Testing
- [ ] Verify Firestore user document updates every 30s
- [ ] Check location accuracy and precision
- [ ] Monitor battery consumption
- [ ] Test with app backgrounded
- [ ] Verify updates stop on logout

---

## Task 9: Geofencing Alerts System
### Status: ⏳ NOT STARTED

### Objective
Define safe zones (home, work, etc.), detect when user enters/exits zones, and trigger alerts with visual feedback.

### Implementation Details

#### Step 1: Add Geofencing Data Model
```dart
class SafeZone {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final String type; // 'home', 'work', 'custom'
  final DateTime createdAt;
  bool isActive;

  SafeZone({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.type,
    required this.createdAt,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'radiusMeters': radiusMeters,
      'type': type,
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive,
    };
  }
}
```

#### Step 2: Extend FirebaseService with Zone Management
```dart
// In FirebaseService
Future<void> addSafeZone(SafeZone zone) async {
  try {
    final user = _auth.currentUser;
    if (user != null) {
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('safeZones')
          .add(zone.toMap());
    }
  } catch (e) {
    print('Error adding safe zone: $e');
  }
}

Stream<QuerySnapshot> getSafeZones() {
  final user = _auth.currentUser;
  if (user != null) {
    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('safeZones')
        .snapshots();
  }
  return const Stream.empty();
}
```

#### Step 3: Extend LocationService with Geofencing
```dart
// In LocationService
Future<void> checkGeofences(
  double userLat,
  double userLng,
  List<SafeZone> zones,
) async {
  for (final zone in zones) {
    if (!zone.isActive) continue;

    final distance = Geolocator.distanceBetween(
      userLat,
      userLng,
      zone.latitude,
      zone.longitude,
    );

    final isInZone = distance <= zone.radiusMeters;
    
    // Store previous zone state and compare
    // Trigger alerts on entry/exit
    
    if (isInZone) {
      print('User entered ${zone.name}');
      // Trigger entry notification
    } else {
      print('User left ${zone.name}');
      // Trigger exit notification
    }
  }
}
```

#### Step 4: Create Geofencing UI (Optional Settings Screen Addition)
- Add "Manage Safe Zones" button in SettingsScreen
- Create ZonesScreen with:
  - List of existing zones (home, work)
  - Add new zone with map picker
  - Delete zone functionality
  - Zone radius adjustment

### Files to Modify
- lib/main_backup.dart:
  - Add SafeZone model class
  - Extend FirebaseService with zone management
  - Extend LocationService with geofencing logic
  - Create optional GeofencingScreen/ZonesScreen
  - Integrate checkGeofences() into location update flow

### Testing
- [ ] Create test zones in Firestore
- [ ] Navigate and verify zone entry detection
- [ ] Verify zone exit detection
- [ ] Test with multiple overlapping zones
- [ ] Verify notifications trigger appropriately
- [ ] Test zone enable/disable toggle

---

## Implementation Priority
1. **Task 7 (Notifications)** - HIGH PRIORITY
   - Required for user feedback on SOS actions
   - Enhances user experience significantly
   - Relatively straightforward implementation

2. **Task 8 (Location Sync)** - HIGH PRIORITY
   - Core feature enabling real-time tracking
   - Required for other features to work
   - Must complete before geofencing

3. **Task 9 (Geofencing)** - MEDIUM PRIORITY
   - Advanced feature adding safety value
   - Can be phased in after core features
   - Depends on location sync working properly

---

## Integration Checklist Before Each Task
- [ ] Review Firestore security rules to support new collections
- [ ] Verify permissions are properly requested
- [ ] Test with Firebase local emulator
- [ ] Ensure error handling is comprehensive
- [ ] Test on both Android and iOS
- [ ] Verify battery/performance impact
- [ ] Update pubspec.yaml and run pub get

---

## Dependencies Summary
- `flutter_local_notifications`: ^17.0.0 (for Task 7)
- `geolocator`: ^10.1.0 (already added - used in Tasks 8-9)
- `google_maps_flutter`: ^2.5.0 (already added - can be used for zone map picker)

---

## Notes
- All three remaining tasks enhance the core tracking/safety functionality
- Tasks 8-9 build on LocationService already implemented in Phase 1
- Consider implementing a geofencing UI as part of SettingsScreen update
- Real-time location sync will consume battery - consider optimization flags
