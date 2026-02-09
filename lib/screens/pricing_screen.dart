import 'package:flutter/material.dart';
import '../models/pricing_plan.dart';
import '../services/subscription_service.dart';
import '../services/logger_service.dart';

class PricingScreen extends StatefulWidget {
  const PricingScreen({super.key});

  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  late SubscriptionService _subscriptionService;
  late String _userId;
  UserSubscription? _currentSubscription;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _subscriptionService = SubscriptionService();
    _loadSubscription();
  }

  Future<void> _loadSubscription() async {
    // Get userId from your auth service
    // This is a placeholder - replace with actual user ID from FirebaseAuth
    _userId = 'current_user_id'; // TODO: Get from FirebaseAuth

    try {
      final subscription = await _subscriptionService.getUserSubscription(
        _userId,
      );
      setState(() {
        _currentSubscription = subscription;
        _isLoading = false;
      });
    } catch (e) {
      Logger.error('Error loading subscription', e);
      setState(() => _isLoading = false);
    }
  }

  Future<void> _upgradePlan(PricingTier newTier) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Upgrade'),
        content: Text(
          'Upgrade to ${PricingPlans.getPlanByTier(newTier).name} for ₦${PricingPlans.getPlanByTier(newTier).price.toStringAsFixed(0)}/month?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final success = await _subscriptionService.upgradePlan(
                _userId,
                newTier,
              );
              if (success) {
                await _loadSubscription();
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(
                      content: Text('Plan upgraded successfully!'),
                    ),
                  );
                }
              }
            },
            child: const Text('Upgrade'),
          ),
        ],
      ),
    );
  }

  Future<void> _downgradePlan(PricingTier newTier) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Downgrade'),
        content: Text(
          'Downgrade to ${PricingPlans.getPlanByTier(newTier).name}? Premium features will be disabled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final success = await _subscriptionService.downgradePlan(
                _userId,
                newTier,
              );
              if (success) {
                await _loadSubscription();
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(
                      content: Text('Plan downgraded successfully!'),
                    ),
                  );
                }
              }
            },
            child: const Text('Downgrade'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pricing Plans'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              color: Colors.white,
              child: Column(
                children: [
                  const Text(
                    'Choose Your Safety Plan',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Select the plan that best fits your safety needs',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 20),
                  if (_currentSubscription != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: Colors.blue[700]),
                          const SizedBox(width: 12),
                          Text(
                            'Current Plan: ${_currentSubscription!.currentPlan.name}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.blue[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            // Pricing cards
            Padding(
              padding: const EdgeInsets.all(16),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: PricingPlans.plans.length,
                separatorBuilder: (_, __) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final plan = PricingPlans.plans[index];
                  final isCurrentPlan =
                      _currentSubscription?.currentTier == plan.tier;

                  return PricingCard(
                    plan: plan,
                    isCurrentPlan: isCurrentPlan,
                    onUpgrade: () => _upgradePlan(plan.tier),
                    onDowngrade: () => _downgradePlan(plan.tier),
                    currentTier: _currentSubscription?.currentTier,
                  );
                },
              ),
            ),
            // FAQ Section
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Frequently Asked Questions',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  _buildFAQItem(
                    'Can I change plans anytime?',
                    'Yes! You can upgrade or downgrade your plan at any time. Changes take effect immediately.',
                  ),
                  _buildFAQItem(
                    'What happens if I exceed my SOS call limit?',
                    'Upgrade to a higher plan for unlimited calls, or wait for the monthly reset.',
                  ),
                  _buildFAQItem(
                    'Can I cancel my subscription?',
                    'Yes, you can cancel anytime and revert to Guardian (free) tier, or contact support.',
                  ),
                  _buildFAQItem(
                    'Is my data secure?',
                    'Absolutely. All data is encrypted and stored securely. See our Privacy Policy for details.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildFAQItem(String question, String answer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        title: Text(
          question,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              answer,
              style: TextStyle(color: Colors.grey[700], height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Individual pricing card widget
class PricingCard extends StatelessWidget {
  final PricingPlan plan;
  final bool isCurrentPlan;
  final VoidCallback onUpgrade;
  final VoidCallback onDowngrade;
  final PricingTier? currentTier;

  const PricingCard({
    super.key,
    required this.plan,
    required this.isCurrentPlan,
    required this.onUpgrade,
    required this.onDowngrade,
    required this.currentTier,
  });

  bool get isUpgrade =>
      currentTier != null && currentTier!.index < plan.tier.index;
  bool get isDowngrade =>
      currentTier != null && currentTier!.index > plan.tier.index;

  @override
  Widget build(BuildContext context) {
    final color = _getPlanColor();

    return Container(
      decoration: BoxDecoration(
        border: isCurrentPlan
            ? Border.all(color: color, width: 2)
            : Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(16),
        color: isCurrentPlan ? color.withValues(alpha: 0.05) : Colors.white,
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      plan.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    if (isCurrentPlan)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Current',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  plan.description,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          // Price
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                if (plan.price == 0)
                  const Text(
                    'FREE',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  )
                else
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '₦${plan.price.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                        TextSpan(
                          text: '/month',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          // Features list
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: plan.features.map((feature) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, color: color, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          feature,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          // Action button
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isCurrentPlan
                    ? null
                    : (isUpgrade ? onUpgrade : onDowngrade),
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  disabledBackgroundColor: Colors.grey[300],
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  isCurrentPlan
                      ? 'Current Plan'
                      : (isUpgrade ? 'Upgrade' : 'Downgrade'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getPlanColor() {
    switch (plan.tier) {
      case PricingTier.guardian:
        return Colors.blue;
      case PricingTier.protector:
        return Colors.orange;
      case PricingTier.safeguard:
        return Colors.red;
    }
  }
}
