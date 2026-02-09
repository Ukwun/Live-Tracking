import 'package:flutter_test/flutter_test.dart';
import 'package:steve_finder/models/payment_model.dart';
import 'package:steve_finder/models/pricing_plan.dart';

/// End-to-End Test Helper Class for Payment System
class PaymentTestHelper {
  Future<void> setUp() async {
    // No initialization needed for pure model tests
    // Firebase tests would be integration tests on device
  }

  /// Test transaction model serialization/deserialization
  void testPaymentTransactionSerialization() {
    final transaction = PaymentTransaction(
      transactionId: 'TXN_001',
      userId: 'user-123',
      planTier: PricingTier.safeguard,
      amount: 7999.0,
      paymentMethod: PaymentMethod.card,
      status: PaymentStatus.completed,
      createdAt: DateTime.now(),
      completedAt: DateTime.now(),
      flutterwaveReference: 'FW_TXN_12345',
      metadata: {'customerName': 'John Doe'},
    );

    // Test JSON serialization
    final json = transaction.toJson();
    expect(json['transactionId'], 'TXN_001');
    expect(json['amount'], 7999.0);
    expect(json['paymentMethod'], 0); // card = 0

    // Test deserialization
    final restored = PaymentTransaction.fromJson(json);
    expect(restored.transactionId, transaction.transactionId);
    expect(restored.amount, transaction.amount);
    expect(restored.isSuccessful, true);
  }

  /// Test bank transfer details model
  void testBankTransferDetailsModel() {
    final details = BankTransferDetails(
      bankName: 'Zenith Bank',
      accountNumber: '1234567890',
      accountName: 'Steve Finder Payments',
      bankCode: '057',
      transferReference: 'SF_20240207_001',
      amount: 2999.0,
      description: 'Steve Finder Subscription - Protector Plan',
    );

    expect(details.bankName, 'Zenith Bank');
    expect(details.accountNumber, '1234567890');
    expect(details.amount, 2999.0);

    // Test JSON serialization
    final json = details.toJson();
    expect(json.isNotEmpty, true);
  }

  /// Test payment status transitions
  void testPaymentStatusTransitions() {
    // Pending → Processing → Completed
    var status = PaymentStatus.pending;
    expect(status.index, 0);

    status = PaymentStatus.processing;
    expect(status.index, 1);

    status = PaymentStatus.completed;
    expect(status.index, 2);

    // Failed state
    status = PaymentStatus.failed;
    expect(status.index, 3);

    // Cancelled state
    status = PaymentStatus.cancelled;
    expect(status.index, 4);
  }

  /// Test payment method enum
  void testPaymentMethodEnum() {
    expect(PaymentMethod.card.index, 0);
    expect(PaymentMethod.bankTransfer.index, 1);
    expect(PaymentMethod.mobileMoney.index, 2);
    expect(PaymentMethod.ussd.index, 3);
  }

  /// Test pricing plan enum
  void testPricingTierEnum() {
    expect(PricingTier.guardian.index, 0);
    expect(PricingTier.protector.index, 1);
    expect(PricingTier.safeguard.index, 2);
  }

  /// Test payment config model
  void testPaymentConfigModel() {
    final config = PaymentConfig(
      flutterwavePublicKey: 'FLWPUBK_TEST_KEY',
      appName: 'Steve Finder',
      merchantEmail: 'merchant@example.com',
      enableTestMode: true,
    );

    expect(config.flutterwavePublicKey, 'FLWPUBK_TEST_KEY');
    expect(config.enableTestMode, true);
  }

  /// Clean up after tests
  Future<void> tearDown() async {
    // Clean up test data if needed
  }
}

/// Unit Tests
void main() {
  group('Payment System Unit Tests', () {
    late PaymentTestHelper helper;

    setUpAll(() async {
      helper = PaymentTestHelper();
      await helper.setUp();
    });

    test('PaymentTransaction Serialization', () {
      helper.testPaymentTransactionSerialization();
    });

    test('BankTransferDetails Model', () {
      helper.testBankTransferDetailsModel();
    });

    test('PaymentStatus Transitions', () {
      helper.testPaymentStatusTransitions();
    });

    test('PaymentMethod Enum', () {
      helper.testPaymentMethodEnum();
    });

    test('PricingTier Enum', () {
      helper.testPricingTierEnum();
    });

    test('PaymentConfig Model', () {
      helper.testPaymentConfigModel();
    });

    tearDownAll(() async {
      await helper.tearDown();
    });
  });
}
