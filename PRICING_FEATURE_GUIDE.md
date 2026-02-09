# PRICING PLANS FEATURE - IMPLEMENTATION GUIDE

**Date**: February 6, 2026  
**Status**: READY FOR INTEGRATION  
**Component**: Subscription & Pricing System  

---

## 📋 Overview

The Steve Finder app now has a **three-tier pricing model** designed specifically for an emergency SOS and location tracking application.

### **Pricing Tiers**

| Tier | Name | Price | Target User |
|------|------|-------|------------|
| **Free** | Guardian | ₦0 | Individual just getting started |
| **Plus** | Protector | ₦2,999/month | Small families, casual users |
| **Premium** | SafeGuard | ₦7,999/month | Large families, power users |

---

## 🎯 Feature Breakdown

### **Guardian (Free Tier)**
✅ What users get:
- 1 emergency contact
- 10 SOS calls per month
- Location update every 5 minutes
- 7-day location history
- Basic call logs
- Standard email support

❌ Limitations:
- Limited SOS calls (10/month)
- Slow location updates
- Short history retention
- Ads shown in app

**Best for**: Individual trying the app

---

### **Protector (Plus Tier - ₦2,999/month)**
✅ Enhanced features:
- Up to 5 emergency contacts
- Unlimited SOS calls
- Location update every 30 seconds
- 30-day location history
- Full call history with analytics
- Ad-free experience
- Email support

❌ No family groups yet

**Best for**: Small families, regular users

---

### **SafeGuard (Premium Tier - ₦7,999/month)**
✅ Ultimate features:
- Unlimited emergency contacts
- Unlimited SOS calls
- Real-time location updates (instant)
- Unlimited location history
- Family group management
- Trusted contact groups
- Ad-free experience
- 24/7 priority support
- Advanced analytics & heatmaps
- Activity reports

**Best for**: Large families, business users, power users

---

## 📁 Files Created

### **1. Models**
**File**: `lib/models/pricing_plan.dart`

