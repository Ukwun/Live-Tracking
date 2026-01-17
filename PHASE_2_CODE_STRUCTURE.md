# Phase 2 Code Structure Reference

## File: lib/main_backup.dart

### Complete Widget Hierarchy

```
main()
├── FirebaseApp initialization
├── NotificationService initialization
└── MyApp (MaterialApp)
    └── AuthScreen (Initial route)
        ├── Intro1Screen
        ├── Intro2Screen
        ├── LoginTabView
        │   └── LoginScreen
        └── SignupTabView
            └── SignupScreen

HomeScreen (Main app screen)
├── AppBar with Settings button → SettingsScreen
├── Emergency SOS Button
└── TrackedContacts ListView
    └── Contact Details Modal
        ├── Call/Message/Map buttons
        ├── History button → HistoryScreen
        └── Profile button → ProfileScreen

HistoryScreen ⭐ NEW
├── AppBar with back button
└── SOS Alerts StreamBuilder
    └── Alert List
        └── Alert Card (timestamp, contacts, location)

ProfileScreen ⭐ NEW
├── AppBar with Edit button
├── User Avatar
├── Profile Fields
│   ├── Email (read-only)
│   ├── Full Name (editable)
│   └── Phone (editable)
├── Save Changes button (conditional)
└── Logout button

SettingsScreen ⭐ NEW
├── AppBar with back button
└── Settings Sections
    ├── Notifications (toggles)
    ├── Privacy (toggles)
    ├── Display (toggles)
    └── About (links)

MapScreen
├── Google Maps widget
├── User location marker
└── Contact location markers

EmergencyContactsScreen
├── Contact List
└── Contact management (add/delete)

FireScreen
└── Category cards for different situations
```

---

## Service Layer Architecture

### FirebaseService (Singleton)
```dart
class FirebaseService {
  // Authentication
  - signUpWithEmail()
  - loginWithEmail()
  - logout()
  - getCurrentUser()

  // Location
  - updateUserLocation()

  // Emergency Contacts
  - addEmergencyContact()
  - removeEmergencyContact()
  - getEmergencyContacts()

  // SOS Alerts
  - sendSOSAlert()
  - getSOSAlertsHistory() ⭐ NEW

  // Firestore references
  - _auth (FirebaseAuth)
  - _firestore (FirebaseFirestore)
}
```

### LocationService (Singleton)
```dart
class LocationService {
  // Location access
  - getCurrentLocation()
  - getLocationUpdates()
  - checkLocationPermission()
  - requestLocationPermission()

  // Calculations
  - calculateDistance()
  - getBearing()

  // For Phase 2 Task 8 (not yet implemented)
  - startContinuousLocationUpdates()
  - stopContinuousLocationUpdates()
}
```

### NotificationService (Singleton) ⭐ PHASE 2 ADDITION
```dart
class NotificationService {
  // FCM initialization
  - initializeNotifications()
  - getFCMToken()

  // Topic management
  - subscribeToTopic()
  - unsubscribeFromTopic()

  // Message sending
  - sendNotificationToDevice()

  // Message handling (private)
  - _showNotificationUI()
  - _handleMessageClick()
}
```

---

## Data Models

### Location Models (lib/models/location_model.dart)
```dart
class LocationData {
  - latitude: double
  - longitude: double
  - accuracy: double
  - altitude: double
  - speed: double
  - timestamp: DateTime
}

class SOSAlert {
  - id: String
  - userId: String
  - latitude: double
  - longitude: double
  - timestamp: DateTime
  - contactsNotified: int
}
```

### User Models (lib/models/user_model.dart)
```dart
class User {
  - email: String
  - fullName: String
  - latitude: double
  - longitude: double
  - createdAt: DateTime
}

class EmergencyContact {
  - id: String
  - name: String
  - phone: String
  - addedAt: DateTime
}
```

### Phase 2 Models (to be added)
```dart
class SafeZone {
  - id: String
  - name: String
  - latitude: double
  - longitude: double
  - radiusMeters: double
  - type: String ('home', 'work', 'custom')
  - isActive: bool
}
```

---

## Firestore Collections Structure

### Current Collections
```
users/
├── {userId}
    ├── email: string
    ├── fullName: string
    ├── latitude: number
    ├── longitude: number
    ├── lastLocationUpdate: timestamp
    └── emergencyContacts/ (subcollection)
        └── {contactId}
            ├── name: string
            ├── phone: string
            └── addedAt: timestamp

sosAlerts/
├── {alertId}
    ├── userId: string
    ├── latitude: number
    ├── longitude: number
    ├── timestamp: timestamp
    └── contactsNotified: number
```

### Phase 2 Collections (to be added)
```
safeZones/
├── {zoneId}
    ├── userId: string
    ├── name: string
    ├── latitude: number
    ├── longitude: number
    ├── radiusMeters: number
    ├── type: string
    ├── isActive: boolean
    └── createdAt: timestamp
```

---

## New Screen Implementations

### HistoryScreen Code Structure
```dart
class HistoryScreen extends StatefulWidget
class _HistoryScreenState extends State<HistoryScreen>
  - _firebaseService: FirebaseService
  - build():
    ├── Scaffold with AppBar
    ├── StreamBuilder<QuerySnapshot>
    │   └── stream: getSOSAlertsHistory()
    ├── SizedList of alerts
    │   └── Alert cards with:
    │       ├── Timestamp
    │       ├── Contacts notified count
    │       └── Location coordinates
    └── Empty state UI

  - _formatDateTime(): String
```

