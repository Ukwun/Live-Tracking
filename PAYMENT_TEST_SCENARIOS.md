# Payment Integration - Real-World Testing Scenarios

**Version:** 1.0  
**Created:** February 7, 2026  
**Purpose:** Step-by-step real-world payment testing scenarios with expected outcomes

---

## Scenario 1: User Upgrades from Free to Protector Plan via Card

### Prerequisites
- User has free (Guardian) tier active
- User has valid Flutterwave account for test mode
- App is running in test mode

### Steps

**1. Navigate to Pricing Screen**
- User opens app
- Navigates to "Pricing" or "Settings → Upgrade"
- Current tier shows: "Guardian (Free)"

**2. Select Protector Plan**
- User views 3 tiers: Guardian, Protector (₦2,999), SafeGuard
- Clicks "Upgrade" on Protector plan
- Amount shown: ₦2,999/month
- Duration: 1 month

**3. Open Payment Screen**
```
PaymentScreen opened with:
- selectedPlan: PricingTier.protector
- userId: "user-123"
- userEmail: "user@example.com"
- userName: "John Doe"
- userPhone: "+2348012345678"
```

**4. Select Card Payment Method**
- "Card Payment" option selected (Radio button)
- Description shows: "Pay with Visa, Mastercard, Verve"
- "Pay Now" button enabled

**5. Initiate Payment**
- User taps "Pay Now"
- Flutterwave SDK initializes:
  - Public Key: `FLWPUBK_TEST_...`
  - Amount: ₦2,999
  - Currency: NGN
  - Email: user@example.com
  - Name: John Doe
  - Phone: +2348012345678

**6. Flutterwave Payment Flow**
- Flutterwave webview/modal opens
- User selects payment method (Card)
- Enters test card:
  ```
  Card Number: 4111 1111 1111 1111
  Expiry: 09/25
  CVC: 123
  ```
- Clicks "Pay"
- Flutterwave processes (takes ~3-5 seconds)

**7. Payment Result**
```
✅ Success Response:
{
  "status": "success",
  "txRef": "FW_20240207_001234567890",
  "flw_ref": "FLW-XXXXXXXXX-rc",
  "amount": 2999,
  "currency": "NGN"
}
```

**8. Backend Processing**
- PaymentService receives callback
- Saves PaymentTransaction to Firestore:
  ```
  users/user-123/payments/{transactionId}
  {
    "transactionId": "TXN_1707307200",
    "userId": "user-123",
    "planTier": 1,           // protector
    "amount": 2999,
    "paymentMethod": 0,      // card
    "status": 2,             // completed
    "createdAt": "2024-02-07T12:00:00Z",
    "completedAt": "2024-02-07T12:00:05Z",
    "flutterwaveReference": "FW_20240207_001234567890",
    "metadata": {
      "customerName": "John Doe",
      "customerEmail": "user@example.com",
      "customerPhone": "+2348012345678"
    }
  }
  ```

- SubscriptionService upgrades plan:
  ```
  users/user-123
  {
    "currentPlan": "protector",
    "subscriptionStatus": "active",
    "subscriptionStartDate": "2024-02-07T12:00:05Z",
    "subscriptionEndDate": "2024-03-07T12:00:05Z",  // 1 month
    "lastPaymentDate": "2024-02-07T12:00:05Z",
    "lastPaymentAmount": 2999
  }
  ```

**9. Success Dialog**
- ✅ Green checkmark displayed
- Title: "Payment Successful"
- Message: "Your subscription has been upgraded!"
- Transaction ID: Shows reference number
- "Continue" button → Closes dialog & returns to previous screen

**10. Verification**
- User profile shows: "Protector" plan active
- Feature access unlocked:
  - ✅ Real-time location updates
  - ✅ Custom safe zones
  - ✅ Priority support
- Payment history shows transaction

