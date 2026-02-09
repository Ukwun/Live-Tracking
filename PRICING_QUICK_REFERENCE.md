# PRICING FEATURE - QUICK REFERENCE

## 📋 What Was Added

### **3 New Files Created**

1. **`lib/models/pricing_plan.dart`** (380 lines)
   - PricingPlan, PricingTier, UserSubscription models
   - Built-in plan definitions

2. **`lib/services/subscription_service.dart`** (240 lines)
   - Singleton service for managing subscriptions
   - Handles plan upgrades/downgrades
   - Tracks SOS call usage
   - Checks feature limits

3. **`lib/screens/pricing_screen.dart`** (420 lines)
   - Beautiful UI with 3 pricing cards
   - Upgrade/downgrade functionality
   - FAQ section
   - Real-time subscription display

---

## 🎨 Three Pricing Plans

```
┌─────────────────┐  ┌──────────────────┐  ┌──────────────────┐
│   GUARDIAN      │  │    PROTECTOR     │  │   SAFEGUARD      │
│    (Free)       │  │ ₦2,999/month     │  │ ₦7,999/month     │
├─────────────────┤  ├──────────────────┤  ├──────────────────┤
│ • 1 Contact     │  │ • 5 Contacts     │  │ • Unlimited      │
│ • 10 SOS/month  │  │ • Unlimited SOS  │  │ • Unlimited SOS  │
│ • Update 5min   │  │ • Update 30sec   │  │ • Real-time      │
│ • 7-day history │  │ • 30-day history │  │ • Unlimited hist │
│ • With Ads      │  │ • Ad-free        │  │ • Ad-free        │
│                 │  │ • Email support  │  │ • 24/7 support   │
│                 │  │                  │  │ • Family groups  │
│                 │  │                  │  │ • Analytics      │
└─────────────────┘  └──────────────────┘  └──────────────────┘
```

---

## 🔌 Quick Integration (5 minutes)

### **1. Initialize Subscription for New Users**

In your signup code (likely in `main.dart`):

```dart
// After Firebase Auth signup
Future<void> _handleSignup(String userId) async {
  // ... existing signup code ...
  
  // Initialize free subscription
  await SubscriptionService().initializeSubscription(userId);
}
```

### **2. Add to Navigation Menu**

In your app drawer:

```dart
import 'screens/pricing_screen.dart';

// In drawer menu:
ListTile(
  leading: Icon(Icons.card_membership),
  title: Text('Plans & Pricing'),
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PricingScreen()),
    );
  },
),
```

### **3. Check Limits Before SOS Call**

In `TwilioCallingService.initiateSOSCall()`:

```dart
// Before making the call
final subscriptionService = SubscriptionService();
final canCall = await subscriptionService.canMakeSOSCall(userId);

if (!canCall) {
  Logger.warn('SOS calls limit reached');
  // Show upgrade dialog
  _showUpgradePrompt(context, userId);
  return;
}

// Make the SOS call
// ... existing code ...

// Record the usage
await subscriptionService.recordSOSCall(userId);
```

### **4. Check Emergency Contact Limit**

Before adding a contact:

```dart
final canAdd = await SubscriptionService()
    .canAddEmergencyContact(userId);

if (!canAdd) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Upgrade to add more contacts')),
  );
  return;
}

// Add contact...
```

---

## 💻 Key Methods to Use

### **Get user's subscription**
```dart
final subscription = await SubscriptionService()
    .getUserSubscription(userId);
    
print(subscription.currentPlan.name); // "Guardian"
print(subscription.remainingSosCalls); // 5
```

### **Check if user can perform action**
```dart
// Can make SOS call?
bool canCall = await SubscriptionService()
    .canMakeSOSCall(userId);

// Can add more contacts?
bool canAdd = await SubscriptionService()
    .canAddEmergencyContact(userId);
```

### **Upgrade plan**
```dart
bool success = await SubscriptionService()
    .upgradePlan(userId, PricingTier.protector);
    
if (success) {
  print('Upgraded to Protector plan!');
}
```

### **Get all user's features**
```dart
final features = await SubscriptionService()
    .getUserFeatures(userId);

print(features['emergencyContactsLimit']); // 5
print(features['sosCallsRemaining']); // -1 (unlimited)
print(features['hasFamilyGroups']); // true
```

### **Watch subscription in real-time**
```dart
StreamBuilder<UserSubscription?>(
  stream: SubscriptionService()
      .getUserSubscriptionStream(userId),
  builder: (context, snapshot) {
    if (snapshot.hasData) {
      final subscription = snapshot.data;
      return Text('Plan: ${subscription?.currentPlan.name}');
    }
    return CircularProgressIndicator();
  },
)
```

---

## 🎯 Feature Limits by Plan

