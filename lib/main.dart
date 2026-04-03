// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as Math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart' as url_launcher;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'constants/app_constants.dart';
import 'utils/validators.dart';
import 'utils/logger.dart';
import 'utils/error_handler.dart';
import 'utils/dialog_util.dart';
import 'screens/chat_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Initialize Firebase with timeout (max 10 seconds)
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyA1cZ0MhR8EpScwiGb6mmSxbkGbNIM4nyA",
        projectId: "steve-finder",
        storageBucket: "steve-finder.firebasestorage.app",
        messagingSenderId: "208356247367",
        appId: "1:208356247367:web:YOUR_WEB_APP_ID",
      ),
    ).timeout(const Duration(seconds: 10));

    debugPrint('✅ Firebase initialized');
  } catch (e) {
    debugPrint('⚠️  Firebase initialization failed: $e');
    debugPrint('App will attempt to continue without Firebase');
  }

  try {
    // Initialize notifications in background
    NotificationService().initializeNotifications().ignore();
  } catch (e) {
    debugPrint('⚠️  Notification init error: $e');
  }

  runApp(const SteveFinder());
}

// ============== SAFE ZONE MODEL ==============
class SafeZone {
  final String id;
  final String name;
  final String type; // 'home', 'work', 'custom'
  final double latitude;
  final double longitude;
  final double radiusMeters; // Zone radius in meters
  final DateTime createdAt;
  final bool isActive;

  SafeZone({
    required this.id,
    required this.name,
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.createdAt,
    this.isActive = true,
  });

  // Convert to Firestore document
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'latitude': latitude,
      'longitude': longitude,
      'radiusMeters': radiusMeters,
      'createdAt': createdAt,
      'isActive': isActive,
    };
  }

  // Create SafeZone from Firestore document
  factory SafeZone.fromMap(Map<String, dynamic> map) {
    return SafeZone(
      id: map['id'] ?? '',
      name: map['name'] ?? 'Unknown',
      type: map['type'] ?? 'custom',
      latitude: map['latitude'] ?? 0.0,
      longitude: map['longitude'] ?? 0.0,
      radiusMeters: map['radiusMeters'] ?? 100.0,
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      isActive: map['isActive'] ?? true,
    );
  }

  // Check if a position is within this zone
  Future<bool> isPositionInZone(Position position) async {
    final distance = kIsWeb
        ? await _calculateDistanceWeb(
            latitude,
            longitude,
            position.latitude,
            position.longitude,
          )
        : Geolocator.distanceBetween(
            latitude,
            longitude,
            position.latitude,
            position.longitude,
          );
    return distance <= radiusMeters;
  }

  // Haversine distance calculation for web
  Future<double> _calculateDistanceWeb(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) async {
    const double earthRadiusKm = 6371;
    final dLat = _toRad(lat2 - lat1);
    final dLon = _toRad(lon2 - lon1);
    final a =
        Math.sin(dLat / 2) * Math.sin(dLat / 2) +
        Math.cos(_toRad(lat1)) *
            Math.cos(_toRad(lat2)) *
            Math.sin(dLon / 2) *
            Math.sin(dLon / 2);
    final c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return earthRadiusKm * c * 1000; // Return in meters
  }

  double _toRad(double degree) {
    return degree * Math.pi / 180;
  }

  @override
  String toString() =>
      'SafeZone(name: $name, type: $type, radius: $radiusMeters m)';
}

// ============== GEOFENCE EVENT MODEL ==============
class GeofenceEvent {
  final String id;
  final String zoneId;
  final String zoneName;
  final String eventType; // 'entry' or 'exit'
  final DateTime timestamp;
  final double latitude;
  final double longitude;

  GeofenceEvent({
    required this.id,
    required this.zoneId,
    required this.zoneName,
    required this.eventType,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'zoneId': zoneId,
      'zoneName': zoneName,
      'eventType': eventType,
      'timestamp': timestamp,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  factory GeofenceEvent.fromMap(Map<String, dynamic> map) {
    return GeofenceEvent(
      id: map['id'] ?? '',
      zoneId: map['zoneId'] ?? '',
      zoneName: map['zoneName'] ?? 'Unknown',
      eventType: map['eventType'] ?? 'entry',
      timestamp: map['timestamp']?.toDate() ?? DateTime.now(),
      latitude: map['latitude'] ?? 0.0,
      longitude: map['longitude'] ?? 0.0,
    );
  }
}

// ============== LOCATION SERVICE ==============
class LocationService {
  static final LocationService _instance = LocationService._internal();

  factory LocationService() {
    return _instance;
  }

  LocationService._internal();

  Stream<Position>? _positionStream;
  Timer? _locationSyncTimer;
  Position? _lastKnownPosition;
  final FirebaseService _firebaseService = FirebaseService();

  Future<bool> requestLocationPermission() async {
    if (kIsWeb) {
      Logger.info('Location permissions not available on web');
      return false;
    }
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        final result = await Geolocator.requestPermission();
        return result == LocationPermission.always ||
            result == LocationPermission.whileInUse;
      } else if (permission == LocationPermission.deniedForever) {
        await Geolocator.openLocationSettings();
        return false;
      }
      return true;
    } catch (e) {
      Logger.error('Error requesting location permission', e);
      return false;
    }
  }

  Future<Position?> getCurrentLocation() async {
    if (kIsWeb) {
      Logger.info('Location not available on web');
      return null;
    }
    try {
      final hasPermission = await requestLocationPermission();
      if (!hasPermission) return null;

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _lastKnownPosition = position;
      return position;
    } catch (e) {
      Logger.error('Error getting current location', e);
      return null;
    }
  }

  Stream<Position> getLocationStream() {
    if (kIsWeb) {
      Logger.info('Location stream not available on web');
      return const Stream.empty();
    }
    _positionStream ??= Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    );
    return _positionStream!;
  }

  Future<double> calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) async {
    if (kIsWeb) {
      // Simple distance calculation for web
      const double earthRadiusKm = 6371;
      final dLat = _toRad(lat2 - lat1);
      final dLon = _toRad(lon2 - lon1);
      final a =
          Math.sin(dLat / 2) * Math.sin(dLat / 2) +
          Math.cos(_toRad(lat1)) *
              Math.cos(_toRad(lat2)) *
              Math.sin(dLon / 2) *
              Math.sin(dLon / 2);
      final c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
      return earthRadiusKm * c * 1000; // Return in meters
    }
    try {
      return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
    } catch (e) {
      Logger.error('Error calculating distance', e);
      return 0;
    }
  }

  double _toRad(double degree) {
    return degree * Math.pi / 180;
  }

  // Real-time location sync - updates Firestore every 30 seconds
  Future<void> startContinuousLocationUpdates() async {
    Logger.info('Starting continuous location updates');

    // Stop any existing timer
    _locationSyncTimer?.cancel();

    // Get initial location
    final initialLocation = await getCurrentLocation();
    if (initialLocation != null) {
      await _firebaseService.updateUserLocation(
        initialLocation.latitude,
        initialLocation.longitude,
      );
      _lastKnownPosition = initialLocation;
    }

    // Listen to location stream and update with timer
    getLocationStream().listen(
      (Position position) {
        _lastKnownPosition = position;
        Logger.debug(
          'Location updated locally: ${position.latitude}, ${position.longitude}',
        );
      },
      onError: (error) {
        Logger.error('Location stream error', error);
      },
    );

    // Sync to Firestore every 30 seconds
    _locationSyncTimer = Timer.periodic(const Duration(seconds: 30), (
      timer,
    ) async {
      final position = _lastKnownPosition;
      if (position != null) {
        try {
          await _firebaseService.updateUserLocation(
            position.latitude,
            position.longitude,
          );
          Logger.debug(
            'Location synced to Firestore: ${position.latitude}, ${position.longitude}',
          );

          // Check geofences every sync
          await checkGeofences();
        } catch (e) {
          final appError = ErrorHandler.categorizeError(
            e,
            context: 'location_sync',
          );
          Logger.error('Error syncing location: ${appError.userMessage}', e);
          // Don't re-throw here as location sync is background - just log it
        }
      }
    });
  }

  // Stop continuous location updates
  void stopContinuousLocationUpdates() {
    Logger.info('Stopping continuous location updates');
    _locationSyncTimer?.cancel();
    _locationSyncTimer = null;
    _lastKnownPosition = null;
  }

  // Get last known position
  Position? getLastKnownPosition() {
    return _lastKnownPosition;
  }

  // Check geofence boundaries and trigger alerts
  Future<void> checkGeofences() async {
    final position = _lastKnownPosition;
    if (position == null) return;

    try {
      final safeZones = await _firebaseService.getUserSafeZones();

      for (final zone in safeZones) {
        final isInZone = await zone.isPositionInZone(position);
        final wasInZone = await _firebaseService.wasUserInZone(zone.id);

        // Zone entry detected
        if (isInZone && !wasInZone) {
          await _handleZoneEntry(zone, position);
        }
        // Zone exit detected
        else if (!isInZone && wasInZone) {
          await _handleZoneExit(zone, position);
        }
      }
    } catch (e) {
      Logger.error('Error checking geofences', e);
    }
  }

  // Handle zone entry
  Future<void> _handleZoneEntry(SafeZone zone, Position position) async {
    Logger.info('ZONE ENTRY: Entered ${zone.name} (${zone.type})');

    // Update zone entry status
    await _firebaseService.updateZoneEntryStatus(zone.id, true);

    // Record geofence event
    final event = GeofenceEvent(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      zoneId: zone.id,
      zoneName: zone.name,
      eventType: 'entry',
      timestamp: DateTime.now(),
      latitude: position.latitude,
      longitude: position.longitude,
    );
    await _firebaseService.recordGeofenceEvent(event);

    // Trigger notification
    await LocalNotificationHandler().showNotification(
      'Entered ${zone.name}',
      'You entered ${zone.type} zone',
      id: zone.id.hashCode,
    );
  }

  // Handle zone exit
  Future<void> _handleZoneExit(SafeZone zone, Position position) async {
    Logger.info('ZONE EXIT: Exited ${zone.name} (${zone.type})');

    // Update zone exit status
    await _firebaseService.updateZoneEntryStatus(zone.id, false);

    // Record geofence event
    final event = GeofenceEvent(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      zoneId: zone.id,
      zoneName: zone.name,
      eventType: 'exit',
      timestamp: DateTime.now(),
      latitude: position.latitude,
      longitude: position.longitude,
    );
    await _firebaseService.recordGeofenceEvent(event);

    // Trigger notification
    await LocalNotificationHandler().showNotification(
      'Exited ${zone.name}',
      'You left ${zone.type} zone',
      id: zone.id.hashCode,
    );
  }
}

