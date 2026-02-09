# Payment Integration - Developer Quick Reference

## Quick Start (5 minutes)

### Initialize Payment Service
```dart
// In main.dart
PaymentService().initialize(
  flutterwavePublicKey: 'FLWPUBK_TEST_xxxxx',
  appName: 'Steve Finder',
  merchantEmail: 'payments@stevefinder.com',
  enableTestMode: true,
);
```

### Open Payment Screen
```dart
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => PaymentScreen(
      selectedPlan: PricingTier.protector,
      userId: userDoc.id,
      userEmail: userEmail,
      userName: userName,
      userPhone: userPhone,
    ),
  ),
);
```

### Test Card Payment
1. Payment Screen opens
2. User selects "Card Payment"
3. Clicks "Pay Now"
4. Flutterwave SDK opens
5. Enter test card: 4111111111111111, 09/25, 123
6. Success dialog shows transaction ID

### Test Bank Transfer
1. Payment Screen opens
2. User selects "Bank Transfer"
3. Dialog shows: Zenith Bank, Account, Reference
4. Call webhook to verify:
```bash
curl -X POST http://localhost:5001/.../verifyBankTransfer \
  -d '{"transferReference":"SF_xxx","userId":"user-123","amount":2999,"bankCode":"057"}'
```
5. Subscription auto-upgrades

---

## Key Files

| File | Purpose |
|------|---------|
| [payment_model.dart](lib/models/payment_model.dart) | Data models |
| [payment_service.dart](lib/services/payment_service.dart) | Business logic |
| [payment_screen.dart](lib/screens/payment_screen.dart) | UI & Flutterwave integration |
| [bankTransferWebhook.ts](functions/src/bankTransferWebhook.ts) | Webhook handler |
| [payment_test_helper.dart](test/payment_test_helper.dart) | Unit & integration tests |
| [PAYMENT_TESTING_GUIDE.md](PAYMENT_TESTING_GUIDE.md) | Complete testing guide |

---

## Common Tasks

### Get Payment History
```dart
final paymentService = PaymentService();
final history = await paymentService.getPaymentHistory(userId);

for (final payment in history) {
  print('${payment.transactionId}: ${payment.amount} NGN');
}
```

### Check Active Subscription
```dart
final hasPaid = await paymentService.hasActivePaidSubscription(userId);
if (hasPaid) {
  // Show premium features
} else {
  // Show pricing screen
}
```

### Get Payment Stats
```dart
final stats = await paymentService.getPaymentStats(userId);
print('Total spent: ₦${stats['totalSpent']}');
print('Success rate: ${stats['successRate']}%');
```

### Cancel Payment
```dart
final success = await paymentService.cancelPayment(userId, transactionId);
```

### Manually Verify Bank Transfer
```bash
curl -X POST http://hostname/manuallyVerifyBankTransfer \
  -H "Authorization: Bearer <ID_TOKEN>" \
  -d '{"transferReference":"SF_..."}'
```

---

## Error Handling

### Payment Errors

```dart
try {
  await paymentService.processCardPayment(...);
} on FirebaseException catch (e) {
  // Database error
  Logger.error('Firebase error: ${e.code}');
} catch (e) {
  // Other errors
  Logger.error('Payment error: $e');
  showErrorDialog('Payment failed. Please try again.');
}
```

### Webhook Errors

```json
// Missing fields
{"error": "Missing required fields", "required": ["transferReference", "userId"]}

// Payment not found
{"error": "Payment not found", "reference": "SF_xxx"}

// Amount mismatch
{"error": "Amount mismatch", "expected": 2999, "received": 2998}

// Already verified
{"message": "Payment already verified"}
```

---

## Environment Variables

```bash
# .env (development)
FLUTTERWAVE_PUBLIC_KEY=FLWPUBK_TEST_xxxxx
FLUTTERWAVE_SECRET_KEY=xxxxx
BANK_WEBHOOK_SECRET=your-secret-key
TEST_MODE=true

# firebase deploy with env
firebase functions:config:set payment.flutterwave_public_key="..."
```

---

## Payment Statuses

```dart
enum PaymentStatus {
  pending,     // 0 - Waiting for payment
  processing,  // 1 - Payment in progress
  completed,   // 2 - ✅ Successful
  failed,      // 3 - ❌ Failed
  cancelled,   // 4 - ⏸️ Cancelled by user
}
```

## Payment Methods

```dart
enum PaymentMethod {
  card,           // 0 - Credit/Debit card
  bankTransfer,   // 1 - Direct bank transfer
  mobileMoney,    // 2 - Mobile money
  ussd,          // 3 - USSD
}
```

## Pricing Tiers

```dart
enum PricingTier {
  guardian,   // 0 - Free
  protector,  // 1 - ₦2,999/month
  safeguard,  // 2 - ₦7,999/month
}
```

---

## Testing Checklist

**Card Payment Test:**
- [ ] Enter test card number
- [ ] Payment processes
- [ ] Transaction saved
- [ ] Subscription upgraded
- [ ] Success dialog shows

**Bank Transfer Test:**
- [ ] Bank details displayed
- [ ] Account info correct
- [ ] Webhook called
- [ ] Transaction verified
- [ ] Subscription upgraded

**Error Scenarios:**
- [ ] Invalid card rejected
- [ ] Missing fields: webhook returns 400
- [ ] Wrong amount: webhook returns 400
- [ ] Duplicate webhook: idempotent (200)

---

## Flutterwave Test Cards

```
4111 1111 1111 1111 - Visa
5425 2330 1010 3415 - Mastercard
3782 8224 6310 0005 - Amex
```

All expire: 09/25, CVC: 123

---

## Useful Commands

```bash
# Run app with test payments
flutter run --dart-define=FLUTTERWAVE_PUBLIC_KEY=FLWPUBK_TEST_xxx

# Run unit tests
flutter test test/payment_test_helper.dart

# Deploy functions
firebase deploy --only functions

# Watch functions logs
firebase functions:log

# Run Flutter analyzer
flutter analyze

# Get pub packages
flutter pub get

# Format code
dart format lib/
```

---

## Links

- [Flutterwave Flutter SDK Docs](https://developer.flutterwave.com/docs/flutter-library)
- [Firebase Cloud Functions](https://firebase.google.com/docs/functions)
- [Firestore Documentation](https://firebase.google.com/docs/firestore)
- [Payment Testing Guide](PAYMENT_TESTING_GUIDE.md)

---

**Quick Ref v1.0 | Last updated: Feb 7, 2026**
