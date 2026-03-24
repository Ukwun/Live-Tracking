import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'auth_service.dart';

/// Manages all database operations with optimizations for scale
/// - Query result limits to prevent memory issues
/// - Listener lifecycle management
/// - Offline queue support (via OfflineSyncService)
class OptimizedDatabaseService {
  static final OptimizedDatabaseService _instance =
      OptimizedDatabaseService._internal();

  factory OptimizedDatabaseService() {
    return _instance;
  }

  OptimizedDatabaseService._internal();

  final _firestore = FirebaseFirestore.instance;
  final _auth = AuthService();

  // Listener tracking for cleanup
  final Map<String, StreamSubscription> _activeListeners = {};

  /// Get emergency contacts with limits
  Stream<QuerySnapshot> getEmergencyContacts() {
    final userId = _auth.getCurrentUserId();
    if (userId != null) {
      return _firestore
          .collection('users')
          .doc(userId)
          .collection('emergencyContacts')
          .orderBy('createdAt', descending: true)
          .limit(100) // Cap at 100 to prevent memory bloat
          .snapshots();
    }
    return const Stream.empty();
  }

  /// Get SOS alerts with pagination support
  /// Limits to 50 most recent to reduce Firestore reads
  Stream<QuerySnapshot> getSOSAlertsHistory({int limit = 50}) {
    final userId = _auth.getCurrentUserId();
    if (userId != null) {
      return _firestore
          .collection('sosAlerts')
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .snapshots();
    }
    return const Stream.empty();
  }

  /// Get paginated SOS alerts for older history
  Future<List<DocumentSnapshot>> getSOSAlertsPage({
    required int limit,
    DocumentSnapshot? startAfter,
  }) async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId == null) return [];

      var query = _firestore
          .collection('sosAlerts')
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .limit(limit);

      if (startAfter != null) {
        query = query.startAfterDocument(startAfter);
      }

      final snapshot = await query.get();
      return snapshot.docs;
    } catch (e) {
      debugPrint('Error fetching SOS alerts page: $e');
      return [];
    }
  }

  /// Get geofence events with limits
  Stream<QuerySnapshot> getGeofenceEvents({int limit = 30}) {
    final userId = _auth.getCurrentUserId();
    if (userId != null) {
      return _firestore
          .collection('users')
          .doc(userId)
          .collection('geofenceEvents')
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .snapshots();
    }
    return const Stream.empty();
  }

  /// Get active SOS alerts (status = 'active')
  Stream<QuerySnapshot> getActiveSOS() {
    final userId = _auth.getCurrentUserId();
    if (userId != null) {
      return _firestore
          .collection('sosAlerts')
          .where('userId', isEqualTo: userId)
          .where('status', isEqualTo: 'active')
          .orderBy('timestamp', descending: true)
          .snapshots();
    }
    return const Stream.empty();
  }

  /// Track listener for cleanup
  void _trackListener(String key, StreamSubscription subscription) {
    _activeListeners[key] = subscription;
  }

  /// Cancel a specific listener
  void cancelListener(String key) {
    _activeListeners[key]?.cancel();
    _activeListeners.remove(key);
  }

  /// Cancel all active listeners (call in dispose)
  void cancelAllListeners() {
    for (var subscription in _activeListeners.values) {
      subscription.cancel();
    }
    _activeListeners.clear();
  }

  /// Update user location (optimized - not merge to reduce writes)
  Future<void> updateUserLocation(double latitude, double longitude) async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId != null) {
        // Create separate location document for frequent updates
        await _firestore.collection('locations').doc(userId).set({
          'latitude': latitude,
          'longitude': longitude,
          'timestamp': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        // Update user doc only every 5 minutes via batch
        // (Not on every location update to save cost)
      }
    } catch (e) {
      debugPrint('Error updating location: $e');
      rethrow;
    }
  }

  /// Batch update location every 5 minutes
  Future<void> batchUpdateUserLocationStatus() async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId != null) {
        await _firestore.collection('users').doc(userId).update({
          'lastLocationUpdate': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint('Error batch updating location status: $e');
    }
  }
}
