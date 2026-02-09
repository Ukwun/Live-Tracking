import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';
import '../models/payment_model.dart';
import '../models/pricing_plan.dart';
import 'logger_service.dart';

class PaymentService {
  static final PaymentService _instance = PaymentService._internal();

  factory PaymentService() {
    return _instance;
  }

  PaymentService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late PaymentConfig _paymentConfig;
  bool _initialized = false;

  /// Initialize payment service with Flutterwave config
  void initialize({
    required String flutterwavePublicKey,
    required String appName,
    required String merchantEmail,
    bool enableTestMode = false,
  }) {
    _paymentConfig = PaymentConfig(
      flutterwavePublicKey: flutterwavePublicKey,
      appName: appName,
      merchantEmail: merchantEmail,
      enableTestMode: enableTestMode,
    );
    _initialized = true;
    Logger.info('PaymentService initialized with Flutterwave');
  }

  /// Get Flutterwave public key for transactions
  String getPublicKey() {
    if (!_initialized) {
      throw Exception(
        'PaymentService not initialized. Call initialize() first.',
      );
    }
    return _paymentConfig.flutterwavePublicKey;
  }

  /// Check if service is initialized
  bool get isInitialized => _initialized;

  /// Process card payment via Flutterwave
  /// Note: Actual Flutterwave SDK integration is handled in the UI layer (PaymentScreen)
  /// This method saves the transaction after successful payment callback from UI
  Future<PaymentTransaction?> processCardPayment({
    required String userId,
    required String userEmail,
    required String userName,
    required PricingTier planTier,
    required String phoneNumber,
    String? flutterwaveReference,
  }) async {
    try {
      final plan = PricingPlans.getPlanByTier(planTier);
      final transactionId = _generateTransactionId();
      final amount = plan.price;

      Logger.info(
        'Processing card payment for user: $userId, amount: ₦$amount',
      );

      // Create transaction record
      final transaction = PaymentTransaction(
        transactionId: transactionId,
        userId: userId,
        planTier: planTier,
        amount: amount.toDouble(),
        paymentMethod: PaymentMethod.card,
        status: PaymentStatus.completed,
        createdAt: DateTime.now(),
        completedAt: DateTime.now(),
        flutterwaveReference: flutterwaveReference ?? 'FW_$transactionId',
        metadata: {
          'customerName': userName,
          'customerEmail': userEmail,
          'customerPhone': phoneNumber,
        },
      );

      // Save transaction
      await _saveTransaction(transaction);

      // Upgrade subscription
      await SubscriptionService().upgradePlan(userId, planTier);

      Logger.info('Card payment successful for user: $userId');
      return transaction;
    } catch (e) {
      Logger.error('Error processing card payment', e);
      return null;
    }
  }

  /// Process bank transfer payment (generates transfer details)
  Future<BankTransferDetails?> initiateBankTransfer({
    required String userId,
    required PricingTier planTier,
  }) async {
    try {
      final plan = PricingPlans.getPlanByTier(planTier);
      final transferRef = _generateTransactionId();
      final amount = plan.price;

      Logger.info('Initiating bank transfer for user: $userId');

      // Create bank transfer details
      // In production, these would come from your backend/Flutterwave account
      final bankDetails = BankTransferDetails(
        bankName: 'Zenith Bank', // Example Nigerian bank
        accountNumber: '1234567890', // Your business account
        accountName: 'Steve Finder Payments',
        bankCode: '057', // Zenith Bank code
        transferReference: transferRef,
        amount: amount,
        description: 'Steve Finder Subscription - ${plan.name} Plan',
      );

      // Save pending transaction
      final transaction = PaymentTransaction(
        transactionId: transferRef,
        userId: userId,
        planTier: planTier,
        amount: amount,
        paymentMethod: PaymentMethod.bankTransfer,
        status: PaymentStatus.pending,
        createdAt: DateTime.now(),
        metadata: {
          'bankName': bankDetails.bankName,
          'accountNumber': bankDetails.accountNumber,
          'accountName': bankDetails.accountName,
          'bankCode': bankDetails.bankCode,
        },
      );

      await _saveTransaction(transaction);

      Logger.info(
        'Bank transfer initiated for user: $userId, ref: $transferRef',
      );
      return bankDetails;
    } catch (e) {
      Logger.error('Error initiating bank transfer', e);
      return null;
    }
  }

  /// Verify bank transfer payment (manual verification webhook)
  Future<bool> verifyBankTransfer({
    required String transferReference,
    required String userId,
  }) async {
    try {
      final transactionDoc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('payments')
          .doc(transferReference)
          .get();

      if (!transactionDoc.exists) {
        Logger.warn('Transaction not found: $transferReference');
        return false;
      }

      final transaction = PaymentTransaction.fromJson({
        'id': transferReference,
        ...transactionDoc.data() ?? {},
      });

      // Update transaction status to completed
      final updatedTransaction = transaction.copyWith(
        status: PaymentStatus.completed,
        completedAt: DateTime.now(),
      );

      await _firestore
          .collection('users')
          .doc(userId)
          .collection('payments')
          .doc(transferReference)
          .update(updatedTransaction.toJson());

      // Upgrade subscription
      await SubscriptionService().upgradePlan(userId, transaction.planTier);

      Logger.info('Bank transfer verified for user: $userId');
      return true;
    } catch (e) {
      Logger.error('Error verifying bank transfer', e);
      return false;
    }
  }