// ============== FIREBASE SERVICE ==============
class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();

  factory FirebaseService() {
    return _instance;
  }

  FirebaseService._internal();

  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  // Auth methods
  Future<UserCredential?> signUpWithEmail(
    String email,
    String password,
    String fullName,
  ) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Store user data in Firestore
      final user = userCredential.user;
      if (user != null) {
        await _firestore.collection('users').doc(user.uid).set({
          'email': email,
          'fullName': fullName,
          'createdAt': FieldValue.serverTimestamp(),
          'latitude': 0.0,
          'longitude': 0.0,
        });
        Logger.info('User registered: ${user.uid}');
      }

      return userCredential;
    } catch (e) {
      final appError = ErrorHandler.categorizeError(e, context: 'signup');
      Logger.error('Sign up error: ${appError.userMessage}', e);
      rethrow; // Re-throw so UI layer can display the user-friendly message
    }
  }

  Future<UserCredential?> loginWithEmail(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      final appError = ErrorHandler.categorizeError(e, context: 'login');
      Logger.error('Login error: ${appError.userMessage}', e);
      rethrow;
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
  }

  User? getCurrentUser() {
    return _auth.currentUser;
  }

  // Location tracking
  Future<void> updateUserLocation(double latitude, double longitude) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        // Use set with merge to create document if it doesn't exist
        await _firestore.collection('users').doc(user.uid).set({
          'latitude': latitude,
          'longitude': longitude,
          'lastLocationUpdate': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      Logger.error('Error updating location', e);
    }
  }

  // Emergency contacts
  Future<void> addEmergencyContact(
    String contactName,
    String phoneNumber,
  ) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('emergencyContacts')
            .add({
              'name': contactName,
              'phone': phoneNumber,
              'addedAt': FieldValue.serverTimestamp(),
            });
      }
    } catch (e) {
      Logger.error('Error adding emergency contact', e);
    }
  }

  Future<void> removeEmergencyContact(String contactId) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('emergencyContacts')
            .doc(contactId)
            .delete();
      }
    } catch (e) {
      Logger.error('Error removing emergency contact', e);
    }
  }

  Stream<QuerySnapshot> getEmergencyContacts() {
    final user = _auth.currentUser;
    if (user != null) {
      return _firestore
          .collection('users')
          .doc(user.uid)
          .collection('emergencyContacts')
          .snapshots();
    }
    return const Stream.empty();
  }

  // SOS Alert - Basic (stores alert without calls)
  Future<void> sendSOSAlert(double latitude, double longitude) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        // Get emergency contacts
        final contacts = await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('emergencyContacts')
            .get();

        // Create SOS record
        await _firestore.collection('sosAlerts').add({
          'userId': user.uid,
          'latitude': latitude,
          'longitude': longitude,
          'timestamp': FieldValue.serverTimestamp(),
          'contactsNotified': contacts.docs.length,
          'type': 'alert',
        });
        Logger.info('SOS alert sent to ${contacts.docs.length} contacts');
      }
    } catch (e) {
      final appError = ErrorHandler.categorizeError(e, context: 'sos_alert');
      Logger.error('Error sending SOS alert: ${appError.userMessage}', e);
      // For SOS, we should rethrow so the UI can handle it
      rethrow;
    }
  }

  // SOS Calling - Initiates actual phone calls via Twilio Cloud Function
  Future<Map<String, dynamic>> sendSOSCallsToAllContacts(
    double latitude,
    double longitude,
    List<TrackedContact>? contacts,
  ) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // First, try to fetch emergency contacts from Firestore if none provided
      List<Map<String, dynamic>> emergencyContactsList = [];

      if (contacts == null || contacts.isEmpty) {
        try {
          final snapshot = await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('emergencyContacts')
              .get();

          emergencyContactsList = snapshot.docs
              .map(
                (doc) => {
                  'name': doc['name'] ?? 'Unknown',
                  'phone': doc['phone'] ?? '',
                  'id': doc.id,
                },
              )
              .toList();
        } catch (e) {
          Logger.warning(
            'Could not fetch emergency contacts from Firestore: $e',
          );
          emergencyContactsList = [];
        }
      } else {
        emergencyContactsList = contacts
            .map(
              (contact) => {
                'name': contact.name,
                'phone': contact.phone,
                'id': contact.id,
              },
            )
            .toList();
      }

      // Store SOS alert in Firestore regardless of contacts
      try {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('sosAlerts')
            .add({
              'timestamp': FieldValue.serverTimestamp(),
              'latitude': latitude,
              'longitude': longitude,
              'contactsNotified': emergencyContactsList.length,
              'status': 'active',
            });
      } catch (e) {
        Logger.error('Could not store SOS alert', e);
      }

      // If no contacts, still return success since SOS alert was stored
      if (emergencyContactsList.isEmpty) {
        Logger.warning('No emergency contacts available for SOS calls');
        return {
          'success': true,
          'message': 'SOS alert activated and location shared',
          'callsMade': 0,
          'successCount': 0,
          'totalContacts': 0,
        };
      }

      // Get ID token for authentication
      final idToken = await user.getIdToken();

      // Try to call Cloud Function via HTTP
      final cloudFunctionUrl = Uri.parse(
        'https://us-central1-steve-finder.cloudfunctions.net/initiateSOSCallToAll',
      );

      try {
        final response = await http
            .post(
              cloudFunctionUrl,
              headers: {
                'Authorization': 'Bearer $idToken',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'data': {
                  'userId': user.uid,
                  'latitude': latitude,
                  'longitude': longitude,
                  'emergencyContacts': emergencyContactsList,
                },
              }),
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode == 200 || response.statusCode == 201) {
          final responseData =
              jsonDecode(response.body) as Map<String, dynamic>;
          final resultData =
              responseData['result'] as Map<String, dynamic>? ?? responseData;

          final successCount = resultData['successCount'] ?? 0;
          Logger.info('SOS calls initiated: $successCount contacts');

          return {
            'success': true,
            'message': 'Emergency SOS activated',
            'successCount': successCount,
            'totalContacts': emergencyContactsList.length,
          };
        } else {
          Logger.warning(
            'Cloud Function error: ${response.statusCode} - ${response.body}',
          );
          // Even if Cloud Function fails, SOS alert is stored
          return {
            'success': true,
            'message': 'SOS saved locally (Cloud Function unavailable)',
            'successCount': 0,
            'totalContacts': emergencyContactsList.length,
          };
        }
      } catch (e) {
        Logger.error('Error calling Cloud Function: $e', e);
        // SOS alert is already stored in Firestore
        return {
          'success': true,
          'message': 'SOS alert activated locally',
          'successCount': 0,
          'totalContacts': emergencyContactsList.length,
        };
      }
    } catch (e) {
      final appError = ErrorHandler.categorizeError(e, context: 'sos_calling');
      Logger.error('Error initiating SOS calls: ${appError.userMessage}', e);
      rethrow;
    }
  }

  // SOS Calling - Single contact
  Future<Map<String, dynamic>> sendSOSCallToContact(
    String contactId,
    String contactPhone,
    String contactName,
    double latitude,
    double longitude,
  ) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get ID token for authentication
      final idToken = await user.getIdToken();

      // Call Cloud Function via HTTP
      final cloudFunctionUrl = Uri.parse(
        'https://us-central1-steve-finder.cloudfunctions.net/initiateSOSCall',
      );

      final response = await http
          .post(
            cloudFunctionUrl,
            headers: {
              'Authorization': 'Bearer $idToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'data': {
                'userId': user.uid,
                'contactPhoneNumber': contactPhone,
                'contactName': contactName,
                'latitude': latitude,
                'longitude': longitude,
              },
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        final resultData =
            responseData['result'] as Map<String, dynamic>? ?? responseData;

        Logger.info('SOS call initiated to $contactName ($contactPhone)');
        return resultData;
      } else {
        throw Exception(
          'Cloud Function error: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      final appError = ErrorHandler.categorizeError(e, context: 'sos_call');
      Logger.error('Error initiating SOS call: ${appError.userMessage}', e);
      rethrow;
    }
  }

  // Get SOS alerts history
  Stream<QuerySnapshot> getSOSAlertsHistory() {
    final user = _auth.currentUser;
    if (user != null) {
      return _firestore
          .collection('sosAlerts')
          .where('userId', isEqualTo: user.uid)
          .orderBy('timestamp', descending: true)
          .limit(50)
          .snapshots();
    }
    return const Stream.empty();
  }

  // ============== GEOFENCING METHODS ==============

  // Add a safe zone
  Future<void> addSafeZone(SafeZone zone) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('safeZones')
            .doc(zone.id)
            .set(zone.toMap());
        Logger.info('Safe zone added: ${zone.name}');
      }
    } catch (e) {
      Logger.error('Error adding safe zone', e);
    }
  }

  // Remove a safe zone
  Future<void> removeSafeZone(String zoneId) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('safeZones')
            .doc(zoneId)
            .delete();
        Logger.info('Safe zone removed: $zoneId');
      }
    } catch (e) {
      Logger.error('Error removing safe zone', e);
    }
  }

  // Get all safe zones for user
  Future<List<SafeZone>> getUserSafeZones() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        final snapshot = await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('safeZones')
            .where('isActive', isEqualTo: true)
            .get();

        return snapshot.docs
            .map((doc) => SafeZone.fromMap(doc.data()))
            .toList();
      }
      return [];
    } catch (e) {
      Logger.error('Error getting safe zones', e);
      return [];
    }
  }

  // Stream safe zones for real-time updates
  Stream<QuerySnapshot> getSafeZonesStream() {
    final user = _auth.currentUser;
    if (user != null) {
      return _firestore
          .collection('users')
          .doc(user.uid)
          .collection('safeZones')
          .where('isActive', isEqualTo: true)
          .snapshots();
    }
    return const Stream.empty();
  }

  // Update zone entry status (track if user is in zone)
  Future<void> updateZoneEntryStatus(String zoneId, bool isInZone) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('safeZones')
            .doc(zoneId)
            .update({
              'userInZone': isInZone,
              'lastStatusUpdate': FieldValue.serverTimestamp(),
            });
      }
    } catch (e) {
      Logger.error('Error updating zone entry status', e);
    }
  }

  // Check if user was previously in zone
  Future<bool> wasUserInZone(String zoneId) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        final doc = await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('safeZones')
            .doc(zoneId)
            .get();

        return doc.data()?['userInZone'] ?? false;
      }
      return false;
    } catch (e) {
      Logger.error('Error checking zone status', e);
      return false;
    }
  }

  // Record geofence event
  Future<void> recordGeofenceEvent(GeofenceEvent event) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('geofenceEvents')
            .doc(event.id)
            .set(event.toMap());
        Logger.debug(
          'Geofence event recorded: ${event.eventType} ${event.zoneName}',
        );
      }
    } catch (e) {
      Logger.error('Error recording geofence event', e);
    }
  }

  // Get geofence events history
  Stream<QuerySnapshot> getGeofenceEventsStream() {
    final user = _auth.currentUser;
    if (user != null) {
      return _firestore
          .collection('users')
          .doc(user.uid)
          .collection('geofenceEvents')
          .orderBy('timestamp', descending: true)
          .limit(100)
          .snapshots();
    }
    return const Stream.empty();
  }
}

