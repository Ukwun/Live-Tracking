# CODE INTEGRATION EXAMPLES
**How to integrate the production fixes without breaking the app**

---

## 1️⃣ UPDATE main.dart - Add Offline Queue Initialization

**Location**: [lib/main.dart](lib/main.dart)

**BEFORE:**
```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Initialize notifications
  await NotificationService().initializeNotifications();

  runApp(const SteveFinder());
}
```

**AFTER:**
```dart
import 'package:steve_finder/services/offline_sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Initialize offline sync FIRST - before anything else
  // This ensures queued operations are ready even if app crashes
  try {
    await OfflineSyncService().initialize();
    print('✓ Offline sync initialized');
  } catch (e) {
    print('⚠️ Warning: Offline sync failed to initialize: $e');
    // App continues even if offline sync fails
  }

  // Initialize notifications
  await NotificationService().initializeNotifications();

  runApp(const SteveFinder());
}
```

---

## 2️⃣ UPDATE Location Tracking - Add Offline Queue

**Location**: Wherever you call `updateUserLocation()` (likely in a location service)

**BEFORE:**
```dart
// In location_service.dart or when tracking location:
await DatabaseService().updateUserLocation(latitude, longitude);
```

**AFTER:**
```dart
import 'package:steve_finder/services/offline_sync_service.dart';
import 'package:steve_finder/services/optimized_database_service.dart';

Future<void> updateUserLocationSafely(
  String userId,
  double latitude,
  double longitude,
  double accuracy,
) async {
  try {
    // Try online first
    await OptimizedDatabaseService().updateUserLocation(
      latitude,
      longitude,
    );
    print('✓ Location updated online');
  } catch (e) {
    print('⚠️ Network error, queueing for later: $e');
    
    // Queue for later if network fails
    try {
      await OfflineSyncService().queueLocationUpdate(
        userId: userId,
        latitude: latitude,
        longitude: longitude,
        accuracy: accuracy,
      );
      print('✓ Location queued for offline sync');
    } catch (queueError) {
      print('❌ Failed to queue location: $queueError');
      // Still let location continue - at least we tried
    }
  }
}
```

---

## 3️⃣ UPDATE Home Screen - Use Listener Lifecycle Management

**Location**: [lib/screens/payment_screen.dart](lib/screens/payment_screen.dart) or main screen with listeners

**BEFORE:**
```dart
class HomeScreen extends StatefulWidget {
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late DatabaseService _dbService;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: _dbService.getEmergencyContacts(),
      builder: (context, snapshot) {
        // Your UI
      },
    );
  }

  @override
  void dispose() {
    // ❌ NO CLEANUP - listeners keep running!
    super.dispose();
  }
}
```

**AFTER:**
```dart
import 'package:steve_finder/services/optimized_database_service.dart';

class HomeScreen extends StatefulWidget {
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late OptimizedDatabaseService _dbService;

  @override
  void initState() {
    super.initState();
    _dbService = OptimizedDatabaseService();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Emergency contacts (auto limited to 100)
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _dbService.getEmergencyContacts(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              
              final contacts = snapshot.data!.docs;
              return ListView.builder(
                itemCount: contacts.length,
                itemBuilder: (context, index) {
                  // Your contact UI
                },
              );
            },
          ),
        ),
        
        // SOS alerts history (auto limited to 50)
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _dbService.getSOSAlertsHistory(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              
              final alerts = snapshot.data!.docs;
              return ListView.builder(
                itemCount: alerts.length,
                itemBuilder: (context, index) {
                  // Your alert UI
                },
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    // ✅ CLEANUP - Stop all listeners when screen closes
    print('Disposing HomeScreen - cleaning up listeners');
    _dbService.cancelAllListeners();
    super.dispose();
  }
}
```

---

## 4️⃣ UPDATE SOS Alert - Add Offline Queue

**Location**: Wherever you handle SOS button press

**BEFORE:**
```dart
// In your SOS handler
Future<void> sendSOSAlert() async {
  final position = await Geolocator.getCurrentPosition();
  
  await DatabaseService().sendSOSAlert(
    position.latitude,
    position.longitude,
  );
  
  // Show success message
}
```

