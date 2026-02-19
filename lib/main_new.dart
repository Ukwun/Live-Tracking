import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'utils/logger.dart';
import 'utils/dialog_util.dart';
import 'package:url_launcher/url_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    ForegroundNotifications.init();
    Logger.info('✅ Firebase initialized successfully');
  } catch (e) {
    Logger.error('Firebase initialization error', e);
  }

  runApp(const SteveFinder());
}

class SteveFinder extends StatelessWidget {
  const SteveFinder({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Steve Finder - Live Tracking',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color.fromARGB(255, 18, 32, 47),
      ),
      home: const IntroScreen(),
    );
  }
}

//HOME SCREEN
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late GoogleMapController _mapController;
  
  List<TrackedContact> trackedContacts = [
    TrackedContact(
      id: '1',
      name: 'Sarah Johnson',
      phone: '+1 234-567-8900',
      latitude: 40.7128,
      longitude: -74.0060,
      lastUpdate: DateTime.now(),
      status: 'Moving',
      distance: '2.5 km away',
    ),
    TrackedContact(
      id: '2',
      name: 'Mike Anderson',
      phone: '+1 234-567-8901',
      latitude: 40.7580,
      longitude: -73.9855,
      lastUpdate: DateTime.now().subtract(const Duration(minutes: 5)),
      status: 'Stationary',
      distance: '5.2 km away',
    ),
    TrackedContact(
      id: '3',
      name: 'Emma Davis',
      phone: '+1 234-567-8902',
      latitude: 40.6892,
      longitude: -74.0445,
      lastUpdate: DateTime.now().subtract(const Duration(minutes: 12)),
      status: 'Moving',
      distance: '8.1 km away',
    ),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        LocalNotificationHandler().initializeLocalNotifications(context);
      }
      LocationService().startContinuousLocationUpdates();
    });
  }

  @override
  void dispose() {
    LocationService().stopContinuousLocationUpdates();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 18, 32, 47),
        elevation: 0,
        title: const Text(
          'Steve Finder',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
            fontFamily: 'Inter',
          ),
        ),
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SettingsScreen(),
                  ),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white54),
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(8),
                child: const Icon(Icons.settings, color: Colors.white54),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            onMapCreated: (GoogleMapController controller) {
              _mapController = controller;
              _mapController.setMapStyle(jsonEncode([
                {
                  'featureType': 'all',
                  'elementType': 'labels.text.fill',
                  'stylers': [{'color': '#FFFFFF'}]
                },
                {
                  'featureType': 'water',
                  'elementType': 'geometry',
                  'stylers': [{'color': '#1a237e'}]
                },
                {
                  'featureType': 'landscape',
                  'elementType': 'geometry',
                  'stylers': [{'color': '#121212'}]
                },
                {
                  'featureType': 'road',
                  'elementType': 'geometry.fill',
                  'stylers': [{'color': '#2c2c2c'}]
                },
              ]));
            },
            initialCameraPosition: const CameraPosition(
              target: LatLng(40.7128, -74.0060),
              zoom: 13,
            ),
            markers: _buildMapMarkers(),
            zoomControlsEnabled: false,
          ),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: GestureDetector(
                  onTap: () {
                    _showSOSDialog();
                  },
                  child: Container(
                    width: double.infinity,
                    height: 80,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFF2E9E), Color(0xFFD32F2F)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD32F2F).withValues(alpha: 0.4),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        'EMERGENCY SOS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Inter',
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: trackedContacts.length,
                  itemBuilder: (context, index) {
                    final contact = trackedContacts[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: GestureDetector(
                        onTap: () {
                          _showContactDetails(context, contact);
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color.fromARGB(255, 25, 45, 65)
                                    .withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 50,
                                        height: 50,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: LinearGradient(
                                            colors: [
                                              const Color(0xFFFF2E9E)
                                                  .withValues(alpha: 0.7),
                                              const Color(0xFFD32F2F)
                                                  .withValues(alpha: 0.7),
                                            ],
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            contact.name[0],
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 24,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              contact.name,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                fontFamily: 'Inter',
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              contact.phone,
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12,
                                                fontFamily: 'Inter',
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: contact.status == 'Moving'
                                              ? const Color(0xFFD32F2F)
                                                  .withValues(alpha: 0.3)
                                              : const Color(0xFF4CAF50)
                                                  .withValues(alpha: 0.3),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color:
                                                contact.status == 'Moving'
                                                    ? const Color(0xFFD32F2F)
                                                    : const Color(0xFF4CAF50),
                                          ),
                                        ),
                                        child: Text(
                                          contact.status,
                                          style: TextStyle(
                                            color: contact.status == 'Moving'
                                                ? const Color(0xFFFF6B6B)
                                                : const Color(0xFF4CAF50),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.location_on,
                                                color: Color(0xFFFF2E9E),
                                                size: 16,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                contact.distance,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Last update: ${_formatTime(contact.lastUpdate)}',
                                            style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 11,
                                              fontFamily: 'Inter',
                                            ),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          GestureDetector(
                                            onTap: () {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Calling ${contact.name}...',
                                                  ),
                                                ),
                                              );
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF4CAF50)
                                                    .withValues(alpha: 0.2),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: const Icon(
                                                Icons.call,
                                                color: Color(0xFF4CAF50),
                                                size: 18,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          GestureDetector(
                                            onTap: () {
                                              _sendEmergencySMS(contact);
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF2196F3)
                                                    .withValues(alpha: 0.2),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: const Icon(
                                                Icons.sms,
                                                color: Color(0xFF2196F3),
                                                size: 18,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color.fromARGB(255, 25, 45, 65),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                  border:
                      Border(top: BorderSide(color: Colors.white12, width: 1)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavButton(Icons.home, 'Home', true),
                    _buildNavButton(Icons.people, 'Contacts', false),
                    _buildNavButton(Icons.history, 'History', false),
                    _buildNavButton(Icons.person, 'Profile', false),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Set<Marker> _buildMapMarkers() {
    return trackedContacts.map((contact) {
      return Marker(
        markerId: MarkerId(contact.id),
        position: LatLng(contact.latitude, contact.longitude),
        infoWindow: InfoWindow(title: contact.name),
      );
    }).toSet();
  }

  Future<void> _sendEmergencySMS(TrackedContact contact) async {
    try {
      final position = await LocationService().getCurrentLocation();
      final locationMessage = position != null
          ? 'Lat: ${position.latitude.toStringAsFixed(4)}, Lon: ${position.longitude.toStringAsFixed(4)}'
          : 'Location unavailable';

      final message =
          'EMERGENCY: I need help! $locationMessage. This is from Steve Finder app.';

      // Clean phone number - remove all non-digits for SMS
      final phoneNumber = contact.phone.replaceAll(RegExp(r'[^0-9+]'), '');
      
      if (phoneNumber.isEmpty) {
        DialogUtil.showSnackbar(
          context,
          'Invalid phone number for ${contact.name}',
          isError: true,
        );
        return;
      }

      // For Android, use sms: scheme. Limit message length for SMS compatibility
      final smsMessage = message.length > 160 ? message.substring(0, 160) : message;
      
      final smsUri = Uri(
        scheme: 'sms',
        path: phoneNumber,
        queryParameters: {'body': smsMessage},
      );

      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
        if (mounted) {
          DialogUtil.showSnackbar(
            context,
            'SMS app opened - send the message to ${contact.name}',
            isError: false,
          );
        }
      } else {
        // Fallback: try without query parameters
        final simpleSmsUri = Uri(scheme: 'sms', path: phoneNumber);
        if (await canLaunchUrl(simpleSmsUri)) {
          await launchUrl(simpleSmsUri);
          if (mounted) {
            DialogUtil.showSnackbar(
              context,
              'SMS app opened for ${contact.name}',
              isError: false,
            );
          }
        } else {
          throw 'No SMS app found. Please install one.';
        }
      }
    } catch (e) {
      if (mounted) {
        DialogUtil.showSnackbar(
          context,
          'Error: $e',
          isError: true,
        );
      }
    }
  }

  void _showContactDetails(BuildContext context, TrackedContact contact) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color.fromARGB(255, 25, 45, 65),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              contact.name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionButton(Icons.call, 'Call', Colors.green, () {
                  Navigator.pop(context);
                }),
                _buildActionButton(Icons.sms, 'Message', Colors.blue, () {
                  Navigator.pop(context);
                  _sendEmergencySMS(contact);
                }),
                _buildActionButton(Icons.map, 'Map', Colors.red, () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MapScreen(
                        contacts: trackedContacts,
                        selectedContactId: contact.id,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavButton(IconData icon, String label, bool isActive) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          color: isActive ? const Color(0xFFFF2E9E) : Colors.white54,
          size: 24,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: isActive ? const Color(0xFFFF2E9E) : Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  void _showSOSDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color.fromARGB(255, 25, 45, 65),
        title: const Text(
          'Emergency SOS',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Send alert to all contacts?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          GestureDetector(
            onTap: () {
              Navigator.pop(dialogContext);
              DialogUtil.showSnackbar(
                context,
                'Emergency alert sent!',
                isError: false,
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFD32F2F),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Send SOS',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inMinutes < 1) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else {
      return '${diff.inDays}d ago';
    }
  }
}

// ============== MAP SCREEN ==============
class MapScreen extends StatefulWidget {
  final List<TrackedContact> contacts;
  final String? selectedContactId;

  const MapScreen({super.key, required this.contacts, this.selectedContactId});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late GoogleMapController _mapController;
  Set<Marker> _markers = {};
  Position? _currentPosition;

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  Future<void> _initializeMap() async {
    final position = await LocationService().getCurrentLocation();
    if (position != null) {
      setState(() {
        _currentPosition = position;
        _updateMarkers();
      });
    }
  }

  void _updateMarkers() {
    final markers = <Marker>{};

    // Add current user location
    if (_currentPosition != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('current'),
          position: LatLng(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
          ),
          infoWindow: const InfoWindow(title: 'Your Location'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ),
      );
    }

    // Add contact markers
    for (final contact in widget.contacts) {
      markers.add(
        Marker(
          markerId: MarkerId(contact.id),
          position: LatLng(contact.latitude, contact.longitude),
          infoWindow: InfoWindow(title: contact.name),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
      );
    }

    setState(() {
      _markers = markers;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 18, 32, 47),
        elevation: 0,
        title: const Text(
          'Live Map',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white54),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.arrow_back, color: Colors.white54),
          ),
        ),
      ),
      body: _currentPosition != null
          ? GoogleMap(
              initialCameraPosition: CameraPosition(
                target: LatLng(
                  _currentPosition!.latitude,
                  _currentPosition!.longitude,
                ),
                zoom: 14,
              ),
              markers: _markers,
              onMapCreated: (controller) {
                _mapController = controller;
                // Apply dark map theme
                _mapController.setMapStyle(jsonEncode([
                  {
                    'featureType': 'all',
                    'elementType': 'labels.text.fill',
                    'stylers': [{'color': '#FFFFFF'}]
                  },
                  {
                    'featureType': 'water',
                    'elementType': 'geometry',
                    'stylers': [{'color': '#1a237e'}]
                  },
                  {
                    'featureType': 'landscape',
                    'elementType': 'geometry',
                    'stylers': [{'color': '#121212'}]
                  },
                ]));
              },
              zoomControlsEnabled: true,
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
            )
          : const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF2E9E)),
            ),
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }
}

// ============== INTRO SCREENS ==============
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const AuthScreen()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.location_on, size: 80, color: Color(0xFFFF2E9E)),
            const SizedBox(height: 20),
            const Text(
              'Steve Finder',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Color(0xFFFF2E9E),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Real-Time Location Tracking',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPassword = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Steve Finder',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 40),
              TextField(
                controller: _emailController,
                decoration: const InputDecoration(
                  hintText: 'Email',
                  hintStyle: TextStyle(color: Colors.white54),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _passwordController,
                obscureText: !_showPassword,
                decoration: InputDecoration(
                  hintText: 'Password',
                  hintStyle: const TextStyle(color: Colors.white54),
                  border: const OutlineInputBorder(),
                  suffixIcon: GestureDetector(
                    onTap: () {
                      setState(() => _showPassword = !_showPassword);
                    },
                    child: Icon(
                      _showPassword ? Icons.visibility : Icons.visibility_off,
                      color: Colors.white54,
                    ),
                  ),
                ),
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (context) => const HomeScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  backgroundColor: const Color(0xFFFF2E9E),
                ),
                child: const Text(
                  'Login',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}

// ============== SETTINGS SCREEN ==============
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 18, 32, 47),
        title: const Text('Settings', style: TextStyle(color: Colors.white)),
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back, color: Colors.white),
        ),
      ),
      body: Center(
        child: const Text('Settings', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}

// ============== MODELS ==============
class TrackedContact {
  final String id;
  final String name;
  final String phone;
  final double latitude;
  final double longitude;
  final DateTime lastUpdate;
  final String status;
  final String distance;

  TrackedContact({
    required this.id,
    required this.name,
    required this.phone,
    required this.latitude,
    required this.longitude,
    required this.lastUpdate,
    required this.status,
    required this.distance,
  });
}

// ============== SERVICES ==============
class LocationService {
  static final LocationService _instance = LocationService._internal();

  factory LocationService() {
    return _instance;
  }

  LocationService._internal();

  Future<Position?> getCurrentLocation() async {
    try {
      return await Geolocator.getCurrentPosition();
    } catch (e) {
      Logger.error('Error getting location', e);
      return null;
    }
  }

  void startContinuousLocationUpdates() {}
  void stopContinuousLocationUpdates() {}
}

class LocalNotificationHandler {
  static final LocalNotificationHandler _instance =
      LocalNotificationHandler._internal();

  factory LocalNotificationHandler() {
    return _instance;
  }

  LocalNotificationHandler._internal();

  void initializeLocalNotifications(BuildContext context) {}
}

class ForegroundNotifications {
  static void init() {}
}

class FirebaseService {
  Future<void> sendSOSAlert(double lat, double lon) async {}
}