// ============== NOTIFICATION SERVICE ==============
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() {
    return _instance;
  }

  NotificationService._internal();

  final _messaging = FirebaseMessaging.instance;

  // Initialize notifications
  Future<void> initializeNotifications() async {
    try {
      // Skip Firebase Messaging on web - it's not supported
      if (kIsWeb) {
        Logger.info('Skipping Firebase Messaging on web platform');
        return;
      }

      // Request permission
      final settings = await _messaging.requestPermission(
        alert: true,
        announcement: true,
        badge: true,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        Logger.info('User granted notification permission');

        // Handle foreground messages
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          Logger.debug('Got a message whilst in the foreground!');
          Logger.debug('Message data: ${message.data}');

          if (message.notification != null) {
            Logger.debug(
              'Message also contained a notification: ${message.notification}',
            );
            _showNotificationUI(message);
          }
        });

        // Handle background messages
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          Logger.debug('Message clicked!');
          _handleMessageClick(message);
        });

        // Get FCM token for this device
        final token = await _messaging.getToken();
        Logger.info('FCM Token: $token');
      }
    } catch (e) {
      Logger.error('Error initializing notifications', e);
    }
  }

  // Get FCM token
  Future<String?> getFCMToken() async {
    try {
      return await _messaging.getToken();
    } catch (e) {
      Logger.error('Error getting FCM token', e);
      return null;
    }
  }

  // Send notification to specific device
  Future<void> sendNotificationToDevice(
    String deviceToken,
    String title,
    String body,
    Map<String, String> data,
  ) async {
    try {
      // This would be done from your backend/cloud function
      // For now, we'll log it
      Logger.debug('Sending notification to device: $deviceToken');
      Logger.debug('Title: $title, Body: $body');
    } catch (e) {
      Logger.error('Error sending notification', e);
    }
  }

  // Show notification UI when app is in foreground
  void _showNotificationUI(RemoteMessage message) {
    Logger.debug('Showing notification UI');
    // This will be implemented in the main app
  }

  // Handle notification click
  void _handleMessageClick(RemoteMessage message) {
    Logger.debug('Handling message click: ${message.messageId}');
    // Navigate to relevant screen based on message data
  }

  // Subscribe to topic
  Future<void> subscribeToTopic(String topic) async {
    try {
      await _messaging.subscribeToTopic(topic);
      Logger.info('Subscribed to topic: $topic');
    } catch (e) {
      Logger.error('Error subscribing to topic', e);
    }
  }

  // Unsubscribe from topic
  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _messaging.unsubscribeFromTopic(topic);
      Logger.info('Unsubscribed from topic: $topic');
    } catch (e) {
      Logger.error('Error unsubscribing from topic', e);
    }
  }
}

// ============== LOCAL NOTIFICATION HANDLER ==============
class LocalNotificationHandler {
  static final LocalNotificationHandler _instance =
      LocalNotificationHandler._internal();

  factory LocalNotificationHandler() {
    return _instance;
  }

  LocalNotificationHandler._internal();

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static const int _sosAlertNotificationId = 1;
  static const String _sosAlertChannelId = 'sos_alerts';
  static const String _sosAlertChannelName = 'SOS Alerts';

  // Initialize local notifications
  Future<void> initializeLocalNotifications(BuildContext? context) async {
    try {
      // Android initialization settings
      const AndroidInitializationSettings androidInitializationSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // iOS initialization settings
      const DarwinInitializationSettings iosInitializationSettings =
          DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          );

      // Initialize with both platforms
      final InitializationSettings initializationSettings =
          InitializationSettings(
            android: androidInitializationSettings,
            iOS: iosInitializationSettings,
          );

      await _flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          _handleNotificationResponse(response, context);
        },
      );

      // Create notification channel for Android
      await _createNotificationChannel();

      Logger.info('Local notifications initialized');
    } catch (e) {
      Logger.error('Error initializing local notifications', e);
    }
  }

  // Create notification channel for Android
  Future<void> _createNotificationChannel() async {
    try {
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        _sosAlertChannelId,
        _sosAlertChannelName,
        description: 'Notifications for SOS alerts',
        importance: Importance.max,
        enableLights: true,
        enableVibration: true,
        playSound: true,
      );

      await _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);
    } catch (e) {
      Logger.error('Error creating notification channel', e);
    }
  }

  // Show SOS alert notification
  Future<void> showSOSAlertNotification(
    String contactName,
    int contactsNotified, {
    String? title,
    String? body,
  }) async {
    try {
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            _sosAlertChannelId,
            _sosAlertChannelName,
            channelDescription: 'Notifications for SOS alerts',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableLights: true,
            enableVibration: true,
            color: Color(0xFFD32F2F),
          );

      final DarwinNotificationDetails iosPlatformChannelSpecifics =
          DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            sound: 'default',
          );

      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iosPlatformChannelSpecifics,
      );

      final String notificationTitle = title ?? 'SOS Alert Sent';
      final String notificationBody =
          body ??
          'Contact added: $contactName ($contactsNotified total notified)';

      await _flutterLocalNotificationsPlugin.show(
        _sosAlertNotificationId,
        notificationTitle,
        notificationBody,
        platformChannelSpecifics,
        payload: 'sos_alert',
      );

      Logger.info('SOS alert notification shown');
    } catch (e) {
      Logger.error('Error showing SOS alert notification', e);
    }
  }

  // Show generic notification
  Future<void> showNotification(
    String title,
    String body, {
    String? payload,
    int? id,
  }) async {
    try {
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            'general_notifications',
            'General Notifications',
            channelDescription: 'General app notifications',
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

      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iosPlatformChannelSpecifics,
      );

      await _flutterLocalNotificationsPlugin.show(
        id ?? DateTime.now().millisecond,
        title,
        body,
        platformChannelSpecifics,
        payload: payload,
      );

      Logger.info('Notification shown: $title');
    } catch (e) {
      Logger.error('Error showing notification', e);
    }
  }

  // Show geofence event notification
  Future<void> showGeofenceNotification(
    String zoneName,
    String eventType, // 'entry' or 'exit'
  ) async {
    try {
      final String title = eventType == 'entry'
          ? '📍 Entered Zone'
          : '📍 Left Zone';
      final String body = eventType == 'entry'
          ? 'You entered $zoneName'
          : 'You left $zoneName';

      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            'geofence_alerts',
            'Geofence Alerts',
            channelDescription: 'Notifications for geofence entry/exit',
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            enableLights: true,
            enableVibration: true,
            color: Color(0xFF4CAF50),
          );

      final DarwinNotificationDetails iosPlatformChannelSpecifics =
          DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            sound: 'default',
          );

      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iosPlatformChannelSpecifics,
      );

      await _flutterLocalNotificationsPlugin.show(
        DateTime.now().millisecond,
        title,
        body,
        platformChannelSpecifics,
        payload: 'geofence_${eventType}_$zoneName',
      );

      Logger.info('Geofence notification shown: $zoneName - $eventType');
    } catch (e) {
      Logger.error('Error showing geofence notification', e);
    }
  }

  // Handle notification response (when user taps notification)
  void _handleNotificationResponse(
    NotificationResponse response,
    BuildContext? context,
  ) {
    Logger.debug('Notification tapped: ${response.payload}');

    if (response.payload == 'sos_alert' && context != null && context.mounted) {
      // Navigate to history screen
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (context) => const HistoryScreen()));
    }
  }

  // Cancel all notifications
  Future<void> cancelAllNotifications() async {
    try {
      await _flutterLocalNotificationsPlugin.cancelAll();
      Logger.debug('All notifications cancelled');
    } catch (e) {
      Logger.error('Error cancelling notifications', e);
    }
  }

  // Cancel specific notification
  Future<void> cancelNotification(int id) async {
    try {
      await _flutterLocalNotificationsPlugin.cancel(id);
      Logger.debug('Notification $id cancelled');
    } catch (e) {
      Logger.error('Error cancelling notification', e);
    }
  }
}

// ============== ERROR INITIALIZATION APP ==============
// Displays if there's a fatal error during app initialization
class ErrorInitializationApp extends StatelessWidget {
  final Object error;

  const ErrorInitializationApp({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFD32F2F), Color(0xFF430A0A)],
            ),
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: Colors.white,
                    size: 80,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Initialization Error',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error: ${error.toString()}',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () {
                      // Try to restart the app
                      exit(0);
                    },
                    child: const Text('Restart App'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
      home: const AppInitializationScreen(),
    );
  }
}

// ============== APP INITIALIZATION SCREEN ==============
// Checks if user has seen intro and if they're already logged in
class AppInitializationScreen extends StatefulWidget {
  const AppInitializationScreen({super.key});

  @override
  State<AppInitializationScreen> createState() =>
      _AppInitializationScreenState();
}