Contains:
- `PricingTier` enum (guardian, protector, safeguard)
- `PricingPlan` class (plan details, features, limits)
- `PricingPlans` utility class (predefined plans)
- `UserSubscription` class (user's current plan & usage)

```dart
// Example usage:
final plan = PricingPlans.free; // Get free tier
final protectorPlan = PricingPlans.getPlanByTier(PricingTier.protector);
final sosCallsAvailable = subscription.sosCallsAvailable;
```

---

### **2. Services**
**File**: `lib/services/subscription_service.dart`

Singleton service for managing subscriptions:

**Key Methods**:
- `getUserSubscription(userId)` - Get user's current plan
- `canAddEmergencyContact(userId)` - Check limits
- `canMakeSOSCall(userId)` - Check SOS call availability
- `recordSOSCall(userId)` - Track SOS usage
- `upgradePlan(userId, tier)` - Upgrade to paid plan
- `downgradePlan(userId, tier)` - Downgrade to lower tier
- `getUserFeatures(userId)` - Get available features
- `getUserSubscriptionStream(userId)` - Real-time subscription updates

```dart
// Example usage:
final subscriptionService = SubscriptionService();
final subscription = await subscriptionService.getUserSubscription(userId);
final canCall = await subscriptionService.canMakeSOSCall(userId);
if (canCall) {
  // Make SOS call
  await subscriptionService.recordSOSCall(userId);
}
```

---

### **3. UI**
**File**: `lib/screens/pricing_screen.dart`

Complete pricing screen with:
- Three pricing cards with colors
- Feature lists for each plan
- Upgrade/downgrade buttons
- Current plan indicator
- FAQ section
- Beautiful Material Design

---

## 🔧 Integration Steps

### **Step 1: Initialize Subscription for New Users**

In your auth/signup code (update `main.dart`):

```dart
// After successful signup
await SubscriptionService().initializeSubscription(userId);
```

### **Step 2: Add Pricing Screen to Navigation**

In your `main.dart` or drawer menu:

```dart
// Add to drawer or navigation
ListTile(
  leading: Icon(Icons.card_membership),
  title: Text('Pricing Plans'),
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PricingScreen()),
    );
  },
),
```

### **Step 3: Check Limits Before SOS Call**

In `TwilioCallingService`, before making call:

```dart
final subscriptionService = SubscriptionService();
final canCall = await subscriptionService.canMakeSOSCall(userId);

if (!canCall) {
  // Show upgrade prompt
  _showUpgradeDialog(context);
  return false;
}

// Make the SOS call
await initiateSOSCall(...);

// Record usage
await subscriptionService.recordSOSCall(userId);
```

### **Step 4: Check Emergency Contact Limit**

When adding a new emergency contact:

```dart
final canAdd = await subscriptionService.canAddEmergencyContact(userId);

if (!canAdd) {
  // Show error: upgrade to add more contacts
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Upgrade to add more contacts')),
  );
  return;
}

// Add the contact
```

### **Step 5: Update Firestore Rules**

Add to your Firestore rules for subscription collection:

```firestore
// User subscriptions
match /users/{userId}/subscription/{document=**} {
  allow read, write: if request.auth.uid == userId;
}
```

---

## 💾 Firestore Structure

Each user has a subscription sub-collection:

```
users/
├── {userId}/
│   ├── subscription/
│   │   └── current: {
│   │       currentTier: 0,           // 0=guardian, 1=protector, 2=safeguard
│   │       subscriptionStartDate: "2026-02-06T...",
│   │       subscriptionEndDate: "2026-03-06T...",
│   │       isActive: true,
│   │       autoRenew: true,
│   │       sosCallsUsedThisMonth: 5,
│   │       lastSosCallDate: "2026-02-06T12:30:00Z"
│   │     }
│   ├── emergencyContacts/
│   └── sosCallHistory/
```

---

## 📊 Feature Access Control

### **Check if user has feature**

```dart
final subscription = await subscriptionService.getUserSubscription(userId);
final plan = subscription.currentPlan;

// Check specific features
if (plan.familyGroups) {
  // Show family group UI
}

if (plan.advancedAnalytics) {
  // Show analytics dashboard
}
```

### **Get user features summary**

```dart
final features = await subscriptionService.getUserFeatures(userId);
print(features['emergencyContactsLimit']); // 5
print(features['sosCallsRemaining']);     // 5 (or -1 for unlimited)
print(features['hasFamilyGroups']);       // true/false
```

---

## 💳 Payment Integration (Optional)

For real payments, integrate with **Paystack** or **Flutterwave**:

```dart
// Example: After successful payment
await subscriptionService.upgradePlan(userId, PricingTier.protector);

// Update user's subscription in Firestore
// Note: Implement payment verification webhook
```

---

## 🎨 UI Placement Ideas

### **Option 1: Hamburger Menu**
```
Drawer
├── Dashboard
├── Contacts
├── Location History
├── 💳 Plans & Pricing  ← Here
└── Settings
```

### **Option 2: Settings Tab**
```
Settings
├── Profile
├── Notifications
├── Privacy
├── 💳 Upgrade Plan   ← Here
└── Help & Support
```

### **Option 3: Quick Access Button**
- Add FAB (Floating Action Button) showing current plan
- Tap to open pricing screen

### **Option 4: In-App Prompts**
When user hits limit, show modal:
```
"You've used 10/10 SOS calls this month. 
 Upgrade to Protector for unlimited calls."
```

---

## 📱 User Experience Flow

```
1. New User Signs Up
   ↓
2. Assigned Guardian (Free) tier automatically
   ↓
3. Can use limited features
   ↓
4. Hits limit (e.g., 10 SOS calls used)
   ↓
5. Sees "Upgrade" prompt
   ↓
6. Clicks "Upgrade to Protector"
   ↓
7. Views pricing screen
   ↓
8. Chooses plan
   ↓
9. Completes payment (Paystack/Flutterwave)
   ↓
10. Subscription activated immediately
    ↓
11. Full features unlocked
    ↓
12. Can manage subscription in Settings
```

---

## 🔔 Subscription Alerts

### **SOS Calls Approaching Limit**
When user has 2 SOS calls left:
```
"You have 2 SOS calls remaining this month. 
 Upgrade to Protector for unlimited calls."
```

### **Subscription Expiring**
3 days before expiration:
```
"Your Protector plan expires in 3 days. 
 Renew now to continue premium features."
```

### **Feature Locked**
When trying to add 2nd contact on Guardian:
```
"Guardian plan allows only 1 emergency contact. 
 Upgrade to Protector (₦2,999/month) for 5 contacts."
```

---

## 🧪 Testing Checklist

- [ ] Free tier user created successfully
- [ ] User can view pricing screen
- [ ] Upgrade button works
- [ ] Downgrade button works
- [ ] SOS call limit enforced (Guardian)
- [ ] Emergency contact limit enforced
- [ ] Location update frequency varies by plan
- [ ] Firestore subscription data updates correctly
- [ ] Feature flags work properly
- [ ] Upgrade prompts show at right time

---

## 📊 Analytics to Track

In your analytics service, track:
- `plan_upgraded` - When user upgrades
- `plan_downgraded` - When user downgrades
- `subscription_cancelled` - When user cancels
- `sos_call_limit_hit` - When user hits SOS limit
- `upgrade_prompt_shown` - Track upgrade conversion
- `feature_accessed` - Which paid features are used

---

## 🚀 Future Enhancements

1. **Payment Integration**
   - Paystack for card payments
   - Flutterwave for multiple options
   - Mobile money support

2. **Family Plans**
   - Multiple family members on one subscription
   - Shared location tracking
   - Group SOS alerts

3. **Business Plans**
   - Team management
   - Bulk user management
   - API access
   - Custom billing

4. **Analytics Dashboard**
   - Usage statistics
   - Cost breakdown
   - Usage predictions

5. **Promo Codes**
   - Discount codes
   - Free trial period
   - Seasonal promotions

---

## 📞 Support

For questions about pricing integration:
- Check subscription_service.dart for all available methods
- Review pricing_plan.dart for feature definitions
- See pricing_screen.dart for UI customization

---

**Implementation Complete** ✅  
Ready to integrate into main.dart and start using!
