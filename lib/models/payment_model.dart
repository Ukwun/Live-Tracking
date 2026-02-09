import 'pricing_plan.dart';

/// Enum for payment methods
enum PaymentMethod {
  card, // Credit/Debit card
  bankTransfer, // Direct bank transfer
  mobileMoney, // Mobile money
  ussd, // USSD for Nigerian users
}

/// Enum for payment status
enum PaymentStatus { pending, processing, completed, failed, cancelled }

/// Model for payment transaction
class PaymentTransaction {
  final String transactionId;
  final String userId;
  final PricingTier planTier;
  final double amount;
  final PaymentMethod paymentMethod;
  final PaymentStatus status;
  final DateTime createdAt;
  final DateTime? completedAt;
  final String? flutterwaveReference;
  final String? errorMessage;
  final Map<String, dynamic> metadata;

  PaymentTransaction({
    required this.transactionId,
    required this.userId,
    required this.planTier,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
    this.completedAt,
    this.flutterwaveReference,
    this.errorMessage,
    this.metadata = const {},
  });

  /// Check if payment is successful
  bool get isSuccessful => status == PaymentStatus.completed;

  /// Check if payment is pending
  bool get isPending => status == PaymentStatus.pending;

  /// Get duration of transaction
  Duration? get duration {
    if (completedAt == null) return null;
    return completedAt!.difference(createdAt);
  }

  /// Create from JSON
  factory PaymentTransaction.fromJson(Map<String, dynamic> json) {
    return PaymentTransaction(
      transactionId: json['transactionId'] as String,
      userId: json['userId'] as String,
      planTier: PricingTier.values[json['planTier'] as int],
      amount: (json['amount'] as num).toDouble(),
      paymentMethod: PaymentMethod.values[json['paymentMethod'] as int],
      status: PaymentStatus.values[json['status'] as int],
      createdAt: DateTime.parse(json['createdAt'] as String),
      completedAt: json['completedAt'] != null
          ? DateTime.parse(json['completedAt'] as String)
          : null,
      flutterwaveReference: json['flutterwaveReference'] as String?,
      errorMessage: json['errorMessage'] as String?,
      metadata: json['metadata'] as Map<String, dynamic>? ?? {},
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
    'transactionId': transactionId,
    'userId': userId,
    'planTier': planTier.index,
    'amount': amount,
    'paymentMethod': paymentMethod.index,
    'status': status.index,
    'createdAt': createdAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
    'flutterwaveReference': flutterwaveReference,
    'errorMessage': errorMessage,
    'metadata': metadata,
  };

  /// Copy with changes
  PaymentTransaction copyWith({
    String? transactionId,
    String? userId,
    PricingTier? planTier,
    double? amount,
    PaymentMethod? paymentMethod,
    PaymentStatus? status,
    DateTime? createdAt,
    DateTime? completedAt,
    String? flutterwaveReference,
    String? errorMessage,
    Map<String, dynamic>? metadata,
  }) {
    return PaymentTransaction(
      transactionId: transactionId ?? this.transactionId,
      userId: userId ?? this.userId,
      planTier: planTier ?? this.planTier,
      amount: amount ?? this.amount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
      flutterwaveReference: flutterwaveReference ?? this.flutterwaveReference,
      errorMessage: errorMessage ?? this.errorMessage,
      metadata: metadata ?? this.metadata,
    );
  }
}

/// Model for payment configuration
class PaymentConfig {
  final String flutterwavePublicKey;
  final String appName;
  final String currencyCode; // NGN for Nigeria
  final String merchantEmail;
  final bool enableTestMode;

  PaymentConfig({
    required this.flutterwavePublicKey,
    required this.appName,
    required this.merchantEmail,
    this.currencyCode = 'NGN',
    this.enableTestMode = false,
  });
}

/// Model for bank transfer details
class BankTransferDetails {
  final String bankName;
  final String accountNumber;
  final String accountName;
  final String bankCode;
  final String transferReference;
  final double amount;
  final String description;

  BankTransferDetails({
    required this.bankName,
    required this.accountNumber,
    required this.accountName,
    required this.bankCode,
    required this.transferReference,
    required this.amount,
    required this.description,
  });

  factory BankTransferDetails.fromJson(Map<String, dynamic> json) {
    return BankTransferDetails(
      bankName: json['bankName'] as String,
      accountNumber: json['accountNumber'] as String,
      accountName: json['accountName'] as String,
      bankCode: json['bankCode'] as String,
      transferReference: json['transferReference'] as String,
      amount: (json['amount'] as num).toDouble(),
      description: json['description'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
    'bankName': bankName,
    'accountNumber': accountNumber,
    'accountName': accountName,
    'bankCode': bankCode,
    'transferReference': transferReference,
    'amount': amount,
    'description': description,
  };
}
