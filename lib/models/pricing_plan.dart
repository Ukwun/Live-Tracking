/// Enum for pricing tiers
enum PricingTier {
  guardian, // Free tier
  protector, // Intermediate/Plus tier
  safeguard, // Professional/Premium tier
}

/// Model representing a subscription plan
class PricingPlan {
  final PricingTier tier;
  final String name;
  final String description;
  final double price; // Monthly price in local currency (NGN)
  final List<String> features;
  final int emergencyContactsLimit;
  final int sosCallsPerMonth;
  final int locationUpdateFrequencySec; // Lower = more frequent
  final int locationHistoryDays;
  final bool adFree;
  final bool prioritySupport;
  final bool familyGroups;
  final bool advancedAnalytics;

  PricingPlan({
    required this.tier,
    required this.name,
    required this.description,
    required this.price,
    required this.features,
    required this.emergencyContactsLimit,
    required this.sosCallsPerMonth,
    required this.locationUpdateFrequencySec,
    required this.locationHistoryDays,
    required this.adFree,
    required this.prioritySupport,
    required this.familyGroups,
    required this.advancedAnalytics,
  });

  /// Get the billing period label
  String get billingPeriod =>
      price == 0 ? 'Forever Free' : '₦${price.toStringAsFixed(0)}/month';

  /// Check if unlimited SOS calls
  bool get hasUnlimitedSOS => sosCallsPerMonth == -1;

  /// Check if real-time location updates
  bool get hasRealtimeUpdates => locationUpdateFrequencySec < 30;

  /// Get location update label
  String get locationUpdateLabel {
    if (locationUpdateFrequencySec < 10) return 'Real-time';
    return 'Every ${locationUpdateFrequencySec}s';
  }

  /// Create from JSON
  factory PricingPlan.fromJson(Map<String, dynamic> json) {
    return PricingPlan(
      tier: PricingTier.values[json['tier'] as int],
      name: json['name'] as String,
      description: json['description'] as String,
      price: (json['price'] as num).toDouble(),
      features: List<String>.from(json['features'] as List),
      emergencyContactsLimit: json['emergencyContactsLimit'] as int,
      sosCallsPerMonth: json['sosCallsPerMonth'] as int,
      locationUpdateFrequencySec: json['locationUpdateFrequencySec'] as int,
      locationHistoryDays: json['locationHistoryDays'] as int,
      adFree: json['adFree'] as bool,
      prioritySupport: json['prioritySupport'] as bool,
      familyGroups: json['familyGroups'] as bool,
      advancedAnalytics: json['advancedAnalytics'] as bool,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
    'tier': tier.index,
    'name': name,
    'description': description,
    'price': price,
    'features': features,
    'emergencyContactsLimit': emergencyContactsLimit,
    'sosCallsPerMonth': sosCallsPerMonth,
    'locationUpdateFrequencySec': locationUpdateFrequencySec,
    'locationHistoryDays': locationHistoryDays,
    'adFree': adFree,
    'prioritySupport': prioritySupport,
    'familyGroups': familyGroups,
    'advancedAnalytics': advancedAnalytics,
  };
}

/// Available pricing plans
class PricingPlans {
  static final List<PricingPlan> plans = [
    // Guardian - Free Tier
    PricingPlan(
      tier: PricingTier.guardian,
      name: 'Guardian',
      description: 'Get started safely',
      price: 0,
      features: [
        '1 Emergency Contact',
        '10 SOS Calls per month',
        'Location update every 5 minutes',
        '7-day location history',
        'Basic SOS calling',
        'Standard support',
      ],
      emergencyContactsLimit: 1,
      sosCallsPerMonth: 10,
      locationUpdateFrequencySec: 300, // 5 minutes
      locationHistoryDays: 7,
      adFree: false,
      prioritySupport: false,
      familyGroups: false,
      advancedAnalytics: false,
    ),

    // Protector - Intermediate Tier
    PricingPlan(
      tier: PricingTier.protector,
      name: 'Protector',
      description: 'Enhanced protection',
      price: 2999,
      features: [
        'Up to 5 Emergency Contacts',
        'Unlimited SOS Calls',
        'Location update every 30 seconds',
        '30-day location history',
        'Unlimited call logs',
        'Ad-free experience',
        'Email support',
        'Call history analytics',
      ],
      emergencyContactsLimit: 5,
      sosCallsPerMonth: -1, // Unlimited
      locationUpdateFrequencySec: 30,
      locationHistoryDays: 30,
      adFree: true,
      prioritySupport: false,
      familyGroups: false,
      advancedAnalytics: true,
    ),

    // SafeGuard - Premium Tier
    PricingPlan(
      tier: PricingTier.safeguard,
      name: 'SafeGuard',
      description: 'Ultimate protection',
      price: 7999,
      features: [
        'Unlimited Emergency Contacts',
        'Unlimited SOS Calls',
        'Real-time location updates',
        'Unlimited location history',
        'Family group management',
        'Ad-free experience',
        '24/7 Priority support',
        'Advanced analytics & insights',
        'Trusted contact groups',
        'Custom alerts & notifications',
        'Location heatmaps',
        'Activity reports',
      ],
      emergencyContactsLimit: -1, // Unlimited
      sosCallsPerMonth: -1, // Unlimited
      locationUpdateFrequencySec: 5, // Real-time
      locationHistoryDays: -1, // Unlimited
      adFree: true,
      prioritySupport: true,
      familyGroups: true,
      advancedAnalytics: true,
    ),
  ];

