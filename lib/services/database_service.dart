import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();

  factory DatabaseService() {
    return _instance;
  }

  DatabaseService._internal();

  final _firestore = FirebaseFirestore.instance;
  final _auth = AuthService();

  // User profile operations
  Future<void> updateUserProfile({
    required String fullName,
    required String email,
  }) async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId != null) {
        await _firestore.collection('users').doc(userId).set({
          'email': email,
          'fullName': fullName,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('Error updating user profile: $e');
    }
  }

  // Location tracking
  Future<void> updateUserLocation(double latitude, double longitude) async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId != null) {
        // Use set with merge to create document if it doesn't exist
        await _firestore.collection('users').doc(userId).set({
          'latitude': latitude,
          'longitude': longitude,
          'lastLocationUpdate': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('Error updating location: $e');
    }
  }

  // Emergency contacts
  Future<void> addEmergencyContact(String name, String phone) async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId != null) {
        await _firestore
            .collection('users')
            .doc(userId)
            .collection('emergencyContacts')
            .add({
              'name': name,
              'phone': phone,
              'addedAt': FieldValue.serverTimestamp(),
            });
      }
    } catch (e) {
      debugPrint('Error adding emergency contact: $e');
    }
  }

  Future<void> removeEmergencyContact(String contactId) async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId != null) {
        await _firestore
            .collection('users')
            .doc(userId)
            .collection('emergencyContacts')
            .doc(contactId)
            .delete();
      }
    } catch (e) {
      debugPrint('Error removing emergency contact: $e');
    }
  }

  Stream<QuerySnapshot> getEmergencyContacts() {
    final userId = _auth.getCurrentUserId();
    if (userId != null) {
      return _firestore
          .collection('users')
          .doc(userId)
          .collection('emergencyContacts')
          .orderBy('createdAt', descending: true)
          .limit(100) // Maximum 100 contacts to prevent memory issues
          .snapshots();
    }
    return const Stream.empty();
  }

  // SOS alerts
  Future<void> sendSOSAlert(double latitude, double longitude) async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId != null) {
        // Get emergency contacts count
        final contacts = await _firestore
            .collection('users')
            .doc(userId)
            .collection('emergencyContacts')
            .get();

        // Create SOS record
        await _firestore.collection('sosAlerts').add({
          'userId': userId,
          'latitude': latitude,
          'longitude': longitude,
          'timestamp': FieldValue.serverTimestamp(),
          'contactsNotified': contacts.docs.length,
        });
      }
    } catch (e) {
      debugPrint('Error sending SOS alert: $e');
    }
  }

  // Get user data
  Future<DocumentSnapshot> getUserData() async {
    try {
      final userId = _auth.getCurrentUserId();
      if (userId != null) {
        return await _firestore.collection('users').doc(userId).get();
      }
      throw Exception('User not authenticated');
    } catch (e) {
      debugPrint('Error getting user data: $e');
      rethrow;
    }
  }

  // Get SOS alerts history
  Stream<QuerySnapshot> getSOSAlertsHistory() {
    final userId = _auth.getCurrentUserId();
    if (userId != null) {
      return _firestore
          .collection('sosAlerts')
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .limit(50)
          .snapshots();
    }
    return const Stream.empty();
  }
}