**AFTER:**
```dart
import 'package:steve_finder/services/offline_sync_service.dart';
import 'package:steve_finder/services/auth_service.dart';

Future<void> sendSOSAlertSafely() async {
  try {
    final position = await Geolocator.getCurrentPosition();
    final userId = AuthService().getCurrentUserId();
    
    if (userId == null) {
      showError('User not authenticated');
      return;
    }

    try {
      // Try to send online first
      await DatabaseService().sendSOSAlert(
        position.latitude,
        position.longitude,
      );
      print('✓ SOS sent to emergency contacts');
      showSuccess('Emergency alert sent!');
    } catch (e) {
      print('⚠️ Online SOS failed, queuing offline: $e');
      
      // Queue for later if network fails
      await OfflineSyncService().queueSOSAlert(
        userId: userId,
        latitude: position.latitude,
        longitude: position.longitude,
      );
      
      print('✓ SOS queued - will send when network returns');
      showSuccess('Emergency queued. Will send when network available.');
    }
  } catch (e) {
    print('❌ SOS error: $e');
    showError('Failed to send emergency alert');
  }
}

void showSuccess(String message) {
  // Show toast/snackbar
  debugPrint('✓ $message');
}

void showError(String message) {
  // Show error dialog
  debugPrint('❌ $message');
}
```

---

## 5️⃣ OPTIONAL: Monitor Pending Offline Operations

Add this to your debug/admin screen to see what's queued:

```dart
import 'package:steve_finder/services/offline_sync_service.dart';

class AdminDebugScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final offlineService = OfflineSyncService();
    
    return Scaffold(
      appBar: AppBar(title: const Text('Debug - Offline Queue')),
      body: ListView(
        children: [
          ListTile(
            title: const Text('Pending Operations'),
            subtitle: Text(
              '${offlineService.getPendingOperationsCount()} queued',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          ...offlineService.getPendingOperations().map((op) => ListTile(
            title: Text('${op.operationType} (${op.id})'),
            subtitle: Text('Created: ${op.createdAt}, Retries: ${op.retryCount}'),
            trailing: const Icon(Icons.pending),
          )),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              onPressed: () async {
                await offlineService.clearQueue();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Queue cleared')),
                );
              },
              child: const Text('Clear Queue'),
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## 6️⃣ OPTIONAL: Add Rate Limiting UI

Show users how many SOS calls they have left:

```dart
import 'package:cloud_functions/cloud_functions.dart';

class SOSLimitsWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: FirebaseFunctions.instance.httpsCallable('getSOSMetrics').call(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox.shrink();
        }
        
        final data = snapshot.data?.data as Map?;
        if (data == null) return const SizedBox.shrink();
        
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Emergency Calls Remaining',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SizedBox(height: 8),
                Text(
                  '${data['callsRemaining']} of ${data['maxCallsPerHour']} per hour',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 4),
                Text(
                  'Active calls: ${data['activeCalls']} (max ${data['maxConcurrentCalls']})',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
```

---

## 7️⃣ DEPLOYMENT VERIFICATION

After deploying, verify everything works:

```bash
# 1. Check Firestore indexes deployed
firebase firestore:indexes --cli-version

# 2. Check Cloud Functions deployed
firebase deploy --only functions --dry-run

# 3. Verify offline queue working locally (debug build)
flutter run --debug

# 4. Monitor in real-time
firebase functions:log --follow

# 5. Check Firestore cost
# https://console.firebase.google.com/u/0/project/steve-finder/billing/usage
```

---

## 🎯 INTEGRATION PRIORITY

**Critical (Deploy First):**
1. Firestore indexes
2. Offline sync initialization in main.dart
3. Enhanced Cloud Functions

**Important (Deploy Next):**
4. Update listeners with lifecycle management
5. Add offline queue to location updates
6. Add offline queue to SOS alerts

**Nice to Have (Deploy Later):**
7. Admin debug screen for pending operations
8. Rate limiting UI
9. Monitoring dashboard

---

## ✅ TESTING AFTER INTEGRATION

```bash
# Before deploying to client:

# 1. Clean build
flutter clean
flutter pub get

# 2. Check for errors
flutter analyze

# 3. Test offline flow
- Enable WiFi
- Trigger SOS call ✓
- Disable WiFi
- App should queue it
- Enable WiFi
- Check Firestore - call should sync ✓

# 4. Test listener cleanup
- Open HomeScreen
- Watch Firestore in Console - see active listeners ✓
- Navigate away
- Watch listeners disconnect ✓

# 5. Build release APK
flutter build apk --release
```

---

**Everything is ready. You can now send to client with confidence! 🚀**