  /// Get plan by tier
  static PricingPlan getPlanByTier(PricingTier tier) {
    return plans.firstWhere((plan) => plan.tier == tier);
  }

  /// Get free tier
  static PricingPlan get free => plans[0];

  /// Get all paid tiers
  static List<PricingPlan> get paidTiers => plans.sublist(1);
}

/// User subscription model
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

  /// Get user's current plan
  PricingPlan get currentPlan => PricingPlans.getPlanByTier(currentTier);

  /// Check if SOS calls available
  bool get sosCallsAvailable {
    final plan = currentPlan;
    if (plan.hasUnlimitedSOS) return true;
    return sosCallsUsedThisMonth < plan.sosCallsPerMonth;
  }

  /// Get remaining SOS calls
  int get remainingSosCalls {
    final plan = currentPlan;
    if (plan.hasUnlimitedSOS) return -1; // Unlimited
    return (plan.sosCallsPerMonth - sosCallsUsedThisMonth).clamp(
      0,
      plan.sosCallsPerMonth,
    );
  }

  /// Check if subscription expired
  bool get isExpired {
    if (subscriptionEndDate == null) return false;
    return DateTime.now().isAfter(subscriptionEndDate!);
  }

  /// Days until subscription ends
  int? get daysUntilExpiry {
    if (subscriptionEndDate == null) return null;
    final difference = subscriptionEndDate!.difference(DateTime.now());
    return difference.inDays > 0 ? difference.inDays : 0;
  }

  /// Create from JSON
  factory UserSubscription.fromJson(Map<String, dynamic> json) {
    return UserSubscription(
      userId: json['userId'] as String,
      currentTier: PricingTier.values[json['currentTier'] as int],
      subscriptionStartDate: json['subscriptionStartDate'] != null
          ? DateTime.parse(json['subscriptionStartDate'] as String)
          : null,
      subscriptionEndDate: json['subscriptionEndDate'] != null
          ? DateTime.parse(json['subscriptionEndDate'] as String)
          : null,
      isActive: json['isActive'] as bool,
      autoRenew: json['autoRenew'] as bool,
      sosCallsUsedThisMonth: json['sosCallsUsedThisMonth'] as int,
      lastSosCallDate: DateTime.parse(json['lastSosCallDate'] as String),
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
    'userId': userId,
    'currentTier': currentTier.index,
    'subscriptionStartDate': subscriptionStartDate?.toIso8601String(),
    'subscriptionEndDate': subscriptionEndDate?.toIso8601String(),
    'isActive': isActive,
    'autoRenew': autoRenew,
    'sosCallsUsedThisMonth': sosCallsUsedThisMonth,
    'lastSosCallDate': lastSosCallDate.toIso8601String(),
  };
}
