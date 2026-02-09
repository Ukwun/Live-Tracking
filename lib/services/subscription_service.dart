import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/pricing_plan.dart';
import 'logger_service.dart';

class SubscriptionService {
  static final SubscriptionService _instance = SubscriptionService._internal();

  factory SubscriptionService() {
    return _instance;
  }

  SubscriptionService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get user's current subscription
  Future<UserSubscription> getUserSubscription(String userId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('subscription')
          .doc('current')
          .get();

      if (doc.exists) {
        return UserSubscription.fromJson({
          'userId': userId,
          ...doc.data() ?? {},
        });
      }

      // Default to free tier if no subscription found
      return _createFreeSubscription(userId);
    } catch (e) {
      Logger.error('Error getting user subscription', e);
      return _createFreeSubscription(userId);
    }
  }

  /// Create initial free subscription
  UserSubscription _createFreeSubscription(String userId) {
    return UserSubscription(
      userId: userId,
      currentTier: PricingTier.guardian,
      subscriptionStartDate: DateTime.now(),
      subscriptionEndDate: null, // Free tier never expires
      isActive: true,
      autoRenew: false,
      sosCallsUsedThisMonth: 0,
      lastSosCallDate: DateTime.now(),
    );
  }

  /// Initialize subscription for new user
  Future<void> initializeSubscription(String userId) async {
    try {
      final subscription = _createFreeSubscription(userId);
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('subscription')
          .doc('current')
          .set(subscription.toJson());
      Logger.info('Subscription initialized for user: $userId');
    } catch (e) {
      Logger.error('Error initializing subscription', e);
    }
  }

  /// Check if user can add more emergency contacts
  Future<bool> canAddEmergencyContact(String userId) async {
    try {
      final subscription = await getUserSubscription(userId);
      if (subscription.currentPlan.emergencyContactsLimit == -1) return true;

      final contactsSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('emergencyContacts')
          .get();

      return contactsSnapshot.docs.length <
          subscription.currentPlan.emergencyContactsLimit;
    } catch (e) {
      Logger.error('Error checking emergency contact limit', e);
      return false;
    }
  }

  /// Check if user can make SOS call
  Future<bool> canMakeSOSCall(String userId) async {
    try {
      final subscription = await getUserSubscription(userId);

      // Check if subscription is active
      if (!subscription.isActive || subscription.isExpired) {
        return false;
      }

      // Check SOS call limit for free tier
      if (subscription.currentPlan.hasUnlimitedSOS) {
        return true;
      }

      return subscription.sosCallsAvailable;
    } catch (e) {
      Logger.error('Error checking SOS call availability', e);
      return false;
    }
  }

  /// Record SOS call usage
  Future<void> recordSOSCall(String userId) async {
    try {
      final subscription = await getUserSubscription(userId);

      // Reset monthly counter if needed
      DateTime now = DateTime.now();
      DateTime lastCall = subscription.lastSosCallDate;

      int newSOSCallCount = subscription.sosCallsUsedThisMonth + 1;

      // If new month, reset counter
      if (now.month != lastCall.month || now.year != lastCall.year) {
        newSOSCallCount = 1;
      }

      await _firestore
          .collection('users')
          .doc(userId)
          .collection('subscription')
          .doc('current')
          .update({
            'sosCallsUsedThisMonth': newSOSCallCount,
            'lastSosCallDate': now.toIso8601String(),
          });

      Logger.info('SOS call recorded for user: $userId');
    } catch (e) {
      Logger.error('Error recording SOS call', e);
    }
  }

  /// Upgrade user's subscription
  Future<bool> upgradePlan(String userId, PricingTier newTier) async {
    try {
      final now = DateTime.now();
      final endDate = now.add(Duration(days: 30));

      await _firestore
          .collection('users')
          .doc(userId)
          .collection('subscription')
          .doc('current')
          .update({
            'currentTier': newTier.index,
            'subscriptionStartDate': now.toIso8601String(),
            'subscriptionEndDate': endDate.toIso8601String(),
            'isActive': true,
            'autoRenew': true,
            'sosCallsUsedThisMonth': 0, // Reset on upgrade
          });

      Logger.info('User $userId upgraded to ${newTier.name}');
      return true;
    } catch (e) {
      Logger.error('Error upgrading plan', e);
      return false;
    }
  }

  /// Downgrade user's subscription
  Future<bool> downgradePlan(String userId, PricingTier newTier) async {
    try {
      // Downgrade takes effect immediately
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('subscription')
          .doc('current')
          .update({
            'currentTier': newTier.index,
            'subscriptionEndDate': null,
            'autoRenew': false,
            'sosCallsUsedThisMonth': 0, // Reset on downgrade
          });

      Logger.info('User $userId downgraded to ${newTier.name}');
      return true;
    } catch (e) {
      Logger.error('Error downgrading plan', e);
      return false;
    }
  }

  /// Cancel subscription
  Future<bool> cancelSubscription(String userId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('subscription')
          .doc('current')
          .update({
            'currentTier': PricingTier.guardian.index,
            'isActive': false,
            'autoRenew': false,
            'subscriptionEndDate': DateTime.now().toIso8601String(),
          });

      Logger.info('Subscription cancelled for user: $userId');
      return true;
    } catch (e) {
      Logger.error('Error cancelling subscription', e);
      return false;
    }
  }

  /// Get user's remaining features
  Future<Map<String, dynamic>> getUserFeatures(String userId) async {
    try {
      final subscription = await getUserSubscription(userId);
      final plan = subscription.currentPlan;

      return {
        'emergencyContactsLimit': plan.emergencyContactsLimit,
        'emergencyContactsUsed': await _getEmergencyContactCount(userId),
        'sosCallsRemaining': subscription.remainingSosCalls,
        'locationHistoryDays': plan.locationHistoryDays,
        'locationUpdateFrequency': plan.locationUpdateFrequencySec,
        'hasAdFree': plan.adFree,
        'hasPrioritySupport': plan.prioritySupport,
        'hasFamilyGroups': plan.familyGroups,
        'hasAdvancedAnalytics': plan.advancedAnalytics,
      };
    } catch (e) {
      Logger.error('Error getting user features', e);
      return {};
    }
  }

  /// Get emergency contact count
  Future<int> _getEmergencyContactCount(String userId) async {
    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('emergencyContacts')
        .get();
    return snapshot.docs.length;
  }

  /// Get subscription stream (for real-time updates)
  Stream<UserSubscription?> getUserSubscriptionStream(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('subscription')
        .doc('current')
        .snapshots()
        .map((doc) {
          if (doc.exists) {
            return UserSubscription.fromJson({
              'userId': userId,
              ...doc.data() ?? {},
            });
          }
          return null;
        });
  }
}