  /// Get payment history for user
  Future<List<PaymentTransaction>> getPaymentHistory(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('payments')
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        return PaymentTransaction.fromJson({
          'transactionId': doc.id,
          ...doc.data(),
        });
      }).toList();
    } catch (e) {
      Logger.error('Error fetching payment history', e);
      return [];
    }
  }

  /// Get single payment transaction
  Future<PaymentTransaction?> getPayment(
    String userId,
    String transactionId,
  ) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('payments')
          .doc(transactionId)
          .get();

      if (doc.exists) {
        return PaymentTransaction.fromJson({
          'transactionId': transactionId,
          ...doc.data() ?? {},
        });
      }
      return null;
    } catch (e) {
      Logger.error('Error fetching payment', e);
      return null;
    }
  }

  /// Cancel failed payment
  Future<bool> cancelPayment(String userId, String transactionId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('payments')
          .doc(transactionId)
          .update({
            'status': PaymentStatus.cancelled.index,
            'completedAt': DateTime.now().toIso8601String(),
          });

      Logger.info('Payment cancelled: $transactionId');
      return true;
    } catch (e) {
      Logger.error('Error cancelling payment', e);
      return false;
    }
  }

  /// Save transaction to Firestore
  Future<void> _saveTransaction(PaymentTransaction transaction) async {
    try {
      await _firestore
          .collection('users')
          .doc(transaction.userId)
          .collection('payments')
          .doc(transaction.transactionId)
          .set(transaction.toJson());

      Logger.info('Transaction saved: ${transaction.transactionId}');
    } catch (e) {
      Logger.error('Error saving transaction', e);
    }
  }

  /// Generate unique transaction ID
  String _generateTransactionId() {
    final random = Random();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final randomNum = random.nextInt(10000);
    return 'SF_${timestamp}_$randomNum';
  }

  /// Get payment status
  Future<PaymentStatus?> getPaymentStatus(
    String userId,
    String transactionId,
  ) async {
    try {
      final transaction = await getPayment(userId, transactionId);
      return transaction?.status;
    } catch (e) {
      Logger.error('Error getting payment status', e);
      return null;
    }
  }

  /// Check if user has active paid subscription
  Future<bool> hasActivePaidSubscription(String userId) async {
    try {
      final payments = await getPaymentHistory(userId);

      // Find most recent successful payment
      PaymentTransaction? recentSuccessfulPayment;
      for (final payment in payments.reversed) {
        if (payment.isSuccessful) {
          recentSuccessfulPayment = payment;
          break;
        }
      }

      if (recentSuccessfulPayment == null) return false;

      // Check if subscription is still active
      final subscription = await SubscriptionService().getUserSubscription(
        userId,
      );
      return subscription.isActive && !subscription.isExpired;
    } catch (e) {
      Logger.error('Error checking paid subscription', e);
      return false;
    }
  }

  /// Get payment stats
  Future<Map<String, dynamic>> getPaymentStats(String userId) async {
    try {
      final payments = await getPaymentHistory(userId);
      double totalSpent = 0;
      int totalTransactions = 0;
      int successfulPayments = 0;
      int failedPayments = 0;

      for (final payment in payments) {
        totalTransactions++;
        if (payment.isSuccessful) {
          totalSpent += payment.amount;
          successfulPayments++;
        } else if (payment.status == PaymentStatus.failed) {
          failedPayments++;
        }
      }

      return {
        'totalSpent': totalSpent,
        'totalTransactions': totalTransactions,
        'successfulPayments': successfulPayments,
        'failedPayments': failedPayments,
        'averageTransaction': totalTransactions > 0
            ? totalSpent / successfulPayments
            : 0,
      };
    } catch (e) {
      Logger.error('Error calculating payment stats', e);
      return {};
    }
  }
}

// Forward declaration to avoid circular imports
class SubscriptionService {
  static final SubscriptionService _instance = SubscriptionService._internal();

  factory SubscriptionService() {
    return _instance;
  }

  SubscriptionService._internal();

  /// Placeholder for upgrade plan method
  Future<bool> upgradePlan(String userId, PricingTier tier) async {
    // This will be imported from the actual SubscriptionService
    return true;
  }

  /// Placeholder for get user subscription method
  Future<UserSubscription> getUserSubscription(String userId) async {
    // This will be imported from the actual SubscriptionService
    return UserSubscription(
      userId: userId,
      currentTier: PricingTier.guardian,
      subscriptionStartDate: DateTime.now(),
      isActive: true,
      autoRenew: false,
      sosCallsUsedThisMonth: 0,
      lastSosCallDate: DateTime.now(),
    );
  }
}

// Forward declaration of UserSubscription
class UserSubscription {
  final String userId;
  final PricingTier currentTier;
  final DateTime? subscriptionStartDate;
  final DateTime? subscriptionEndDate;
  final bool isActive;
  final bool autoRenew;
  final int sosCallsUsedThisMonth;
  final DateTime lastSosCallDate;

  UserSubscription({
    required this.userId,
    required this.currentTier,
    this.subscriptionStartDate,
    this.subscriptionEndDate,
    required this.isActive,
    required this.autoRenew,
    required this.sosCallsUsedThisMonth,
    required this.lastSosCallDate,
  });

  bool get isExpired {
    if (subscriptionEndDate == null) return false;
    return DateTime.now().isAfter(subscriptionEndDate!);
  }
}