class _AppInitializationScreenState extends State<AppInitializationScreen>
    with WidgetsBindingObserver {
  late Future<Widget> _nextScreen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nextScreen = _determineNextScreen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<Widget> _determineNextScreen() async {
    try {
      // Give Firebase extra time to initialize after app startup
      debugPrint('⏳ Waiting for Firebase to initialize...');
      await Future.delayed(const Duration(seconds: 2));

      debugPrint('📱 Determining next screen...');

      // Try to access Firebase - it might not be initialized yet
      User? currentUser;
      try {
        currentUser = FirebaseAuth.instance.currentUser;
        debugPrint('🔐 Firebase Auth available, checking user...');

        // Debug: Print auth state
        if (currentUser != null) {
          debugPrint('✅ Firebase session active for: ${currentUser.email}');
        } else {
          debugPrint('📖 No active Firebase session');
        }
      } catch (firebaseError) {
        debugPrint('⚠️  Firebase Auth not available yet: $firebaseError');
        debugPrint('📖 Checking SharedPreferences for intro state...');
      }

      if (currentUser != null) {
        debugPrint('✅ User already logged in: ${currentUser.email}');
        return const HomeScreen();
      }

      // Check if user has already seen the intro
      debugPrint('📖 Checking if user has seen intro...');
      final prefs = await SharedPreferences.getInstance();
      final hasSeenIntro = prefs.getBool('hasSeenIntro') ?? false;

      if (hasSeenIntro) {
        debugPrint('✅ User has seen intro, showing auth screen');
        return const AuthScreen();
      } else {
        debugPrint('✅ First time user, showing intro screen');
        return const IntroScreen();
      }
    } catch (e, st) {
      debugPrint('❌ Error determining next screen: $e');
      debugPrint('Stack: $st');
      // Return error screen with details
      return _buildErrorScreenWidget(
        'Initialization error: $e\n\nTry restarting the app.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _nextScreen,
      builder: (context, snapshot) {
        debugPrint('📊 FutureBuilder State: ${snapshot.connectionState}');

        if (snapshot.hasError) {
          debugPrint('⚠️  FutureBuilder Error: ${snapshot.error}');
          return _buildErrorScreen(snapshot.error.toString());
        }

        if (snapshot.connectionState == ConnectionState.done) {
          if (snapshot.hasData) {
            debugPrint('✅ FutureBuilder Done - showing next screen');
            return snapshot.data!;
          } else {
            debugPrint('⚠️  FutureBuilder has no data');
            return _buildErrorScreen('No screen data available');
          }
        } else {
          debugPrint('⏳ FutureBuilder Loading - showing splash screen');
          return _buildSplashScreen();
        }
      },
    );
  }

  Widget _buildErrorScreen(String error) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFD32F2F), Color(0xFF430A0A)],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 64),
              const SizedBox(height: 20),
              const Text(
                'Initialization Error',
                style: TextStyle(color: Colors.white, fontSize: 20),
              ),
              const SizedBox(height: 10),
              Text(
                'Please restart the app',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorScreenWidget(String error) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFD32F2F), Color(0xFF430A0A)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 64),
                const SizedBox(height: 20),
                const Text(
                  'Error',
                  style: TextStyle(color: Colors.white, fontSize: 20),
                ),
                const SizedBox(height: 10),
                Text(
                  error,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    // Restart the app
                    exit(0);
                  },
                  child: const Text('Restart'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSplashScreen() {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFD32F2F), Color(0xFF430A0A)],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: Tween<double>(begin: 0.5, end: 1.0).animate(
                  CurvedAnimation(
                    parent: AlwaysStoppedAnimation(0.8),
                    curve: Curves.elasticOut,
                  ),
                ),
                child: const Icon(
                  Icons.location_on,
                  size: 80,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              FadeTransition(
                opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                  CurvedAnimation(
                    parent: AlwaysStoppedAnimation(0.5),
                    curve: Curves.easeIn,
                  ),
                ),
                child: const Text(
                  'Steve Finder',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Jolly Lodger',
                  ),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: 50,
                height: 50,
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Colors.white.withOpacity(0.7),
                  ),
                  strokeWidth: 3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeController.forward();

    // Navigate to Intro2Screen after 9 seconds
    Future.delayed(Duration(seconds: AppConstants.introScreenDuration), () {
      if (mounted) {
        _navigateWithAnimation(const Intro2Screen());
      }
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _navigateWithAnimation(Widget screen) async {
    await _fadeController.reverse();
    if (mounted) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => screen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(_fadeController),
      child: Scaffold(body: ListView(children: const [Intro()])),
    );
  }
}

class Intro extends StatefulWidget {
  const Intro({super.key});

  @override
  State<Intro> createState() => _IntroState();
}