| Feature | Guardian | Protector | SafeGuard |
|---------|----------|-----------|-----------|
| **Emergency Contacts** | 1 | 5 | ∞ |
| **SOS Calls/Month** | 10 | ∞ | ∞ |
| **Location Update Speed** | Every 5 min | Every 30 sec | Real-time |
| **Location History** | 7 days | 30 days | ∞ |
| **Ad-Free** | ❌ | ✅ | ✅ |
| **Priority Support** | ❌ | ❌ | ✅ |
| **Family Groups** | ❌ | ❌ | ✅ |
| **Analytics** | ❌ | ✅ | ✅ |

---

## 🔑 Important Code Snippets

### **Show upgrade prompt when limit reached**

```dart
void _showUpgradePrompt(BuildContext context, String userId) {
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Upgrade to continue'),
      content: const Text(
        'You\'ve reached your SOS call limit. '
        'Upgrade to Protector for unlimited calls.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Maybe later'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PricingScreen(),
              ),
            );
          },
          child: const Text('Upgrade Now'),
        ),
      ],
    ),
  );
}
```

### **Display remaining SOS calls**

```dart
FutureBuilder<UserSubscription>(
  future: SubscriptionService().getUserSubscription(userId),
  builder: (context, snapshot) {
    if (snapshot.hasData) {
      final subscription = snapshot.data!;
      if (subscription.currentPlan.hasUnlimitedSOS) {
        return const Text('Unlimited SOS calls');
      }
      return Text(
        '${subscription.remainingSosCalls} SOS calls remaining',
        style: TextStyle(
          color: subscription.remainingSosCalls < 3 
            ? Colors.red 
            : Colors.black,
        ),
      );
    }
    return const CircularProgressIndicator();
  },
)
```

### **Display current plan in UI**

```dart
StreamBuilder<UserSubscription?>(
  stream: SubscriptionService()
      .getUserSubscriptionStream(userId),
  builder: (context, snapshot) {
    final subscription = snapshot.data;
    if (subscription == null) return SizedBox.shrink();
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Plan: ${subscription.currentPlan.name}',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
  },
)
```

---

## 📊 Firestore Collection Structure

Your Firestore will have this structure for subscriptions:

```
users/
└── {userId}/
    └── subscription/
        └── current: {
              userId: "user123",
              currentTier: 0,  // 0=guardian, 1=protector, 2=safeguard
              subscriptionStartDate: "2026-02-06T...",
              subscriptionEndDate: null,  // null for free tier
              isActive: true,
              autoRenew: false,  // true for paid plans
              sosCallsUsedThisMonth: 3,
              lastSosCallDate: "2026-02-06T12:30:00Z"
            }
```

---

## ✅ Implementation Checklist

- [ ] Import `SubscriptionService` in main.dart
- [ ] Call `initializeSubscription(userId)` on signup
- [ ] Add `PricingScreen` to navigation menu
- [ ] Add limit checks before SOS call
- [ ] Add limit checks before adding contacts
- [ ] Add Firestore rules for subscription collection
- [ ] Test free tier limitations
- [ ] Test upgrade functionality
- [ ] Test downgrade functionality
- [ ] Display remaining usage in UI
- [ ] Show upgrade prompts when limits hit

---

## 🎨 Customization Options

### Change plan names:
```dart
// In PricingPlans class
name: 'My Custom Name'  // Change any plan name
```

### Change prices:
```dart
price: 3999  // Change in Naira
```

### Change features:
```dart
features: [
  'Your custom feature 1',
  'Your custom feature 2',
  // Add as many as needed
]
```

### Change plan colors in UI:
```dart
// In PricingCard._getPlanColor()
case PricingTier.guardian:
  return Colors.blue;  // Change this color
```

---

## 📖 Documentation Files

- **`PRICING_FEATURE_GUIDE.md`** - Complete integration guide with examples
- Quick checklist above - For quick reference
- Code comments in each file - For detailed explanations

---

## 🚀 Next Steps

1. **Update main.dart** - Add imports and initialize subscriptions
2. **Test with real user** - Sign up and verify subscription created
3. **Add to navigation** - Add Pricing Screen to drawer/menu
4. **Test purchasing flow** - Upgrade/downgrade to test Firestore updates
5. **Add payment integration** - (Optional) Integrate Paystack/Flutterwave

---

## ⚡ Common Issues & Solutions

### Issue: Subscription not showing
**Solution**: Make sure you called `initializeSubscription()` after signup

### Issue: Upgrade button not working
**Solution**: Verify Firestore collection path matches: `users/{userId}/subscription/current`

### Issue: SOS call limit not enforcing
**Solution**: Make sure you're calling `canMakeSOSCall()` before initiating call

### Issue: Features locked when they shouldn't be
**Solution**: Use `getUserFeatures()` instead of checking plan directly (handles expiration)

---

**Ready to integrate!** 🎉

Start with the **Integration Steps** section above and follow the checklist.
