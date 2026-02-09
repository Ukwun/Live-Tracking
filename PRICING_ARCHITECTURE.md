# PRICING SYSTEM ARCHITECTURE

## 📊 System Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                     STEVE FINDER APP                           │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │              USER INTERFACE LAYER                        │  │
│  ├──────────────────────────────────────────────────────────┤  │
│  │                                                          │  │
│  │  ┌─────────────────────┐  ┌──────────────────────┐      │  │
│  │  │  PricingScreen      │  │  Dashboard Widget    │      │  │
│  │  │  (pricing_screen.dart)│ │ (shows plan in UI)  │      │  │
│  │  │                     │  │                      │      │  │
│  │  │ • 3 pricing cards   │  │ • Current plan name  │      │  │
│  │  │ • Upgrade buttons   │  │ • Usage bar          │      │  │
│  │  │ • FAQ section       │  │ • Remaining calls    │      │  │
│  │  └─────────────────────┘  └──────────────────────┘      │  │
│  │                                                          │  │
│  │  ┌─────────────────────┐  ┌──────────────────────┐      │  │
│  │  │ Emergency Contacts  │  │  SOS Calling Screen  │      │  │
│  │  │ (check limits)      │  │ (enforce limits)     │      │  │
│  │  └─────────────────────┘  └──────────────────────┘      │  │
│  │                                                          │  │
│  └──────────────────────────────────────────────────────────┘  │
│                               │                                 │
│                               ▼                                 │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │           SERVICE LAYER (Business Logic)                │  │
│  ├──────────────────────────────────────────────────────────┤  │
│  │                                                          │  │
│  │   ┌──────────────────────────────────────────────────┐   │  │
│  │   │  SubscriptionService (subscription_service.dart)  │   │  │
│  │   │  (Singleton pattern)                             │   │  │
│  │   ├──────────────────────────────────────────────────┤   │  │
│  │   │                                                   │   │  │
│  │   │  Methods:                                         │   │  │
│  │   │  • getUserSubscription()  ─────┐                 │   │  │
│  │   │  • canMakeSOSCall()       ────┬┼─── Returns: bool│   │  │
│  │   │  • canAddContact()             │                 │   │  │
│  │   │  • recordSOSCall()       ──────┤                 │   │  │
│  │   │  • upgradePlan()               │                 │   │  │
│  │   │  • downgradePlan()       ──────┤                 │   │  │
│  │   │  • cancelSubscription()        │                 │   │  │
│  │   │  • getUserFeatures()           │                 │   │  │
│  │   │  • getUserSubscriptionStream() │ Returns: Stream │   │  │
│  │   │                                                   │   │  │
│  │   └──────────────────────────────────────────────────┘   │  │
│  │                                                          │  │
│  └──────────────────────────────────────────────────────────┘  │
│                               │                                 │
│                               ▼                                 │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │            MODEL LAYER (Data Structures)               │  │
│  ├──────────────────────────────────────────────────────────┤  │
│  │                                                          │  │
│  │  ┌────────────────────────┐  ┌─────────────────────┐    │  │
│  │  │ PricingPlan            │  │ UserSubscription    │    │  │
│  │  │ (pricing_plan.dart)    │  │ (pricing_plan.dart) │    │  │
│  │  ├────────────────────────┤  ├─────────────────────┤    │  │
│  │  │ • tier                 │  │ • userId            │    │  │
│  │  │ • name                 │  │ • currentTier       │    │  │
│  │  │ • price                │  │ • isActive          │    │  │
│  │  │ • features             │  │ • sosCallsUsed      │    │  │
│  │  │ • contactLimit         │  │ • lastSosCallDate   │    │  │
│  │  │ • sosCallsPerMonth     │  │ • autoRenew         │    │  │
│  │  │ • updateFrequency      │  ├─────────────────────┤    │  │
│  │  │ • historyDays          │  │ Methods:            │    │  │
│  │  │ • adFree               │  │ • sosCallsAvailable │    │  │
│  │  │ • prioritySupport      │  │ • remainingSosCalls │    │  │
│  │  │ • familyGroups         │  │ • isExpired         │    │  │
│  │  │ • advancedAnalytics    │  │ • daysUntilExpiry   │    │  │
│  │  └────────────────────────┘  └─────────────────────┘    │  │
│  │                                                          │  │
│  │  ┌────────────────────────┐                             │  │
│  │  │ PricingPlans           │                             │  │
│  │  │ (Utility class)        │                             │  │
│  │  ├────────────────────────┤                             │  │
│  │  │ Static predefined      │                             │  │
│  │  │ plans:                 │                             │  │
│  │  │ • Guardian (free)      │                             │  │
│  │  │ • Protector (Plus)     │                             │  │
│  │  │ • SafeGuard (Premium)  │                             │  │
│  │  └────────────────────────┘                             │  │
│  │                                                          │  │
│  └──────────────────────────────────────────────────────────┘  │
│                               │                                 │
│                               ▼                                 │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │           FIRESTORE DATABASE LAYER                      │  │
│  ├──────────────────────────────────────────────────────────┤  │
│  │                                                          │  │
│  │  Collection: /users/{userId}/subscription               │  │
│  │                                                          │  │
│  │  Document: current                                      │  │
│  │  {                                                      │  │
│  │    currentTier: 0,          // 0=guardian, 1=protect... │  │
│  │    isActive: true,                                      │  │
│  │    autoRenew: false,                                    │  │
│  │    sosCallsUsedThisMonth: 5,                            │  │
│  │    lastSosCallDate: "2026-02-06T...",                   │  │
│  │    subscriptionStartDate: "2026-02-06T...",             │  │
│  │    subscriptionEndDate: "2026-03-06T..."                │  │
│  │  }                                                      │  │
│  │                                                          │  │
│  └──────────────────────────────────────────────────────────┘  │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🔄 Feature Access Flow