### Expected Firestore State After Success
```
users/user-123/
├── currentPlan: "protector"
├── subscriptionStatus: "active"
├── subscriptionEndDate: 2024-03-07T12:00:05Z
├── lastPaymentDate: 2024-02-07T12:00:05Z
└── payments/
    └── TXN_1707307200
        ├── status: 2 (completed)
        ├── amount: 2999
        ├── planTier: 1 (protector)
        └── flutterwaveReference: "FW_20240207_001234567890"
```

### Success Criteria ✅
- [ ] PaymentScreen rendered correctly
- [ ] Flutterwave SDK opened without error
- [ ] Card payment processed in <5 seconds
- [ ] Transaction saved to Firestore
- [ ] Subscription upgraded in user document
- [ ] Success dialog displayed
- [ ] User can see new plan features immediately
- [ ] Payment appears in payment history

---

## Scenario 2: User Upgrades to SafeGuard via Bank Transfer

### Prerequisites
- User has Protector tier active
- User wants to upgrade to SafeGuard (₦7,999/month)
- Can simulate bank transfer manually

### Steps

**1. Navigate to Payment**
- User views pricing plans
- Sees SafeGuard: ₦7,999/month with premium badge
- Clicks "Upgrade to SafeGuard"
- PaymentScreen opens

**2. Select Bank Transfer**
- "Bank Transfer" option selected
- Description: "Transfer directly from your bank"
- Info box shows: "Manual transfer (verify within 24h)"

**3. Get Transfer Details**
- User taps "Get Bank Details" button
- Bank details dialog appears:
  ```
  Bank Name: Zenith Bank
  Account Name: Steve Finder Payments
  Account Number: 9999999999
  Bank Code: 057
  Amount: ₦7,999.00
  Reference: SF_20240207_TYZ9K
  
  [Copy Account]  [Copy Reference]
  ```

**4. User Initiates Transfer**
- PaymentService creates pending transaction:
  ```
  TransactionStatus: pending
  PaymentMethod: bankTransfer
  Reference: SF_20240207_TYZ9K
  Amount: 7999
  ```

- Dialog shown:
  ```
  ✓ Bank details saved
  
  Next Steps:
  1. Open your bank app
  2. Transfer ₦7,999 to Zenith Bank
  3. Account: 9999999999
  4. Description: USE REFERENCE: SF_20240207_TYZ9K
  
  We'll verify within 24 hours
  [Verify Manually]  [Back]
  ```

**5. Simulate Transfer (Testing)**
- In real scenario: User transfers via bank
- For testing: Manually trigger webhook:
  ```bash
  curl -X POST http://localhost:5001/steve-finder-test/us-central1/verifyBankTransfer \
    -H "Content-Type: application/json" \
    -d '{
      "transferReference": "SF_20240207_TYZ9K",
      "userId": "user-123",
      "amount": 7999,
      "bankCode": "057"
    }'
  ```

**6. Webhook Processing**
- Cloud Function receives webhook
- Validates:
  - ✅ Transaction exists
  - ✅ User owns transaction
  - ✅ Amount matches (7999 == 7999)
  - ✅ Not already verified

- Updates transaction:
  ```
  status: 2 (completed)
  completedAt: 2024-02-07T12:15:30Z
  verifiedAt: 2024-02-07T12:15:30Z
  verificationMethod: "bank_transfer_webhook"
  ```

- Upgrades subscription:
  ```
  currentPlan: "safeguard"
  subscriptionStatus: "active"
  subscriptionEndDate: 2024-03-07T12:15:30Z
  ```

**7. User Notification**
- (Optional) In-app notification:
  ```
  ✅ Payment Verified!
  Your SafeGuard subscription is now active.
  Features unlocked: Geofencing alerts, Priority support
  ```

**8. Verification**
- User profile shows: "SafeGuard" plan
- Payment history shows:
  ```
  SF_20240207_TYZ9K | ₦7,999 | Completed (Bank Transfer)
  ```