**Location**: Lines 1937-2100
**Lines**: ~163

### ProfileScreen Code Structure
```dart
class ProfileScreen extends StatefulWidget
class _ProfileScreenState extends State<ProfileScreen>
  - _firebaseService: FirebaseService
  - _fullNameController: TextEditingController
  - _phoneController: TextEditingController
  - _isEditing: bool
  - initState(): Load user data
  - build():
    ├── Scaffold with AppBar (Edit/Done button)
    ├── SingleChildScrollView
    ├── User Avatar (gradient with initials)
    ├── Profile Fields (email, name, phone)
    ├── Save Changes button (conditional)
    └── Logout button

  - _loadUserData(): Future<void>
  - _buildProfileField(): Widget
  - dispose(): Cleanup controllers
```

**Location**: Lines 2138-2350
**Lines**: ~212

### SettingsScreen Code Structure
```dart
class SettingsScreen extends StatefulWidget
class _SettingsScreenState extends State<SettingsScreen>
  - _notificationsEnabled: bool
  - _locationSharingEnabled: bool
  - _darkModeEnabled: bool
  - build():
    ├── Scaffold with AppBar
    ├── ListView of settings
    │   ├── Notifications Section
    │   │   ├── Push Notifications toggle
    │   │   └── Sound Alerts toggle
    │   ├── Privacy Section
    │   │   ├── Location Sharing toggle
    │   │   └── Background Location toggle
    │   ├── Display Section
    │   │   └── Dark Mode toggle
    │   └── About Section
    │       ├── Version display
    │       ├── Privacy Policy link
    │       └── Terms of Service link

  - _buildSettingSection(): Widget
  - _buildToggleSetting(): Widget
  - _buildSimpleSetting(): Widget
```

**Location**: Lines 2389-2650
**Lines**: ~261

---

## Key Integration Points

### Navigation Flow
```dart
// In HomeScreen AppBar
GestureDetector(
  onTap: () => Navigator.push(
    context,
    MaterialPageRoute(builder: (context) => const SettingsScreen()),
  ),
)

// In Contact Details Modal
_buildActionButton(Icons.history, 'History', Color(0xFFFF2E9E), () {
  Navigator.pop(context);
  Navigator.push(
    context,
    MaterialPageRoute(builder: (context) => const HistoryScreen()),
  );
}),

_buildActionButton(Icons.person, 'Profile', Color(0xFFD32F2F), () {
  Navigator.pop(context);
  Navigator.push(
    context,
    MaterialPageRoute(builder: (context) => const ProfileScreen()),
  );
}),
```

### Firestore Query (HistoryScreen)
```dart
StreamBuilder<QuerySnapshot>(
  stream: _firebaseService.getSOSAlertsHistory(),
  builder: (context, snapshot) {
    // Handle loading/error states
    // Build list of alert cards
  },
)
```

---

## Color Scheme Reference

Used across all Phase 2 screens:
```dart
const Color(0xFF121F2F)    // Dark Blue (background)
const Color(0xFF19214F)    // Container background
const Color(0xFFD32F2F)    // Red (primary action)
const Color(0xFFFF2E9E)    // Pink (highlight)
Colors.white              // Text/icons
Colors.white70            // Secondary text
Colors.white60            // Tertiary text
Colors.white30            // Disabled/icon
Colors.white12            // Border/divider
```

---

## Dependencies Added in Phase 2

```yaml
dependencies:
  firebase_messaging: ^14.6.8

# Future dependencies (Tasks 7-9)
# flutter_local_notifications: ^17.0.0
# (geolocator and google_maps_flutter already added in Phase 1)
```

---

## Build Information

### Before Phase 2
- Total lines: ~2,577
- Services: 3 (Location, Firebase, Database)
- Screens: 7 (Auth, Home, Fire, Contacts, Map, Emergency, Intro)
- Models: 2 (User, Location)

### After Phase 2 Task 1-6
- Total lines: 3,428 (+851 lines)
- Services: 4 (Location, Firebase, Database, Notification)
- Screens: 10 (+3: History, Profile, Settings)
- Models: 2 (unchanged)

### Phase 2 Additions Summary
- HistoryScreen: 163 lines
- ProfileScreen: 212 lines
- SettingsScreen: 261 lines
- Utilities/helpers: ~40 lines
- Navigation integration: ~30 lines
- FirebaseService.getSOSAlertsHistory(): ~10 lines

---

## Ready for Phase 2 Advanced Features

**✅ Foundation Complete**
- All core screens implemented
- Navigation architecture in place
- FCM integration ready
- Firestore queries functional

**⏳ Next: Task 7** (Notifications Handler)
- Add flutter_local_notifications
- Display local notifications
- Navigate on notification tap

**⏳ Then: Task 8** (Real-time Location Sync)
- Implement continuous location updates
- Sync to Firestore every 30 seconds
- Battery optimization

**⏳ Finally: Task 9** (Geofencing Alerts)
- Define safe zones
- Detect zone boundary crossing
- Trigger location-based alerts