```
User Action
    │
    ▼
┌─────────────────────────────────────┐
│  Check Feature Access               │
│  (e.g., Make SOS Call)              │
└─────────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────────┐
│  Call SubscriptionService method    │
│  canMakeSOSCall(userId)             │
└─────────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────────┐
│  Check user's subscription          │
│  from Firestore                     │
└─────────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────────┐
│  Get user's plan limits from        │
│  PricingPlans.getPlanByTier()       │
└─────────────────────────────────────┘
    │
    ├─── If limit OK ────┐
    │                     ▼
    │         ┌──────────────────────┐
    │         │  Proceed with action │
    │         │  Record usage        │
    │         └──────────────────────┘
    │
    └─── If limit exceeded ──┐
                              ▼
                    ┌──────────────────────┐
                    │ Show upgrade prompt  │
                    │ (→ PricingScreen)    │
                    └──────────────────────┘
```

---

## 🔐 Plan Comparison Matrix

```
╔════════════════════╦═════════════╦═════════════╦════════════════╗
║ Feature            ║ Guardian    ║ Protector   ║ SafeGuard      ║
║                    ║ (Free)      ║ (₦2,999/mo) ║ (₦7,999/mo)    ║
╠════════════════════╬═════════════╬═════════════╬════════════════╣
║ Emergency Contacts ║      1      ║      5      ║   Unlimited    ║
║ SOS Calls/Month    ║     10      ║  Unlimited  ║   Unlimited    ║
║ Location Update    ║   5 min     ║   30 sec    ║   Real-time    ║
║ History Retention  ║   7 days    ║   30 days   ║   Unlimited    ║
║ Call Logs          ║   Last 5    ║    All      ║      All       ║
║ Ad-Free Experience ║     ❌      ║     ✅      ║      ✅        ║
║ Priority Support   ║     ❌      ║     ❌      ║      ✅        ║
║ Family Groups      ║     ❌      ║     ❌      ║      ✅        ║
║ Analytics          ║     ❌      ║     ✅      ║      ✅        ║
╚════════════════════╩═════════════╩═════════════╩════════════════╝
```

---

## 📱 Integration Points in App

```
┌─────────────────────────────────────────────────────────────┐
│                    MAIN APP                                │
└─────────────────────────────────────────────────────────────┘
         │              │              │              │
    Signup│         Dashboard│    Emergency│      SOS Call
         │              │      Contacts │              │
         ▼              ▼              ▼              ▼
    ┌──────┐      ┌──────────┐   ┌──────────┐  ┌─────────┐
    │Init  │      │Display   │   │Check     │  │Check    │
    │Sub   │      │sub info  │   │limits    │  │limits   │
    │      │      │in widget │   │before    │  │before   │
    │      │      │          │   │add       │  │call     │
    └──────┘      └──────────┘   └──────────┘  └─────────┘
         │              │              │              │
         └──────────────┼──────────────┼──────────────┘
                        │              │
                        ▼              ▼
                  ┌────────────────────────────┐
                  │ SubscriptionService        │
                  │ (Manages all operations)   │
                  └────────────────────────────┘
                        │
                        ▼
                  ┌────────────────────────────┐
                  │ Firestore Database         │
                  │ (Stores subscriptions)     │
                  └────────────────────────────┘
```