class _IntroState extends State<Intro> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 402,
          height: 874,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(color: Colors.white),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: Container(
                  width: 402,
                  height: 874,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment(0.50, -0.00),
                      end: Alignment(0.50, 1.00),
                      colors: [Color(0xFFD32F2F), Color(0xFF430A0A)],
                    ),
                  ),
                  child: Stack(
                    children: [
                      ScaleTransition(
                        scale: Tween<double>(begin: 0.8, end: 1.0).animate(
                          CurvedAnimation(
                            parent: _animationController,
                            curve: Curves.easeOut,
                          ),
                        ),
                        child: Positioned(
                          left: -1,
                          top: 161,
                          child: Container(
                            width: 404,
                            height: 404,
                            decoration: const BoxDecoration(
                              image: DecorationImage(
                                image: AssetImage('assets/images/sf6_1.png'),
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SlideTransition(
                position: _slideAnimation,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Positioned(
                    left: 0,
                    right: 0,
                    bottom: 100,
                    child: Center(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: 'Know where they are. \nGet help',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontFamily: 'Jolly Lodger',
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const TextSpan(
                              text: ' instantly',
                              style: TextStyle(
                                color: Color(0xFFFF2E9E),
                                fontSize: 32,
                                fontFamily: 'Jolly Lodger',
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const TextSpan(
                              text: '.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontFamily: 'Jolly Lodger',
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class Intro2Screen extends StatefulWidget {
  const Intro2Screen({super.key});

  @override
  State<Intro2Screen> createState() => _Intro2ScreenState();
}

class _Intro2ScreenState extends State<Intro2Screen> {
  late PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    // Auto-advance to next intro screen every 9 seconds
    _startAutoScroll();
  }

  void _startAutoScroll() {
    Future.delayed(Duration(seconds: AppConstants.introAutoScrollDuration), () {
      if (mounted && _pageController.hasClients) {
        _currentPage = (_currentPage + 1) % 3; // Loop through 3 screens
        _pageController.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
        _startAutoScroll(); // Schedule next auto-scroll
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _navigateToAuth() async {
    // Mark intro as seen before navigating
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenIntro', true);

    if (mounted) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const AuthScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(1, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeInOut),
                  ),
              child: FadeTransition(opacity: animation, child: child),
            );
          },
          transitionDuration: const Duration(milliseconds: 600),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (page) {
          setState(() {
            _currentPage = page;
          });
        },
        children: [
          Intro2(onPressed: _navigateToAuth),
          Intro3(onPressed: _navigateToAuth),
          Intro4(onPressed: _navigateToAuth),
        ],
      ),
    );
  }
}

class Intro2 extends StatefulWidget {
  final VoidCallback? onPressed;
  const Intro2({super.key, this.onPressed});

  @override
  State<Intro2> createState() => _Intro2State();
}

class _Intro2State extends State<Intro2> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background image with fade-in
          Positioned(
            left: -68,
            top: 0,
            child: FadeTransition(
              opacity: Tween<double>(begin: 0.3, end: 1.0).animate(
                CurvedAnimation(
                  parent: _animationController,
                  curve: Curves.easeIn,
                ),
              ),
              child: Container(
                width: 634,
                height: 634,
                decoration: const BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assets/images/intro2_loved_one.jpg'),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
          // Dark gradient overlay at bottom
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 300,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(0.50, -0.00),
                  end: Alignment(0.50, 1.00),
                  colors: [
                    Color(0xB24B4C3E),
                    Color(0xFF32332A),
                    Color(0xFF1B1B19),
                    Colors.black,
                  ],
                ),
              ),
            ),
          ),
          // Content with slide and fade animation
          Positioned.fill(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(flex: 2, child: Container()),
                Expanded(
                  flex: 3,
                  child: SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 0.3),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: _animationController,
                            curve: Curves.easeOut,
                          ),
                        ),
                    child: FadeTransition(
                      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                        CurvedAnimation(
                          parent: _animationController,
                          curve: Curves.easeIn,
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 30),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(
                                      text: 'Someone you love is\non the ',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 32,
                                        fontFamily: 'Jolly Lodger',
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: 'road',
                                      style: TextStyle(
                                        color: Color(0xFFD32F2F),
                                        fontSize: 32,
                                        fontFamily: 'Jolly Lodger',
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: ' right now.',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 32,
                                        fontFamily: 'Jolly Lodger',
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 50),
                              // Animated indicator dots
                              ScaleTransition(
                                scale: Tween<double>(begin: 0.5, end: 1.0)
                                    .animate(
                                      CurvedAnimation(
                                        parent: _animationController,
                                        curve: const Interval(
                                          0.3,
                                          1.0,
                                          curve: Curves.elasticOut,
                                        ),
                                      ),
                                    ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 31,
                                      height: 8,
                                      decoration: ShapeDecoration(
                                        color: const Color(0xFFD32F2F),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: ShapeDecoration(
                                        color: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: ShapeDecoration(
                                        color: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 40),
                              // Animated Get Started button
                              ScaleTransition(
                                scale: Tween<double>(begin: 0.8, end: 1.0)
                                    .animate(
                                      CurvedAnimation(
                                        parent: _animationController,
                                        curve: const Interval(
                                          0.5,
                                          1.0,
                                          curve: Curves.elasticOut,
                                        ),
                                      ),
                                    ),
                                child: _AnimatedButton(
                                  onPressed: widget.onPressed,
                                  label: 'Get Started',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============== ANIMATED BUTTON WIDGET ==============
class _AnimatedButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final String label;

  const _AnimatedButton({required this.onPressed, required this.label});

  @override
  State<_AnimatedButton> createState() => _AnimatedButtonState();
}

class _AnimatedButtonState extends State<_AnimatedButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        _controller.forward();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) {
        _controller.reverse();
        setState(() => _isPressed = false);
        Future.delayed(const Duration(milliseconds: 100), () {
          widget.onPressed?.call();
        });
      },
      onTapCancel: () {
        _controller.reverse();
        setState(() => _isPressed = false);
      },
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          width: double.infinity,
          height: 60,
          decoration: ShapeDecoration(
            color: _isPressed
                ? const Color(0xFF535050)
                : const Color(0xFF434040),
            shape: RoundedRectangleBorder(
              side: BorderSide(
                width: 1,
                color: Colors.white.withOpacity(_isPressed ? 0.8 : 1.0),
              ),
              borderRadius: BorderRadius.circular(35),
            ),
            shadows: [
              if (_isPressed)
                BoxShadow(
                  color: const Color(0xFFD32F2F).withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 15),
              SlideTransition(
                position:
                    Tween<Offset>(
                      begin: Offset.zero,
                      end: const Offset(0.1, 0),
                    ).animate(
                      CurvedAnimation(
                        parent: _controller,
                        curve: Curves.easeInOut,
                      ),
                    ),
                child: const Icon(
                  Icons.arrow_forward,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.arrow_forward, color: Colors.white, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class Intro3 extends StatefulWidget {
  final VoidCallback? onPressed;
  const Intro3({super.key, this.onPressed});

  @override
  State<Intro3> createState() => _Intro3State();
}

class _Intro3State extends State<Intro3> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background image with fade-in
          Positioned(
            left: 0,
            top: 0,
            child: FadeTransition(
              opacity: Tween<double>(begin: 0.4, end: 1.0).animate(
                CurvedAnimation(
                  parent: _animationController,
                  curve: Curves.easeIn,
                ),
              ),
              child: Container(
                width: 402,
                height: 634,
                decoration: const BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assets/images/intro3_tracking.jpg'),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 579,
            child: Container(
              width: 402,
              height: 295,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(0.50, -0.00),
                  end: Alignment(0.50, 1.00),
                  colors: [
                    Color(0x660E0E13),
                    Color(0xFF0B0A0F),
                    Color(0xFF1B1B19),
                    Colors.black,
                  ],
                ),
              ),
            ),
          ),
          SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0, 0.4),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: _animationController,
                    curve: Curves.easeOut,
                  ),
                ),
            child: Positioned(
              left: 33,
              top: 0,
              child: SizedBox(
                width: 336,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 333),
                    FadeTransition(
                      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                        CurvedAnimation(
                          parent: _animationController,
                          curve: Curves.easeIn,
                        ),
                      ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.only(top: 0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 336,
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(
                                      text: 'Seconds matter. \n',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 32,
                                        fontFamily: 'Jolly Lodger',
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: 'Location',
                                      style: TextStyle(
                                        color: Color(0xFFD32F2F),
                                        fontSize: 32,
                                        fontFamily: 'Jolly Lodger',
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: ' saves',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 32,
                                        fontFamily: 'Jolly Lodger',
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(height: 41),
                            SizedBox(
                              width: double.infinity,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.start,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // Animated dots
                                  ScaleTransition(
                                    scale: Tween<double>(begin: 0.5, end: 1.0)
                                        .animate(
                                          CurvedAnimation(
                                            parent: _animationController,
                                            curve: const Interval(
                                              0.2,
                                              1.0,
                                              curve: Curves.elasticOut,
                                            ),
                                          ),
                                        ),
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 31,
                                          height: 8,
                                          decoration: ShapeDecoration(
                                            color: const Color(0xFFD32F2F),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 30),
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: ShapeDecoration(
                                            color: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 30),
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: ShapeDecoration(
                                            color: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 30),
                                  // Animated button
                                  ScaleTransition(
                                    scale: Tween<double>(begin: 0.8, end: 1.0)
                                        .animate(
                                          CurvedAnimation(
                                            parent: _animationController,
                                            curve: const Interval(
                                              0.5,
                                              1.0,
                                              curve: Curves.elasticOut,
                                            ),
                                          ),
                                        ),
                                    child: _AnimatedButton(
                                      onPressed: widget.onPressed,
                                      label: 'Get Started',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Intro4 extends StatefulWidget {
  final VoidCallback? onPressed;
  const Intro4({super.key, this.onPressed});

  @override
  State<Intro4> createState() => _Intro4State();
}

class _Intro4State extends State<Intro4> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 402,
          height: 874,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(color: Colors.white),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: Container(
                  width: 402,
                  height: 874,
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(),
                ),
              ),
              // Background image with fade
              Positioned(
                left: 0,
                top: 0,
                child: FadeTransition(
                  opacity: Tween<double>(begin: 0.4, end: 1.0).animate(
                    CurvedAnimation(
                      parent: _animationController,
                      curve: Curves.easeIn,
                    ),
                  ),
                  child: Container(
                    width: 634,
                    height: 634,
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage('assets/images/intro4_safety.jpg'),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 579,
                child: Container(
                  width: 402,
                  height: 295,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(0.50, -0.00),
                      end: Alignment(0.50, 1.00),
                      colors: [
                        Color(0x660E0E13),
                        Color(0xFF0B0A0F),
                        Color(0xFF1B1B19),
                        Colors.black,
                      ],
                    ),
                  ),
                ),
              ),
              SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(0, 0.4),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: _animationController,
                        curve: Curves.easeOut,
                      ),
                    ),
                child: Positioned(
                  left: 33,
                  top: 0,
                  child: SizedBox(
                    width: 336,
                    child: FadeTransition(
                      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                        CurvedAnimation(
                          parent: _animationController,
                          curve: Curves.easeIn,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(height: 536),
                          SizedBox(
                            width: double.infinity,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 336,
                                  child: Text.rich(
                                    TextSpan(
                                      children: [
                                        const TextSpan(
                                          text: 'You don\'t have to \nface ',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 32,
                                            fontFamily: 'Jolly Lodger',
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                        const TextSpan(
                                          text: 'fear',
                                          style: TextStyle(
                                            color: Color(0xFFD32F2F),
                                            fontSize: 32,
                                            fontFamily: 'Jolly Lodger',
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                        const TextSpan(
                                          text: ' alone.',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 32,
                                            fontFamily: 'Jolly Lodger',
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                const SizedBox(height: 54),
                                ScaleTransition(
                                  scale: Tween<double>(begin: 0.5, end: 1.0)
                                      .animate(
                                        CurvedAnimation(
                                          parent: _animationController,
                                          curve: const Interval(
                                            0.2,
                                            1.0,
                                            curve: Curves.elasticOut,
                                          ),
                                        ),
                                      ),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.start,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Container(
                                          width: 31,
                                          height: 8,
                                          decoration: ShapeDecoration(
                                            color: const Color(0xFFD32F2F),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 31),
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: ShapeDecoration(
                                            color: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 31),
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: ShapeDecoration(
                                            color: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 31),
                                        ScaleTransition(
                                          scale:
                                              Tween<double>(
                                                begin: 0.8,
                                                end: 1.0,
                                              ).animate(
                                                CurvedAnimation(
                                                  parent: _animationController,
                                                  curve: const Interval(
                                                    0.5,
                                                    1.0,
                                                    curve: Curves.elasticOut,
                                                  ),
                                                ),
                                              ),
                                          child: _AnimatedButton(
                                            onPressed: widget.onPressed,
                                            label: 'Get Started',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============== AUTH SCREEN ==============
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _firebaseService = FirebaseService();
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;
  String? _fullNameError;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _fullNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: true,
        child: Column(
          children: [
            // Back button
            Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.arrow_back, size: 20),
                  ),
                ),
              ),
            ),
            // Tab bar for Login/Signup
            TabBar(
              controller: _tabController,
              labelColor: Colors.black,
              unselectedLabelColor: Colors.grey,
              indicatorColor: const Color(0xFFD32F2F),
              indicatorWeight: 3,
              tabs: const [
                Tab(text: 'Login'),
                Tab(text: 'Sign Up'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Login Tab
                  _buildLoginTab(),
                  // Signup Tab
                  _buildSignupTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginTab() {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextField(
            controller: _emailController,
            style: const TextStyle(color: Colors.black),
            decoration: InputDecoration(
              hintText: 'Email Address',
              hintStyle: TextStyle(color: Colors.grey[600]),
              filled: true,
              fillColor: Colors.grey[200],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
              errorText: _emailError,
            ),
          ),
          if (_emailError != null) ...[
            const SizedBox(height: 8),
            Text(
              _emailError!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          TextField(
            controller: _passwordController,
            obscureText: true,
            style: const TextStyle(color: Colors.black),
            decoration: InputDecoration(
              hintText: 'Password',
              hintStyle: TextStyle(color: Colors.grey[600]),
              filled: true,
              fillColor: Colors.grey[200],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
              errorText: _passwordError,
            ),
          ),
          if (_passwordError != null) ...[
            const SizedBox(height: 8),
            Text(
              _passwordError!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ],
          const SizedBox(height: 30),
          GestureDetector(
            onTap: _isLoading
                ? null
                : () async {
                    // Validate fields
                    setState(() {
                      _emailError = Validators.validateEmail(
                        _emailController.text,
                      );
                      _passwordError = Validators.validatePassword(
                        _passwordController.text,
                      );
                    });

                    if (_emailError == null && _passwordError == null) {
                      setState(() => _isLoading = true);

                      try {
                        // Attempt Firebase login
                        await _firebaseService.loginWithEmail(
                          _emailController.text.trim(),
                          _passwordController.text,
                        );

                        // Success - navigate to home after checking mounted
                        if (!mounted) return;
                        Logger.info('Login successful');
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (context) => const OnboardingScreen(),
                          ),
                        );
                      } catch (e) {
                        // Handle error with user-friendly message
                        if (mounted) {
                          final appError = ErrorHandler.categorizeError(
                            e,
                            context: 'login',
                          );
                          setState(() => _passwordError = appError.userMessage);
                          Logger.error(
                            'Login failed: ${appError.userMessage}',
                            e,
                          );
                        }
                      } finally {
                        if (mounted) {
                          setState(() => _isLoading = false);
                        }
                      }
                    } else {
                      Logger.warning('Login validation failed');
                    }
                  },
            child: Container(
              width: double.infinity,
              height: 60,
              decoration: BoxDecoration(
                color: _isLoading ? Colors.grey : const Color(0xFFD32F2F),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Center(
                child: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Text(
                        'Login',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignupTab() {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: SingleChildScrollView(
        child: Column(
          children: [
            TextField(
              controller: _fullNameController,
              style: const TextStyle(color: Colors.black),
              decoration: InputDecoration(
                hintText: 'Full Name',
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: Colors.grey[200],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                errorText: _fullNameError,
              ),
            ),
            if (_fullNameError != null) ...[
              const SizedBox(height: 8),
              Text(
                _fullNameError!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 20),
            TextField(
              controller: _emailController,
              style: const TextStyle(color: Colors.black),
              decoration: InputDecoration(
                hintText: 'Email Address',
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: Colors.grey[200],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                errorText: _emailError,
              ),
            ),
            if (_emailError != null) ...[
              const SizedBox(height: 8),
              Text(
                _emailError!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 20),
            TextField(
              controller: _passwordController,
              obscureText: true,
              style: const TextStyle(color: Colors.black),
              decoration: InputDecoration(
                hintText: 'Password',
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: Colors.grey[200],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                errorText: _passwordError,
              ),
            ),
            if (_passwordError != null) ...[
              const SizedBox(height: 8),
              Text(
                _passwordError!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 20),
            TextField(
              controller: _confirmPasswordController,
              obscureText: true,
              style: const TextStyle(color: Colors.black),
              decoration: InputDecoration(
                hintText: 'Confirm Password',
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: Colors.grey[200],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                errorText: _confirmPasswordError,
              ),
            ),
            if (_confirmPasswordError != null) ...[
              const SizedBox(height: 8),
              Text(
                _confirmPasswordError!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 30),
            GestureDetector(
              onTap: _isLoading
                  ? null
                  : () async {
                      // Validate all fields
                      setState(() {
                        _fullNameError = Validators.validateFullName(
                          _fullNameController.text,
                        );
                        _emailError = Validators.validateEmail(
                          _emailController.text,
                        );
                        _passwordError = Validators.validatePassword(
                          _passwordController.text,
                        );
                        _confirmPasswordError =
                            Validators.validatePasswordMatch(
                              _passwordController.text,
                              _confirmPasswordController.text,
                            );
                      });

                      // If all validations pass, proceed
                      if (_fullNameError == null &&
                          _emailError == null &&
                          _passwordError == null &&
                          _confirmPasswordError == null) {
                        setState(() => _isLoading = true);

                        try {
                          // Attempt Firebase signup
                          await _firebaseService.signUpWithEmail(
                            _emailController.text.trim(),
                            _passwordController.text,
                            _fullNameController.text.trim(),
                          );

                          // Success - navigate to home after checking mounted
                          if (!mounted) return;
                          Logger.info('Signup successful');
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (context) => const OnboardingScreen(),
                            ),
                          );
                        } catch (e) {
                          // Handle error with user-friendly message
                          if (mounted) {
                            final appError = ErrorHandler.categorizeError(
                              e,
                              context: 'signup',
                            );
                            // Show error in email field for consistency
                            setState(() => _emailError = appError.userMessage);
                            Logger.error(
                              'Signup failed: ${appError.userMessage}',
                              e,
                            );
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _isLoading = false);
                          }
                        }
                      } else {
                        Logger.warning('Signup validation failed');
                      }
                    },
              child: Container(
                width: double.infinity,
                height: 60,
                decoration: BoxDecoration(
                  color: _isLoading ? Colors.grey : const Color(0xFFD32F2F),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Center(
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Text(
                          'Sign Up',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============== ONBOARDING SCREEN ==============
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _emailController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBFB),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Back button
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.arrow_back, size: 20),
                  ),
                ),
                const SizedBox(height: 20),
                // Progress bar
                Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 3,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD32F2F),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                // Title
                const Text(
                  'Name And Identity',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Inter',
                  ),
                ),
                const Text(
                  'What should we call you?',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 40),
                // Email input
                _buildTextField('Email Address', _emailController),
                const SizedBox(height: 20),
                // Full name input
                _buildTextField('Full Name', _fullNameController),
                const SizedBox(height: 20),
                // Phone input
                _buildTextField('Phone Number', _phoneController),
                const SizedBox(height: 50),
                GestureDetector(
                  onTap: () {
                    if (_emailController.text.isNotEmpty &&
                        _fullNameController.text.isNotEmpty &&
                        _phoneController.text.isNotEmpty) {
                      // Navigate to home screen
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (context) => const HomeScreen(),
                        ),
                      );
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    height: 75,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD32F2F),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Center(
                      child: Text(
                        'Continue',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(String placeholder, TextEditingController controller) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.black),
      decoration: InputDecoration(
        hintText: placeholder,
        hintStyle: const TextStyle(
          color: Colors.black54,
          fontSize: 10,
          fontStyle: FontStyle.italic,
        ),
        filled: true,
        fillColor: const Color(0xFFD9D9D9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 15,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
}

// ============== HOME/DASHBOARD SCREEN ==============
class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  final _firebaseService = FirebaseService();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 18, 32, 47),
        elevation: 0,
        title: const Text(
          'Emergency Contacts',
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
      body: Column(
        children: [
          // Add contact form
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  controller: _nameController,
                  style: const TextStyle(color: Colors.black, fontSize: 16),
                  decoration: InputDecoration(
                    hintText: 'Contact Name',
                    hintStyle: TextStyle(color: Colors.grey[600]),
                    filled: true,
                    fillColor: Colors.grey[200],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneController,
                  style: const TextStyle(color: Colors.black, fontSize: 16),
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: 'Phone Number',
                    hintStyle: TextStyle(color: Colors.grey[600]),
                    filled: true,
                    fillColor: Colors.grey[200],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () async {
                    if (_nameController.text.isNotEmpty &&
                        _phoneController.text.isNotEmpty) {
                      await _firebaseService.addEmergencyContact(
                        _nameController.text,
                        _phoneController.text,
                      );
                      _nameController.clear();
                      _phoneController.clear();
                      if (!mounted) return;
                      DialogUtil.showSnackbar(
                        context,
                        'Emergency contact added!',
                        isError: false,
                      );
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD32F2F),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(
                      child: Text(
                        'Add Contact',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12),
          // Contacts list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firebaseService.getEmergencyContacts(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFFFF2E9E)),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 64,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Error loading contacts: ${snapshot.error}',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 14,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.person_add, color: Colors.white30, size: 64),
                        const SizedBox(height: 16),
                        const Text(
                          'No emergency contacts added',
                          style: TextStyle(color: Colors.white60, fontSize: 16),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final contact = snapshot.data!.docs[index];
                    final contactName = contact['name'];
                    final contactPhone = contact['phone'];
                    final contactId = contact.id;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color.fromARGB(255, 25, 45, 65),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF2E9E), Color(0xFFD32F2F)],
                              ),
                            ),
                            child: Center(
                              child: Text(
                                contactName[0].toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  contactName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  contactPhone,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () async {
                              await _firebaseService.removeEmergencyContact(
                                contactId,
                              );
                              if (!mounted) return;
                              DialogUtil.showSnackbar(
                                context,
                                'Emergency contact removed!',
                                isError: false,
                              );
                              setState(() {});
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFFD32F2F,
                                ).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.delete,
                                color: Color(0xFFD32F2F),
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
}

// ============== HISTORY SCREEN ==============
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _firebaseService = FirebaseService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 18, 32, 47),
        elevation: 0,
        title: const Text(
          'History',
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
      body: StreamBuilder<QuerySnapshot>(
        stream: _firebaseService.getSOSAlertsHistory(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF2E9E)),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading history: ${snapshot.error}',
                    style: const TextStyle(color: Colors.white60, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, color: Colors.white30, size: 64),
                  const SizedBox(height: 16),
                  const Text(
                    'No SOS history yet',
                    style: TextStyle(color: Colors.white60, fontSize: 16),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final alert = snapshot.data!.docs[index];
              final timestamp = alert['timestamp'] != null
                  ? DateTime.parse(alert['timestamp'])
                  : DateTime.now();

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color.fromARGB(255, 25, 45, 65),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFD32F2F,
                            ).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.emergency,
                            color: Color(0xFFD32F2F),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'SOS Alert Sent',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDateTime(timestamp),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Contacts Notified',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${alert['contactsNotified']} contacts',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Location',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${alert['latitude'].toStringAsFixed(2)}, ${alert['longitude'].toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h ago';
    } else {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute}';
    }
  }
}

// ============== PROFILE SCREEN ==============
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _firebaseService = FirebaseService();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final user = _firebaseService.getCurrentUser();
      if (user != null) {
        _fullNameController.text = user.displayName ?? '';
      }
    } catch (e) {
      Logger.error('Error loading user data', e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _firebaseService.getCurrentUser();

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 18, 32, 47),
        elevation: 0,
        title: const Text(
          'Profile',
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
        actions: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: GestureDetector(
              onTap: () {
                setState(() => _isEditing = !_isEditing);
              },
              child: Icon(
                _isEditing ? Icons.done : Icons.edit,
                color: const Color(0xFFFF2E9E),
              ),
            ),
          ),
        ],
      ),
      body: user != null
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile Avatar
                  Center(
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF2E9E), Color(0xFFD32F2F)],
                        ),
                      ),
                      child: Center(
                        child: Text(
                          (user.displayName?.isNotEmpty ?? false)
                              ? user.displayName![0].toUpperCase()
                              : (user.email?.isNotEmpty ?? false)
                              ? user.email![0].toUpperCase()
                              : 'U',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  // Email (read-only)
                  _buildProfileField(
                    'Email',
                    user.email ?? 'No email set',
                    readOnly: true,
                  ),
                  const SizedBox(height: 20),
                  // Full Name (editable)
                  _buildProfileField(
                    'Full Name',
                    user.displayName ?? 'Not set',
                    readOnly: !_isEditing,
                    controller: _fullNameController,
                  ),
                  const SizedBox(height: 20),
                  // Phone (editable)
                  _buildProfileField(
                    'Phone Number',
                    'Not set',
                    readOnly: !_isEditing,
                    controller: _phoneController,
                  ),
                  const SizedBox(height: 30),
                  if (_isEditing) ...[
                    GestureDetector(
                      onTap: () {
                        // Save changes
                        setState(() => _isEditing = false);
                        DialogUtil.showSnackbar(
                          context,
                          'Profile updated successfully!',
                          isError: false,
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD32F2F),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Center(
                          child: Text(
                            'Save Changes',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Logout button
                  GestureDetector(
                    onTap: () async {
                      await _firebaseService.logout();
                      if (!mounted) {
                        return;
                      }
                      Navigator.of(context).pushReplacementNamed('/');
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.2),
                        border: Border.all(color: Colors.red),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Text(
                          'Logout',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.person_outline,
                      color: Colors.white54,
                      size: 64,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Profile Not Available',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Please log in again to view your profile',
                      style: TextStyle(color: Colors.white54, fontSize: 14),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).pushReplacementNamed('/');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 30,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD32F2F),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Go to Login',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildProfileField(
    String label,
    String initialValue, {
    bool readOnly = false,
    TextEditingController? controller,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          readOnly: readOnly,
          decoration: InputDecoration(
            hintText: initialValue.isNotEmpty ? initialValue : 'Not set',
            hintStyle: TextStyle(
              color: readOnly ? Colors.white60 : Colors.grey[600],
            ),
            filled: true,
            fillColor: readOnly ? Colors.white10 : Colors.grey[200],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: readOnly
                  ? BorderSide.none
                  : const BorderSide(color: Color(0xFFD32F2F)),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
          ),
          style: TextStyle(color: readOnly ? Colors.white70 : Colors.black),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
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
  bool _notificationsEnabled = true;
  bool _locationSharingEnabled = true;
  bool _darkModeEnabled = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 18, 32, 47),
        elevation: 0,
        title: const Text(
          'Settings',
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
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Notifications Section
          _buildSettingSection('Notifications'),
          _buildToggleSetting(
            'Push Notifications',
            'Receive emergency alerts',
            _notificationsEnabled,
            (value) {
              setState(() => _notificationsEnabled = value);
            },
          ),
          _buildToggleSetting(
            'Sound Alerts',
            'Play sound on alerts',
            _notificationsEnabled,
            (value) {
              setState(() => _notificationsEnabled = value);
            },
          ),
          const SizedBox(height: 20),
          // Privacy Section
          _buildSettingSection('Privacy'),
          _buildToggleSetting(
            'Location Sharing',
            'Allow contacts to see your location',
            _locationSharingEnabled,
            (value) {
              setState(() => _locationSharingEnabled = value);
            },
          ),
          _buildToggleSetting(
            'Background Location',
            'Share location while app is closed',
            _locationSharingEnabled,
            (value) {
              setState(() => _locationSharingEnabled = value);
            },
          ),
          _buildSimpleSetting(
            'Safe Zones',
            'Manage home, work & custom zones',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const GeofencingScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          // Display Section
          _buildSettingSection('Display'),
          _buildToggleSetting('Dark Mode', 'Use dark theme', _darkModeEnabled, (
            value,
          ) {
            setState(() => _darkModeEnabled = value);
          }),
          const SizedBox(height: 20),
          // About Section
          _buildSettingSection('About'),
          _buildSimpleSetting('Version', '1.0.0'),
          _buildSimpleSetting(
            'Privacy Policy',
            null,
            onTap: () {
              DialogUtil.showSnackbar(
                context,
                'Opening privacy policy...',
                isError: false,
              );
            },
          ),
          _buildSimpleSetting(
            'Terms of Service',
            null,
            onTap: () {
              DialogUtil.showSnackbar(
                context,
                'Opening terms of service...',
                isError: false,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSettingSection(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: Color(0xFFFF2E9E),
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildToggleSetting(
    String title,
    String subtitle,
    bool value,
    Function(bool) onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 25, 45, 65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: const Color(0xFFFF2E9E),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleSetting(
    String title,
    String? subtitle, {
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color.fromARGB(255, 25, 45, 65),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.arrow_forward, color: Colors.white54, size: 20),
          ],
        ),
      ),
    );
  }
}

// ============== GEOFENCING SCREEN ==============
class GeofencingScreen extends StatefulWidget {
  const GeofencingScreen({super.key});

  @override
  State<GeofencingScreen> createState() => _GeofencingScreenState();
}

class _GeofencingScreenState extends State<GeofencingScreen> {
  final _firebaseService = FirebaseService();
  final _zoneNameController = TextEditingController();
  final _zoneTypeController = TextEditingController();
  final _radiusController = TextEditingController();
  String _selectedType = 'custom';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 18, 32, 47),
        elevation: 0,
        title: const Text(
          'Safe Zones',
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
      body: Column(
        children: [
          // Add zone form
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  controller: _zoneNameController,
                  decoration: InputDecoration(
                    hintText: 'Zone Name',
                    hintStyle: const TextStyle(color: Colors.white54),
                    filled: true,
                    fillColor: Colors.white12,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 12),
                DropdownButton<String>(
                  value: _selectedType,
                  dropdownColor: const Color.fromARGB(255, 30, 45, 60),
                  items: ['home', 'work', 'custom'].map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(
                        value.toUpperCase(),
                        style: const TextStyle(color: Colors.white),
                      ),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    setState(() {
                      _selectedType = newValue ?? 'custom';
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _radiusController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: 'Radius (meters)',
                    hintStyle: const TextStyle(color: Colors.white54),
                    filled: true,
                    fillColor: Colors.white12,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: _createZone,
                  child: Container(
                    width: double.infinity,
                    height: 50,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD32F2F),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(
                      child: Text(
                        'Add Safe Zone',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12),
          // Safe zones list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firebaseService.getSafeZonesStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 64,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Error loading zones: ${snapshot.error}',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 14,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'No safe zones yet',
                      style: TextStyle(color: Colors.white54),
                    ),
                  );
                }

                final zones = snapshot.data!.docs
                    .map(
                      (doc) =>
                          SafeZone.fromMap(doc.data() as Map<String, dynamic>),
                    )
                    .toList();

                return ListView.builder(
                  itemCount: zones.length,
                  itemBuilder: (context, index) {
                    final zone = zones[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 8.0,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      zone.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${zone.type.toUpperCase()} • ${zone.radiusMeters.toInt()}m radius',
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              GestureDetector(
                                onTap: () => _deleteZone(zone.id),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.delete,
                                    color: Color(0xFFD32F2F),
                                    size: 20,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _createZone() async {
    if (_zoneNameController.text.isEmpty || _radiusController.text.isEmpty) {
      DialogUtil.showSnackbar(context, 'Please fill all fields', isError: true);
      return;
    }

    try {
      final position = LocationService().getLastKnownPosition();
      if (position == null) {
        DialogUtil.showSnackbar(
          context,
          'Unable to get current location',
          isError: true,
        );
        return;
      }

      final zone = SafeZone(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: _zoneNameController.text,
        type: _selectedType,
        latitude: position.latitude,
        longitude: position.longitude,
        radiusMeters: double.parse(_radiusController.text),
        createdAt: DateTime.now(),
      );

      await _firebaseService.addSafeZone(zone);

      _zoneNameController.clear();
      _radiusController.clear();

      if (mounted) {
        DialogUtil.showSnackbar(context, 'Safe zone created', isError: false);
      }
    } catch (e) {
      if (mounted) {
        DialogUtil.showSnackbar(context, 'Error: $e', isError: true);
      }
    }
  }

  void _deleteZone(String zoneId) async {
    try {
      await _firebaseService.removeSafeZone(zoneId);
      if (mounted) {
        DialogUtil.showSnackbar(context, 'Safe zone deleted', isError: false);
      }
    } catch (e) {
      if (mounted) {
        DialogUtil.showSnackbar(context, 'Error: $e', isError: true);
      }
    }
  }

  @override
  void dispose() {
    _zoneNameController.dispose();
    _zoneTypeController.dispose();
    _radiusController.dispose();
    super.dispose();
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

    // Add tracked contacts
    for (final contact in widget.contacts) {
      markers.add(
        Marker(
          markerId: MarkerId(contact.id),
          position: LatLng(contact.latitude, contact.longitude),
          infoWindow: InfoWindow(
            title: contact.name,
            snippet: contact.distance,
          ),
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
          ? kIsWeb
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.map, color: Colors.white, size: 64),
                        const SizedBox(height: 16),
                        const Text(
                          'Live Map',
                          style: TextStyle(color: Colors.white, fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Location: ${_currentPosition!.latitude.toStringAsFixed(2)}, ${_currentPosition!.longitude.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Markers: ${_markers.length}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  )
                : GoogleMap(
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
                    },
                    myLocationEnabled: true,
                    myLocationButtonEnabled: true,
                    zoomControlsEnabled: true,
                  )
          : Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: Color(0xFFFF2E9E)),
                  const SizedBox(height: 16),
                  const Text(
                    'Loading map...',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }
}

// ============== HOME SCREEN ==============
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  GoogleMapController? _mapController;
  LatLng? _userLocation;
  Set<Marker> _markers = {};
  final _firebaseService = FirebaseService();

  // Mock tracked contacts data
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

  // List to store all contacts (mock + emergency contacts)
  // Start with mock contacts so SOS always has something
  late List<TrackedContact> allContacts;

  @override
  void initState() {
    super.initState();
    try {
      // Initialize all contacts with mock contacts immediately
      allContacts = List.from(trackedContacts);
      _initializeMap();
      // Initialize local notifications with context for navigation
      Future.microtask(() {
        try {
          if (mounted) {
            LocalNotificationHandler().initializeLocalNotifications(context);
          }
          // Start continuous location updates to Firestore every 30 seconds
          // This automatically checks geofences every sync
          if (!kIsWeb) {
            LocationService().startContinuousLocationUpdates();
          } else {
            Logger.info('Skipping location updates on web platform');
          }
          // Load emergency contacts from Firestore
          _loadEmergencyContacts();
        } catch (e) {
          Logger.error('Error in HomeScreen microtask', e);
          // Continue anyway - app should still function
        }
      });
    } catch (e) {
      Logger.error('Error in HomeScreen initState', e);
      // Continue anyway
    }
  }

  // Load emergency contacts from Firestore and add them to the list
  void _loadEmergencyContacts() {
    _firebaseService.getEmergencyContacts().listen((snapshot) {
      if (mounted) {
        setState(() {
          // Always start with mock contacts so SOS always has something
          allContacts = List.from(trackedContacts);

          // Add emergency contacts from Firestore
          for (final contact in snapshot.docs) {
            final name = contact['name'] ?? 'Unknown';
            final phone = contact['phone'] ?? '';
            final contactId = contact.id;

            allContacts.add(
              TrackedContact(
                id: contactId,
                name: name,
                phone: phone,
                latitude: 40.7128, // Default location
                longitude: -74.0060,
                lastUpdate: DateTime.now(),
                status: 'Active',
                distance: 'Contact',
              ),
            );
          }
        });
      }
    });
  }

  Future<void> _initializeMap() async {
    try {
      if (kIsWeb) {
        // Use default location on web
        setState(() {
          _userLocation = const LatLng(40.7128, -74.0060);
        });
        _createMarkers();
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        _userLocation = LatLng(position.latitude, position.longitude);
      });
      _createMarkers();
    } catch (e) {
      Logger.error('Error initializing map', e);
      // Use default location if permission denied
      setState(() {
        _userLocation = const LatLng(40.7128, -74.0060);
      });
      _createMarkers();
    }
  }

  void _createMarkers() {
    final markerSet = <Marker>{};
    // Use allContacts if available, otherwise use trackedContacts
    final contactsToMap = allContacts.isNotEmpty
        ? allContacts
        : trackedContacts;
    for (final contact in contactsToMap) {
      markerSet.add(
        Marker(
          markerId: MarkerId(contact.id),
          position: LatLng(contact.latitude, contact.longitude),
          infoWindow: InfoWindow(title: contact.name, snippet: contact.status),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            contact.status == 'Moving'
                ? BitmapDescriptor.hueRed
                : contact.status == 'Active'
                ? BitmapDescriptor.hueOrange
                : BitmapDescriptor.hueGreen,
          ),
        ),
      );
    }
    if (mounted) {
      setState(() {
        _markers = markerSet;
      });
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    // Stop continuous location updates when leaving home screen
    LocationService().stopContinuousLocationUpdates();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 18, 32, 47),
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
                child: Icon(Icons.settings, color: Colors.white54, size: 24),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Map background or mock map
          _userLocation != null
              ? SizedBox.expand(
                  child: Container(
                    color: const Color.fromARGB(255, 30, 40, 60),
                    child: kIsWeb
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.location_on,
                                  color: Colors.white,
                                  size: 64,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Live Tracking - ${allContacts.length} Contacts',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Location: ${_userLocation!.latitude.toStringAsFixed(2)}, ${_userLocation!.longitude.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : GoogleMap(
                            onMapCreated: (controller) {
                              _mapController = controller;
                            },
                            initialCameraPosition: CameraPosition(
                              target: _userLocation!,
                              zoom: 12,
                            ),
                            markers: _markers,
                            myLocationEnabled: true,
                            myLocationButtonEnabled: false,
                            zoomControlsEnabled: false,
                            mapToolbarEnabled: false,
                          ),
                  ),
                )
              : SizedBox.expand(
                  child: Container(
                    color: const Color.fromARGB(255, 30, 40, 70),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.location_searching,
                            color: Color(0xFFFF2E9E),
                            size: 48,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Loading location...',
                            style: TextStyle(color: Colors.white, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '(Configure Google Maps API key in AndroidManifest.xml)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          // Content on top of map
          Column(
            children: [
              // Emergency SOS Button
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 12.0),
                child: GestureDetector(
                  onTap: () {
                    _showSOSDialog();
                  },
                  child: Container(
                    width: double.infinity,
                    height: 65,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFF2E9E), Color(0xFFD32F2F)],
                      ),
                      borderRadius: BorderRadius.circular(16),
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
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Inter',
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Tracked Contacts List (including Emergency Contacts)
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: allContacts.length,
                  itemBuilder: (context, index) {
                    final contact = allContacts[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: GestureDetector(
                        onTap: () {
                          _showContactDetails(context, contact);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color.fromARGB(220, 25, 45, 65),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.white12, width: 1),
                          ),
                          child: Column(
                            children: [
                              // Contact header
                              Row(
                                children: [
                                  // Avatar
                                  Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        colors: [
                                          const Color(
                                            0xFFFF2E9E,
                                          ).withValues(alpha: 0.7),
                                          const Color(
                                            0xFFD32F2F,
                                          ).withValues(alpha: 0.7),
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
                                  // Contact info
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
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Status indicator
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: contact.status == 'Moving'
                                          ? const Color(
                                              0xFFD32F2F,
                                            ).withValues(alpha: 0.3)
                                          : const Color(
                                              0xFF4CAF50,
                                            ).withValues(alpha: 0.3),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: contact.status == 'Moving'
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
                              // Location info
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
                                        style: TextStyle(
                                          color: Colors.white60,
                                          fontSize: 11,
                                          fontFamily: 'Inter',
                                        ),
                                      ),
                                    ],
                                  ),
                                  // Action buttons
                                  Row(
                                    children: [
                                      // CALL button
                                      GestureDetector(
                                        onTap: () async {
                                          try {
                                            // Clean phone number
                                            final cleanPhone = contact.phone
                                                .replaceAll(
                                                  RegExp(r'[^0-9+]'),
                                                  '',
                                                );

                                            if (cleanPhone.isEmpty) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Invalid phone number',
                                                  ),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                              return;
                                            }

                                            // Try to launch phone call
                                            final Uri phoneUri = Uri(
                                              scheme: 'tel',
                                              path: cleanPhone,
                                            );
                                            await url_launcher.launchUrl(
                                              phoneUri,
                                            );
                                          } catch (e) {
                                            Logger.error(
                                              'Error making call: $e',
                                              e,
                                            );
                                            if (mounted) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Could not initiate call to ${contact.name}',
                                                  ),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFF4CAF50,
                                            ).withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.call,
                                            color: Color(0xFF4CAF50),
                                            size: 18,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // TEXT/SMS button
                                      GestureDetector(
                                        onTap: () async {
                                          try {
                                            // Clean phone number
                                            final cleanPhone = contact.phone
                                                .replaceAll(
                                                  RegExp(r'[^0-9+]'),
                                                  '',
                                                );

                                            if (cleanPhone.isEmpty) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Invalid phone number',
                                                  ),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                              return;
                                            }

                                            // Launch SMS
                                            final Uri smsUri = Uri(
                                              scheme: 'sms',
                                              path: cleanPhone,
                                            );
                                            await url_launcher.launchUrl(
                                              smsUri,
                                            );
                                          } catch (e) {
                                            Logger.error(
                                              'Error sending SMS: $e',
                                              e,
                                            );
                                            if (mounted) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Could not send SMS to ${contact.name}',
                                                  ),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFF2196F3,
                                            ).withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.sms,
                                            color: Color(0xFF2196F3),
                                            size: 18,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // MESSAGE button (for chat)
                                      GestureDetector(
                                        onTap: () {
                                          // Navigate to chat with this contact
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Opening chat with ${contact.name}...',
                                              ),
                                              backgroundColor: const Color(
                                                0xFFFF9800,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFFFF9800,
                                            ).withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.message,
                                            color: Color(0xFFFF9800),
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
                    );
                  },
                ),
              ),
              // Bottom navigation
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 25, 45, 65),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    border: Border(
                      top: BorderSide(color: Colors.white12, width: 1),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildNavButton(Icons.home, 'Home', true),
                      _buildNavButton(Icons.people, 'Contacts', false),
                      _buildNavButton(Icons.chat_bubble_outline, 'Chat', false),
                      _buildNavButton(Icons.history, 'History', false),
                      _buildNavButton(Icons.person, 'Profile', false),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNavButton(IconData icon, String label, bool isActive) {
    return GestureDetector(
      onTap: () {
        if (label == 'Contacts') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const EmergencyContactsScreen(),
            ),
          );
        } else if (label == 'Chat') {
          // Get the current user's name for the chatbot
          final user = FirebaseAuth.instance.currentUser;
          final userName = user?.displayName ?? 'User';
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatScreen(userName: userName),
            ),
          );
        } else if (label == 'History') {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const HistoryScreen()),
          );
        } else if (label == 'Profile') {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ProfileScreen()),
          );
        }
      },
      child: Column(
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
      ),
    );
  }

  void _showSOSDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color.fromARGB(255, 25, 45, 65),
        title: const Text(
          'Emergency SOS - ACTUAL CALLS WILL BE MADE',
          style: TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        content: const Text(
          '⚠️ WARNING: This will immediately:\n\n'
          '• CALL all your emergency contacts\n'
          '• SEND SMS to all emergency contacts\n'
          '• SHARE your location with them\n\n'
          'Are you sure? This cannot be undone!',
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
            onTap: () async {
              Navigator.pop(dialogContext);

              // Fetch emergency contacts from Firestore
              List<Map<String, dynamic>> emergencyContacts = [];
              try {
                final userId = FirebaseAuth.instance.currentUser?.uid;
                if (userId != null) {
                  final snapshot = await FirebaseFirestore.instance
                      .collection('users')
                      .doc(userId)
                      .collection('emergencyContacts')
                      .get();

                  emergencyContacts = snapshot.docs
                      .map(
                        (doc) => {
                          'name': doc['name'] ?? 'Unknown',
                          'phone': doc['phone'] ?? '',
                          'id': doc.id,
                        },
                      )
                      .toList();
                }
              } catch (e) {
                Logger.error('Error fetching emergency contacts', e);
              }

              // Get current location
              final position = await LocationService().getCurrentLocation();
              String locationText = position != null
                  ? 'Latitude: ${position.latitude.toStringAsFixed(4)}, Longitude: ${position.longitude.toStringAsFixed(4)}'
                  : 'Location unavailable';

              // If no contacts, show error
              if (emergencyContacts.isEmpty) {
                if (mounted) {
                  DialogUtil.showSnackbar(
                    context,
                    '❌ No emergency contacts configured.\nPlease add contacts first in the Contacts section.',
                    isError: true,
                  );
                }
                return;
              }

              // Show starting notification
              if (mounted) {
                DialogUtil.showSnackbar(
                  context,
                  '🚨 EMERGENCY SOS ACTIVATED - Making calls and sending SMS...',
                  isError: false,
                );
              }

              int callsAttempted = 0;
              int smsAttempted = 0;

              // Call and SMS to each emergency contact
              for (final contact in emergencyContacts) {
                try {
                  final phoneNumber = contact['phone'] as String;
                  final contactName = contact['name'] as String;

                  if (phoneNumber.isEmpty) {
                    continue;
                  }

                  // Clean phone number
                  final cleanPhone = phoneNumber.replaceAll(
                    RegExp(r'[^\d+]'),
                    '',
                  );

                  // INITIATE PHONE CALL
                  try {
                    final callUri = Uri(scheme: 'tel', path: cleanPhone);
                    await url_launcher.launchUrl(callUri);
                    callsAttempted++;
                    Logger.info(
                      'SOS: Call initiated to $contactName ($cleanPhone)',
                    );
                  } catch (e) {
                    Logger.error(
                      'Failed to initiate call to $contactName: $e',
                      e,
                    );
                  }

                  // Small delay between calls
                  await Future.delayed(const Duration(seconds: 1));

                  // SEND SMS WITH LOCATION
                  try {
                    final smsUri = Uri(scheme: 'sms', path: cleanPhone);
                    await url_launcher.launchUrl(smsUri);
                    smsAttempted++;
                    Logger.info(
                      'SOS: SMS initiated to $contactName ($cleanPhone)',
                    );
                  } catch (e) {
                    Logger.error('Failed to send SMS to $contactName: $e', e);
                  }

                  // Delay between contacts
                  await Future.delayed(const Duration(seconds: 1));
                } catch (e) {
                  Logger.error('Error processing SOS for contact: $e', e);
                }
              }

              // Log SOS event to Firestore
              try {
                final userId = FirebaseAuth.instance.currentUser?.uid;
                if (userId != null) {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(userId)
                      .collection('sosAlerts')
                      .add({
                        'timestamp': FieldValue.serverTimestamp(),
                        'latitude': position?.latitude,
                        'longitude': position?.longitude,
                        'location': locationText,
                        'contactsAttempted': emergencyContacts.length,
                        'callsAttempted': callsAttempted,
                        'smsAttempted': smsAttempted,
                        'status': 'activated',
                      });
                }
              } catch (e) {
                Logger.error('Error logging SOS alert', e);
              }

              // Show final results
              if (mounted) {
                await Future.delayed(const Duration(milliseconds: 500));
                DialogUtil.showSnackbar(
                  context,
                  '✅ SOS COMPLETE:\n'
                  '📞 Calls attempted: $callsAttempted/${emergencyContacts.length}\n'
                  '💬 SMS sent: $smsAttempted/${emergencyContacts.length}\n'
                  '📍 Location shared: $locationText',
                  isError: false,
                );
              }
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Calling ${contact.name}...')),
                  );
                }),
                _buildActionButton(Icons.sms, 'Message', Colors.blue, () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('SMS to ${contact.name}...')),
                  );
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
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionButton(
                  Icons.history,
                  'History',
                  const Color(0xFFFF2E9E),
                  () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const HistoryScreen(),
                      ),
                    );
                  },
                ),
                _buildActionButton(
                  Icons.person,
                  'Profile',
                  const Color(0xFFD32F2F),
                  () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ProfileScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Location Details',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildDetailRow('Distance:', contact.distance),
                  _buildDetailRow('Latitude:', contact.latitude.toString()),
                  _buildDetailRow('Longitude:', contact.longitude.toString()),
                  _buildDetailRow('Status:', contact.status),
                  _buildDetailRow(
                    'Last Update:',
                    _formatTime(contact.lastUpdate),
                  ),
                ],
              ),
            ),
          ],
        ),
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
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return '${difference.inSeconds}s ago';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}

// ============== MODEL CLASS ==============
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