### Expected Firebase State
```
users/user-123/
├── currentPlan: "safeguard"
├── subscriptionStatus: "active"
├── subscriptionEndDate: 2024-03-07T12:15:30Z
└── payments/
    ├── TXN_1707307200
    │   ├── status: 2 (completed)
    │   └── paymentMethod: 0 (card)
    └── SF_20240207_TYZ9K
        ├── status: 2 (completed)
        ├── amount: 7999
        ├── paymentMethod: 1 (bankTransfer)
        └── verificationMethod: "bank_transfer_webhook"
```

### Success Criteria ✅
- [ ] Bank transfer dialog displayed correctly
- [ ] Account details shown accurately
- [ ] Transaction created in Firestore with pending status
- [ ] Webhook receives correct request
- [ ] Transaction status updated to completed
- [ ] Subscription upgraded to SafeGuard
- [ ] User profile shows new features
- [ ] Payment history entry created

---

## Scenario 3: Payment Verification & Subscription State

### Setup
- User completed payment 2 days ago
- Subscription ends in 28 days
- User logs in again

### Expected Behavior

**1. App Startup**
- User authenticates
- HomeScreen loads user profile
- Subscription state checked:
  ```dart
  final hasPaidSub = await paymentService.hasActivePaidSubscription(userId);
  // Returns: true
  
  final subscription = await subscriptionService.getUserSubscription(userId);
  // currentTier: "protector"
  // isActive: true
  // isExpired: false
  // expiresIn: 28 days
  ```

**2. Premium Features Enabled**
- Real-time location updates: ✅ Active
- Custom safe zones: ✅ Available
- Priority support: ✅ Enabled
- Pricing screen shows: "Your current plan: Protector"

**3. Payment History**
- User navigates to "Payment History" or "Billing"
- Shows:
  ```
  Recent Payments:
  
  SF_20240207_TYZ9K
  ₦7,999 | Safe Transfer
  Completed - 2024-02-05
  
  TXN_1707307200
  ₦2,999 | Card Payment
  Completed - 2024-02-01
  
  [View Full History]
  ```

**4. Subscription Renewal Reminder** (7 days before expiry)
- Notification: "Your Protector plan expires in 7 days"
- In-app banner: "Renew to maintain premium features"
- Pricing screen updated with "Renew" button

### Success Criteria ✅
- [ ] Subscription state correctly loaded
- [ ] Premium features accessible
- [ ] Payment history displayed
- [ ] Correct renewal date calculated
- [ ] User can renew from any screen

---

## Scenario 4: Payment Error Handling

### Scenario 4.1: Invalid Card

**User Action:**
- Selects Card Payment
- Enters invalid test card: 0000 0000 0000 0002

**Expected Response:**
- Flutterwave returns: `{"status": "error"}`
- PaymentScreen shows error dialog:
  ```
  ❌ Payment Failed
  
  Card validation failed. Please check:
  - Card number is correct
  - Expiry date is valid
  - CVC is correct
  
  [Retry]  [Cancel]
  ```

**Firestore State:**
- No transaction created
- User plan unchanged

---

### Scenario 4.2: Webhook with Missing Fields

**Webhook Request:**
```json
{
  "transferReference": "SF_xxx",
  "userId": "user-123"
  // Missing: amount, bankCode
}
```

**Expected Response:**
```json
{
  "error": "Missing required fields",
  "required": ["transferReference", "userId", "amount", "bankCode"]
}
HTTP: 400 Bad Request
```

**Firestore State:**
- Transaction remains pending
- User NOT notified yet

---

### Scenario 4.3: Amount Mismatch

**Condition:**
- Transfer initiated: ₦2,999
- User sends: ₦2,998 (short by ₦1)

**Webhook Request:**
```json
{
  "transferReference": "SF_xxx",
  "userId": "user-123",
  "amount": 2998,
  "bankCode": "057"
}
```

**Expected Response:**
```json
{
  "error": "Amount mismatch",
  "expected": 2999,
  "received": 2998
}
HTTP: 400 Bad Request
```

**User Action:**
- Manual verification: "Send Missing Amount"
- Or cancel and retry with correct amount