---

## 🎯 User Journey Map

```
┌─────────────────────────────────────────────────────────────┐
│ NEW USER                                                    │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│ 1. Signs up
│    │
│    ├─► initializeSubscription(userId)
│    │   └─► Created with Guardian (free) tier
│    │
│ 2. Uses free features
│    │
│    ├─► Can add 1 emergency contact
│    ├─► Can make 10 SOS calls/month
│    ├─► Gets 5-minute location updates
│    │
│ 3. Tries to exceed limits
│    │
│    ├─► Tries to add 2nd contact
│    │   └─► Blocked! Show upgrade prompt
│    │
│    ├─► Uses up 10 SOS calls
│    │   └─► Blocked! Show upgrade prompt
│    │
│ 4. Clicks "Upgrade"
│    │
│    ├─► Opens PricingScreen
│    ├─► Reviews Protector plan
│    │
│ 5. Clicks "Upgrade to Protector"
│    │
│    ├─► Confirmation dialog
│    ├─► Payment processing (future)
│    │
│ 6. Upgrade confirmed
│    │
│    ├─► upgradePlan(userId, PricingTier.protector)
│    ├─► Firestore updated
│    ├─► Can now add 5 contacts
│    ├─► Unlimited SOS calls
│    ├─► 30-second location updates
│    │
│ 7. Eventually cancels
│    │
│    ├─► downgradePlan(userId, PricingTier.guardian)
│    └─► Back to free tier
│
└─────────────────────────────────────────────────────────────┘
```

---

## 📊 Data Flow for SOS Call

```
User taps "SOS" button
         │
         ▼
Query SubscriptionService
.canMakeSOSCall(userId)
         │
         ▼
Get UserSubscription
from Firestore
         │
    ┌────┴────┐
    │          │
    ▼          ▼
Guardian?    Paid?
    │          │
    └─┬─────┬──┘
      │     │
      ▼     ▼
  Check    No limit
  count   (unlimited)
    │         │
┌───┴─────────┘
│
├─ count<10: Allow ──┐
│                     │
├─ count=10: Block ──┐│
                     ││
                     ▼▼
                 If allowed:
                 1. Initiate call
                 2. recordSOSCall()
                 3. Update Firestore
                 4. Show confirmation
                 
                 If blocked:
                 1. Show modal
                 2. "Upgrade for unlimited"
                 3. Link to PricingScreen
```

---

## 🗄️ Firestore Schema

```
users/
├── {userId}/
│   ├── name: string
│   ├── email: string
│   ├── phone: string
│   │
│   ├── subscription/
│   │   └── current/
│   │       ├── userId: string
│   │       ├── currentTier: number (0,1,2)
│   │       ├── isActive: boolean
│   │       ├── autoRenew: boolean
│   │       ├── subscriptionStartDate: timestamp
│   │       ├── subscriptionEndDate: timestamp (null for free)
│   │       ├── sosCallsUsedThisMonth: number
│   │       └── lastSosCallDate: timestamp
│   │
│   ├── emergencyContacts/
│   │   ├── {contactId1}
│   │   ├── {contactId2}
│   │   └── {contactId3}
│   │
│   └── sosCallHistory/
│       ├── {callId1}
│       ├── {callId2}
│       └── {callId3}
```

---

## 🔧 Configuration Reference

### Plan Definitions (in PricingPlans)
- Guardian: Free tier with 10 SOS/month limit
- Protector: ₦2,999/month with 5 contacts, unlimited SOS
- SafeGuard: ₦7,999/month unlimited everything

### Location Update Frequencies
- Guardian: 300 seconds (5 minutes)
- Protector: 30 seconds
- SafeGuard: 5 seconds (real-time)

### History Retention
- Guardian: 7 days
- Protector: 30 days
- SafeGuard: Unlimited

All configurable in `lib/models/pricing_plan.dart`.

---

## 🚀 Deployment Checklist

- [ ] Pricing models implemented
- [ ] Subscription service implemented  
- [ ] Pricing UI created
- [ ] Integrated with signup flow
- [ ] SOS call limit enforcement added
- [ ] Emergency contact limit enforcement added
- [ ] Firestore rules updated
- [ ] Tested free tier limitations
- [ ] Tested upgrades and downgrades
- [ ] Added pricing screen to navigation
- [ ] Payment integration ready (future)

---

**Architecture Complete** ✅
