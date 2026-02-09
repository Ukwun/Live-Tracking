# Payment Integration - End-to-End Testing Guide

**Created:** February 7, 2026
**Purpose:** Complete guide for testing Flutterwave payment integration and bank transfer workflows

## Table of Contents
1. [Environment Setup](#environment-setup)
2. [Unit Tests](#unit-tests)
3. [Integration Tests](#integration-tests)
4. [Card Payment Testing](#card-payment-testing)
5. [Bank Transfer Testing](#bank-transfer-testing)
6. [Webhook Testing](#webhook-testing)
7. [Troubleshooting](#troubleshooting)

---

## Environment Setup

### Prerequisites
- Flutter SDK 3.0+
- Firebase CLI
- Flutterwave account (test mode)
- Postman or curl for webhook testing
- Python 3.8+ (optional, for webhook simulator)

### Test Environment Variables

Create `.env.test` file in project root:

```bash
# Flutterwave Test Credentials
FLUTTERWAVE_PUBLIC_KEY=FLWPUBK_TEST-xxxxxxxxxxxxxxxxxxxxx-X
FLUTTERWAVE_SECRET_KEY=xxxxxxxxxxxxxx

# Firebase Test Project
FIREBASE_PROJECT_ID=steve-finder-test
FIREBASE_API_KEY=xxxxxxxxxxxxxx

# Bank Webhook Settings
BANK_WEBHOOK_SECRET=your-secret-key-for-hmac
BANK_WEBHOOK_URL=http://localhost:5001/steve-finder-test/us-central1/verifyBankTransfer

# Test User Credentials
TEST_USER_EMAIL=test@stevefinder.com
TEST_USER_PHONE=+2348000000000
```

### Setup Steps

1. **Install Flutter Dependencies**
   ```bash
   cd c:\DEV.2\Steve_Finder
   flutter pub get
   ```

2. **Initialize Firebase Emulator (Optional but Recommended)**
   ```bash
   firebase init emulator
   firebase emulators:start
   ```

3. **Deploy Cloud Functions to Test Environment**
   ```bash
   cd functions
   npm install
   firebase deploy --only functions
   ```

---

## Unit Tests

### Running Unit Tests

```bash
flutter test test/payment_test_helper.dart
```

### Test Coverage

The `payment_test_helper.dart` file includes tests for:

- ✅ PaymentTransaction serialization/deserialization
- ✅ BankTransferDetails model validation
- ✅ PaymentStatus enum transitions
- ✅ PaymentMethod enum values
- ✅ PricingTier enum mapping
- ✅ PaymentConfig initialization

### Example Test Output
```
✓ PaymentTransaction Serialization
✓ BankTransferDetails Model
✓ PaymentStatus Transitions
✓ PaymentMethod Enum
✓ PricingTier Enum
✓ PaymentConfig Model

All tests passed! (6/6)
```

---

## Integration Tests

### Test Scenarios

#### Scenario 1: Card Payment Success Flow
**Objective:** Verify complete card payment and subscription upgrade

**Steps:**
1. User navigates to PricingScreen
2. Selects "Protector" plan (₦2,999/month)
3. Clicks "Upgrade" → Opens PaymentScreen
4. Selects "Card Payment"
5. Enters test card details
6. Flutterwave SDK processes payment
7. Transaction saved to Firestore
8. Subscription upgraded
9. User sees success dialog

**Expected Results:**
- ✅ Transaction created with status "completed"
- ✅ User subscription updated to "protector"
- ✅ Success dialog shows transaction ID
- ✅ Entry in user's payment history

**Test Code:**
```dart
testWidgets('Card Payment Success Flow', (WidgetTester tester) async {
  // Build the payment screen
  await tester.pumpWidget(
    MaterialApp(
      home: PaymentScreen(
        selectedPlan: PricingTier.protector,
        userId: testUserId,
        userEmail: testUserEmail,
        userName: 'Test User',
        userPhone: testUserPhone,
      ),
    ),
  );

  // Select card payment
  await tester.tap(find.byType(RadioMenuButton).first);
  await tester.pumpAndSettle();

  // Verify pay button is enabled
  expect(find.byType(ElevatedButton), findsOneWidget);
});
```

#### Scenario 2: Bank Transfer Success Flow
**Objective:** Verify bank transfer initiation and verification

**Steps:**
1. User selects "SafeGuard" plan (₦7,999/month)
2. Clicks "Upgrade" → Opens PaymentScreen
3. Selects "Bank Transfer"
4. Clicks "Get Transfer Details"
5. Dialog shows Zenith Bank account
6. User copies account number & reference
7. User transfers money manually
8. Webhook receives transfer notification
9. Subscription upgraded automatically

**Expected Results:**
- ✅ Bank details displayed correctly
- ✅ Transaction status changes from pending to completed
- ✅ User subscription auto-upgrades
- ✅ Payment history shows bank transfer

**Test Code:**
```dart
testWidgets('Bank Transfer Initiation', (WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: PaymentScreen(
        selectedPlan: PricingTier.safeguard,
        userId: testUserId,
        userEmail: testUserEmail,
        userName: 'Test User',
        userPhone: testUserPhone,
      ),
    ),
  );

  // Select bank transfer
  await tester.tap(find.byType(RadioMenuButton).at(1));
  await tester.pumpAndSettle();

  // Initiate transfer
  await tester.tap(find.byType(ElevatedButton));
  await tester.pumpAndSettle();

  // Verify dialog appears
  expect(find.byType(AlertDialog), findsOneWidget);
});
```

---

## Card Payment Testing

### Test Card Numbers (Flutterwave)

| Card Number | Expiry | CVC | Status |
|------------|--------|-----|--------|
| 4111111111111111 | 09/25 | 123 | ✅ Success |
| 5425233010103415 | 09/25 | 123 | ✅ Success |
| 3782822463100005 | 09/25 | 123 | ✅ Success |
| 6011000990139424 | 09/25 | 123 | ✅ Success |
| 0000000000000002 | 09/25 | 123 | ❌ Failed |

### Manual Card Payment Test

1. **Launch App in Test Mode**
   ```bash
   flutter run --dart-define=FLUTTERWAVE_PUBLIC_KEY=FLWPUBK_TEST_xxxxx
   ```

2. **Navigate to Pricing**
   - Tap "Upgrade" on any plan
   - Select "Card Payment"
   - Tap "Pay Now"

3. **Flutterwave WebView Opens**
   - Enter test card: 4111 1111 1111 1111
   - Expiry: 09/25
   - CVC: 123
   - Tap "Pay"

4. **Verify Success**
   - Check success dialog with transaction ID
   - Verify Firestore: `users/{userId}/payments/{txn}`
   - Check subscription upgrade in user profile

### Debugging Card Payments

**Issue:** Payment SDK not initializing
```dart
// Check in PaymentService initialization
Logger.info('PaymentService.getPublicKey: ${_paymentConfig.flutterwavePublicKey}');
```

**Issue:** ChargeCard returns null
```dart
// Add logging in payment_screen.dart
Logger.info('Response from Flutterwave: $response');
Logger.info('Response status: ${response?.status}');

// Verify test mode is enabled
_paymentConfig.enableTestMode // Should be true for testing
```

**Issue:** Transaction not saving to Firestore
```bash
# Check Firestore rules in firebase.rules
# Ensure user has write permission:
allow write: if request.auth.uid == resource.data.userId;
```

---

## Bank Transfer Testing

### Test Budget Account

**Account Details:**
- Bank: Zenith Bank (Preferred for testing)
- Account Number: 9999999999 (Test account)
- Account Name: Steve Finder Test
- Bank Code: 057

### Manual Bank Transfer Test

1. **Initiate Transfer via App**
   - Navigate to Pricing → Select plan
   - Choose "Bank Transfer"
   - Dialog shows: Zenith Bank, Account, Reference

2. **Record Transfer Proof**
   - Screenshot account details
   - Use reference: `SF_20240207_001` format
   - Amount: Exact as shown (₦2,999 or ₦7,999)

3. **Simulate Bank Notification (Development)**
   - Option A: Call webhook manually
   - Option B: Deploy to production and use real transfer
   - Option C: Use Flutterwave Bank Transfer API

4. **Trigger Webhook**
   ```bash
   # Option 1: Local Firebase Emulator
   curl -X POST http://localhost:5001/steve-finder-test/us-central1/verifyBankTransfer \
     -H "Content-Type: application/json" \
     -d '{
       "transferReference": "SF_20240207_001",
       "userId": "test-user-123",
       "amount": 2999,
       "bankCode": "057"
     }'

   # Option 2: Deployed Function
   curl -X POST https://us-central1-steve-finder-test.cloudfunctions.net/verifyBankTransfer \
     -H "Content-Type: application/json" \
     -d '{
       "transferReference": "SF_20240207_001",
       "userId": "test-user-123",
       "amount": 2999,
       "bankCode": "057"
     }'
   ```

5. **Verify Success**
   - Check app: Notification shows subscription active
   - Verify Firestore: Transaction status = "completed"
   - Check payment history in app

### Debugging Bank Transfers

**Issue:** Transfer details not showing
```dart
// Check initiateBankTransfer in payment_service.dart
Logger.info('Bank transfer initiated: $details');
// Verify BankTransferDetails JSON serialization
```

**Issue:** Webhook not triggering
```bash
# Check Cloud Functions logs
firebase functions:log

# Look for errors like:
# - Missing required fields
# - Payment not found
# - Amount mismatch
```

**Issue:** Manual verification not working
```bash
# Ensure user has valid Firebase token
# Include Authorization header:
curl -X POST http://localhost/manuallyVerifyBankTransfer \
  -H "Authorization: Bearer <FIREBASE_ID_TOKEN>" \
  -d '{"transferReference": "SF_..."}'
```

---

## Webhook Testing

### Webhook URL Structure

**Development (Local):**
```
http://localhost:5001/steve-finder-test/us-central1/verifyBankTransfer
```

**Staging:**
```
https://us-central1-steve-finder-staging.cloudfunctions.net/verifyBankTransfer
```

**Production:**
```
https://us-central1-steve-finder-api.cloudfunctions.net/verifyBankTransfer
```

### Webhook Payload Format

```json
{
  "transferReference": "SF_20240207_001",
  "userId": "user-123",
  "amount": 2999.0,
  "bankCode": "057",
  "transactionHash": "optional_hmac_hash"
}
```

### Webhook Testing with Postman

1. **Create New Request**
   - Method: POST
   - URL: (See Webhook URL above)
   - Headers: `Content-Type: application/json`

2. **Test Case 1: Success**
   ```json
   {
     "transferReference": "SF_20240207_001",
     "userId": "test-user-123",
     "amount": 2999,
     "bankCode": "057"
   }
   ```
   Expected Response: ✅ 200 OK
   ```json
   {
     "success": true,
     "message": "Bank transfer verified successfully"
   }
   ```

3. **Test Case 2: Missing Fields**
   ```json
   {
     "transferReference": "SF_20240207_001"
   }
   ```
   Expected Response: ❌ 400 Bad Request

4. **Test Case 3: Payment Not Found**
   ```json
   {
     "transferReference": "NONEXISTENT",
     "userId": "test-user-123",
     "amount": 2999,
     "bankCode": "057"
   }
   ```
   Expected Response: ❌ 404 Not Found

5. **Test Case 4: Amount Mismatch**
   ```json
   {
     "transferReference": "SF_20240207_001",
     "userId": "test-user-123",
     "amount": 999,  // Wrong amount
     "bankCode": "057"
   }
   ```
   Expected Response: ❌ 400 Bad Request

### Webhook Security Testing

1. **Test HMAC Validation (if implemented)**
   ```bash
   # Generate valid hash
   TRANSFER_REF="SF_20240207_001"
   AMOUNT="2999"
   USER_ID="test-user-123"
   SECRET="your-webhook-secret"

   HASH=$(echo -n "${TRANSFER_REF}${AMOUNT}${USER_ID}" | openssl dgst -sha256 -mac HMAC -macopt key="${SECRET}" | cut -d' ' -f2)

   curl -X POST http://localhost:5001/...verifyBankTransfer \
     -H "Content-Type: application/json" \
     -d "{
       \"transferReference\": \"${TRANSFER_REF}\",
       \"userId\": \"${USER_ID}\",
       \"amount\": ${AMOUNT},
       \"bankCode\": \"057\",
       \"transactionHash\": \"${HASH}\"
     }"
   ```

2. **Test Idempotency**
   ```bash
   # Call webhook twice with same reference
   # Should return: "Payment already verified" on second call (200 OK)
   ```

---

## Troubleshooting

### Common Issues & Solutions

#### 1. "Payment service not initialized"
**Error:** 
```
Exception: PaymentService not initialized
```
**Solution:**
```dart
// Ensure initialized in main.dart before using PaymentService
PaymentService().initialize(
  flutterwavePublicKey: 'FLWPUBK_...',
  appName: 'Steve Finder',
  merchantEmail: 'payments@stevefinder.com',
);
```

#### 2. "Flutterwave chargeCard returns null"
**Error:**
```
Response from Flutterwave: null
```
**Solution:**
- Check test mode is enabled
- Verify public key is correct
- Ensure device has internet
- Check Flutterwave account has test mode active

#### 3. "Payment saved but subscription not upgraded"
**Error:**
```
Transaction completed but subscription status unchanged
```
**Solution:**
```dart
// Check SubscriptionService.upgradePlan works:
final sub = await SubscriptionService().getUserSubscription(userId);
Logger.info('Current plan: ${sub.currentTier}');
Logger.info('Is active: ${sub.isActive}');
```

#### 4. "Webhook receives 404 Payment not found"
**Error:**
```json
{"error": "Payment not found", "reference": "SF_..."}
```
**Solution:**
- Verify transaction was created in Firebase before webhook fire
- Check Firestore path: `users/{userId}/payments/{transactionId}`
- Ensure transactionId matches transferReference

#### 5. "Amount mismatch in webhook"
**Error:**
```json
{"error": "Amount mismatch", "expected": 2999, "received": 2998}
```
**Solution:**
- Verify exact amount from pricing plan
- Check no rounding errors in Flutterwave
- Ensure same currency (NGN)

### Debug Logging

Enable detailed logging:

```dart
// In logger_service.dart
Logger.enableLogging = true;

// Watch logs:
flutter logs
```

Key log messages to watch:
```
[STEVE_FINDER INFO] PaymentService initialized with Flutterwave
[STEVE_FINDER INFO] Starting Flutterwave card payment for ₦7999
[STEVE_FINDER INFO] Flutterwave payment successful: FW_TXN_12345
[STEVE_FINDER INFO] Card payment successful for user: user-123
[STEVE_FINDER INFO] Subscription upgraded to: safeguard
```

### Firebase Emulator Testing

If using local Firebase Emulator:

```bash
# Start emulator
firebase emulators:start

# In another terminal, run tests
flutter test test/payment_test_helper.dart
```

### Network Debugging

Use Fiddler or Charles Proxy to inspect Flutterwave API calls:

1. Configure Flutter to use proxy:
   ```bash
   flutter run --dart-define=HTTP_PROXY=127.0.0.1:8888
   ```

2. Monitor requests to:
   - `api.flutterwave.com/v3/charges`
   - `api.flutterwave.com/v3/transactions/{id}/verify`

---

## Test Summary Checklist

- [ ] Unit tests pass
- [ ] Card payment flow works end-to-end
- [ ] Bank transfer initiated successfully
- [ ] Webhook verifies bank transfer
- [ ] Subscription upgrades on successful payment
- [ ] Payment history shows all transactions
- [ ] Error handling works (invalid cards, etc.)
- [ ] Firestore records transaction correctly
- [ ] User sees success/error dialogs
- [ ] Multiple payment methods can be tested sequentially

---

## Next Steps

1. **Staging Deployment**
   - Deploy to staging environment
   - Test with real Flutterwave sandbox

2. **Production Readiness**
   - Switch Flutterwave to live mode
   - Update environment variables
   - Enable payment verification webhooks

3. **Monitoring**
   - Setup Cloud Function logging
   - Monitor failed payments
   - Track subscription churn

4. **User Support**
   - Create FAQ for payment issues
   -  Setup payment support email
   - Document refund process

---

**Document Version:** 1.0  
**Last Updated:** February 7, 2026  
**Status:** Ready for Testing