---

### Scenario 4.5: Duplicate Webhook

**Condition:**
- Bank sends webhook twice (network retry)
- First call: Successfully updates transaction
- Second call: Should be idempotent

**Second Request (Identical to first):**
```json
{
  "transferReference": "SF_20240207_TYZ9K",
  "userId": "user-123",
  "amount": 7999,
  "bankCode": "057"
}
```

**Expected Response:**
```json
{
  "success": true,
  "message": "Payment already verified",
  "reference": "SF_20240207_TYZ9K"
}
HTTP: 200 OK
```

**Firestore State:**
- No double-upgrade
- Transaction status unchanged: completed
- Subscription upgraded once

---

## Scenario 5: Payment Statistics & Analytics

### Setup
- User made 3 payments over 3 months
- 2 successful, 1 failed

### Payment History
```
1. SF_JAN2024: ₦2,999 (Card) - Completed
2. SF_FEB2024: ₦7,999 (Bank Transfer) - Completed
3. SF_MAR2024: ₦2,999 (Card) - Failed
```

### Statistics Query
```dart
final stats = await paymentService.getPaymentStats(userId);

// Result:
{
  'totalSpent': 10998,              // 2999 + 7999
  'totalTransactions': 3,           // 3 attempts
  'successfulPayments': 2,          // Completed
  'failedPayments': 1,              // Failed
  'averageTransaction': 5499,       // 10998 / 2
  'successRate': 66.67,             // 2/3 * 100
  'lastPaymentDate': '2024-03-15'
}
```

### Display in UI
- Dashboard shows: "Lifetime Spent: ₦10,998"
- Success rate badge: "66.67% successful"
- Next payment due: "27 days from now"

---

## Scenario 6: Downgrade & Upgrade Cycle

### Initial State
- User: SafeGuard (₦7,999/month) - Active

### Downgrade
- User clicks: "Downgrade Plan"
- Confirms downgrade to Protector
- Scheduling: Downgrade effective next renewal
- Current plan: SafeGuard (until 2024-03-07)
- Next plan: Protector (from 2024-03-07)
- Next amount: ₦2,999

### Re-Upgrade Before Renewal
- 3 days before renewal, user changes mind
- Clicks: "Upgrade back to SafeGuard"
- PaymentScreen opens for ₦7,999
- User completes payment
- Current plan updated: SafeGuard
- Scheduled downgrade cancelled

### Expected Firestore
```
users/user-123/
├── currentPlan: "safeguard"
├── subscriptionStatus: "active"
├── nextPlan: null
├── subscriptionEndDate: 2024-04-07T...
└── payments/
    └── TXN_20240305_UPGRADE: ₦7,999 (Completed)
```

---

## Test Execution Checklist

### Pre-Testing
- [ ] Firebase emulator running (or use production with test project)
- [ ] App built in test mode
- [ ] Logger enabled for debugging
- [ ] Network requests captured (optional)
- [ ] Test user account created

### Card Payment Test
- [ ] Scenario 1 executed successfully
- [ ] Transaction saved correctly
- [ ] Subscription upgraded
- [ ] Success dialog appears

### Bank Transfer Test
- [ ] Scenario 2 executed successfully
- [ ] Bank details displayed
- [ ] Webhook verified correctly
- [ ] Subscription auto-upgraded

### Error Handling
- [ ] Scenario 4.1: Invalid card handled
- [ ] Scenario 4.2: Missing fields rejected
- [ ] Scenario 4.3: Amount mismatch caught
- [ ] Scenario 4.5: Duplicate requests idempotent

### State Management
- [ ] Scenario 3: Subscription state correct
- [ ] Scenario 5: Statistics calculated
- [ ] Scenario 6: Plan changes work correctly

### Sign-Off
- [ ] All scenarios pass
- [ ] No data corruption
- [ ] Error messages clear
- [ ] Ready for staging deployment

---

**Scenarios v1.0 | Last Updated: Feb 7, 2026**
