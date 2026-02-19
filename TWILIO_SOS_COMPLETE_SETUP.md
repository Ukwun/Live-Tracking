# 🚨 TWILIO SOS CALLING - COMPLETE SETUP GUIDE

**Status**: Ready for Implementation  
**Timeline**: 2-3 hours for complete setup  
**Complexity**: Medium (straightforward if following steps)

---

## 📋 WHAT THIS ENABLES

With this setup, your Steve Finder app will:
- ✅ Automatically make **real phone calls** to emergency contacts
- ✅ Deliver SMS fallback if calls fail
- ✅ Track call status (initiated, answered, completed)
- ✅ Store call records in Firestore for history
- ✅ Handle multiple simultaneous calls
- ✅ Provide voice message to recipients

---

## 🎯 3-STEP SETUP PROCESS

### **STEP 1: Get Twilio Credentials (15 minutes)**

#### 1.1 Sign Up for Twilio Account
```
1. Go to: https://www.twilio.com/console
2. Sign up (free account with $15 trial credit)
3. Verify phone number
4. Complete setup wizard
```

#### 1.2 Get Your Credentials
```
From Twilio Console (https://www.twilio.com/console):

1. COPY: Account SID
   Location: Console home page, under "Account"
   Format: ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
   Example: ACd7dcce3e738fbf9d9a82034861acaaab

2. COPY: Auth Token
   Location: Console home page, next to Account SID
   Format: 32-character alphanumeric
   Example: 47ca268bc028414ad375a643719cc648
   ⚠️ KEEP THIS SECRET! Don't share or commit to git

3. COPY: Phone Number
   Location: Phone Numbers → Manage Numbers → Active Numbers
   Or buy a new number if needed
   Format: +1 (country)(area)(number)
   Example: +1234567890

4. CREATE: API Key
   Location: Account → API Keys → Create API Key
   Type: Standard
   Save SID and Secret somewhere safe
   Format: 
   - SID: SKxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
   - Secret: xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

**Important**: These credentials are like passwords. Never:
- Commit them to GitHub in plaintext
- Share them on public channels
- Post in Slack/Discord
- Store them in the app code

---

### **STEP 2: Configure Firebase (30 minutes)**

#### 2.1 Set Environment Variables in Firebase

Go to: **Firebase Console → Steve Finder Project**

```bash
# Terminal Command (run from project root):
firebase functions:config:set \
  twilio.account_sid="ACd7dcce3e738fbf9d9a82034861acaaab" \
  twilio.auth_token="47ca268bc028414ad375a643719cc648" \
  twilio.phone_number="+1234567890" \
  twilio.api_key_sid="SKxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx" \
  twilio.api_key_secret="xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
```

**Alternative via Console UI:**

1. Go to Firebase Console → Your Project → Functions
2. Look for a settings icon or Environment section
3. Or use Cloud Shell to run the command above

#### 2.2 Verify Environment Variables Set

```bash
firebase functions:config:get
```

**Expected Output**:
```json
{
  "twilio": {
    "account_sid": "ACd7dcce3e738fbf9d9a82034861acaaab",
    "auth_token": "47ca268bc028414ad375a643719cc648",
    "phone_number": "+1234567890",
    "api_key_sid": "SKxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
    "api_key_secret": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
  }
}
```

✅ If you see all values, environment is configured correctly!

---

### **STEP 3: Deploy Cloud Functions (30 minutes)**

#### 3.1 Install Dependencies

```bash
# Navigate to functions directory
cd functions

# Install npm dependencies
npm install

# This will install:
# - firebase-admin
# - firebase-functions
# - twilio
```

#### 3.2 Deploy Functions to Firebase

```bash
# From project root (c:\DEV.2\Steve_Finder\)
firebase deploy --only functions

# This will:
# 1. Compile the functions
# 2. Upload to Firebase
# 3. Deploy all 6 SOS functions
# 4. Generate HTTPS endpoints
# 5. Output function URLs

# Expected output:
# ✓ functions[getTwilioToken] deployed
# ✓ functions[initiateSOSCall] deployed
# ✓ functions[initiateSOSCallToAll] deployed
# ✓ functions[sosCallStatus] deployed
# ✓ functions[handleIncomingSOSCall] deployed
# ✓ functions[getCallHistory] deployed
#
# To call these from your app, go to your Firebase console
# and see the endpoint URLs
```

#### 3.3 Copy Function URLs

After deployment, you'll see URLs like:
```
https://us-central1-steve-finder-xxxxx.cloudfunctions.net/initiateSOSCallToAll
```

**Important**: If you update environment variables later, redeploy:
```bash
firebase deploy --only functions
```

---

## 📱 UPDATE APP CODE (Already Done ✅)

The app code has been updated with:

**File**: `lib/main.dart`

```dart
// New methods in FirebaseService class:

// Make SOS calls to all emergency contacts
Future<Map<String, dynamic>> sendSOSCallsToAllContacts(
  double latitude,
  double longitude,
) async {
  // Calls Cloud Function 'initiateSOSCallToAll'
  // Returns: {success: bool, message: string, callsMade: int}
}

// Make SOS call to single contact
Future<Map<String, dynamic>> sendSOSCallToContact(
  String contactId,
  String contactPhone,
  String contactName,
  double latitude,
  double longitude,
) async {
  // Calls Cloud Function 'initiateSOSCall'
  // Returns: {success: bool, callSid: string}
}
```

**File**: `lib/main.dart` (HomeScreen._showSOSDialog)

Updated SOS button to:
1. Call the new Cloud Functions
2. Show real-time status
3. Display number of contacts called
4. Handle errors gracefully

---

## 🧪 TESTING THE INTEGRATION

### **Test 1: Verify Functions Deployed**

```bash
firebase functions:list

# Should show:
# initiateSOSCall
# initiateSOSCallToAll
# sosCallStatus
# handleIncomingSOSCall
# getTwilioToken
# getCallHistory
```

### **Test 2: Simulate SOS Call via Cloud Shell**

```bash
# Test initiateSOSCallToAll function
curl -X POST https://us-central1-steve-finder-xxxxx.cloudfunctions.net/initiateSOSCallToAll \
  -H "Authorization: Bearer $(gcloud auth print-identity-token)" \
  -H "Content-Type: application/json" \
  -d '{
    "data": {
      "userId": "test-user-id",
      "latitude": 40.7128,
      "longitude": -74.0060
    }
  }'
```

### **Test 3: Full App Test (Real Device)**

1. **Build and deploy to phone**:
   ```bash
   flutter pub get
   flutter build apk --debug
   adb install build/app/outputs/apk/debug/app-debug.apk
   ```

2. **Sign in** to app

3. **Add emergency contact** with real phone number

4. **Tap Emergency SOS button**

5. **Watch your phone ring!** ☎️
   - You should receive a call from the Twilio number
   - Voice message: "Emergency alert from Steve Finder"

6. **Check Firestore**:
   - Go to Firebase Console
   - sosAlerts collection
   - Verify record with callSid and status

---

## 📊 Firestore Security Rules Update

Update your `firestore.rules` to allow the Cloud Functions to write SOS records:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Users collection
    match /users/{userId} {
      allow read, write: if request.auth.uid == userId;
      
      match /emergencyContacts/{contactId} {
        allow read, write: if request.auth.uid == userId;
      }
    }
    
    // SOS Alerts - Cloud Functions write these
    match /sosAlerts/{alertId} {
      allow create: if request.auth != null; // Any auth user can create
      allow read: if request.auth.uid == resource.data.userId; // Only owner can read
      allow write: if request.auth != null && resource.data.userId == request.auth.uid;
    }
  }
}
```

Deploy rules:
```bash
firebase deploy --only firestore:rules
```

---

## 🔧 TROUBLESHOOTING

### **Issue 1: "Function not found" error**

```
Error: initiateSOSCallToAll not found

Solution:
1. Run: firebase deploy --only functions
2. Wait 30 seconds for deployment to complete
3. Check function deployed: firebase functions:list
4. Try again
```

### **Issue 2: "Twilio credentials not set" error**

```
Error: TWILIO_ACCOUNT_SID is undefined

Solution:
1. Run: firebase functions:config:get
2. Verify all twilio.* values are present
3. If missing, run config:set commands above
4. Redeploy: firebase deploy --only functions
```

### **Issue 3: "Insufficient account balance" error**

```
Error: Twilio account has no credit

Solution:
1. Go to https://www.twilio.com/console
2. Add payment method (trial credits may have expired)
3. Add funds ($20+ recommended)
4. Wait 5 minutes
5. Try SOS call again
```

### **Issue 4: Phone number format invalid**

```
Error: Invalid phone number format

Solution:
Make sure phone numbers follow international format:
✓ Correct: +12125551234 (country code + area + number)
✗ Wrong: 2125551234 (missing country code)
✗ Wrong: (212) 555-1234 (wrong format)

Emergency Contact phone field should store: +1-XXX-XXX-XXXX
```

### **Issue 5: Call connects but no voice message**

```
Error: User receives call but no audio

Solution:
1. Check TWILIO_TWIML_URL environment variable set
2. Verify TwiML App created in Twilio Console
3. Check Cloud Function logs:
   firebase functions:log
4. Look for errors in sosCallStatus function
```

---

## 📈 MONITORING & LOGGING

### **View Cloud Function Logs**

```bash
# Stream logs in real-time
firebase functions:log

# Specific function
firebase functions:log --function=initiateSOSCallToAll

# Search for errors
firebase functions:log | grep "error" -i
```

### **Check SOS Call Status in Firestore**

```
Firebase Console → sosAlerts collection

Each record shows:
- userId: User who triggered SOS
- timestamp: When alert was sent
- callSid: Twilio call reference
- status: initiated / answered / completed
- recipientPhone: Who was called
- recipientName: Contact name
```

### **Monitor Twilio Call History**

```
1. Go to: https://www.twilio.com/console
2. Click: Logs → Calls
3. View all calls made from your Twilio number
4. Click call details to see:
   - Duration
   - Status (completed, failed, no-answer, etc.)
   - Recording (if enabled)
   - Cost
```

---

## 💰 COST ESTIMATION

**Twilio Pricing** (as of Feb 2026):

```
Outgoing Calls (US):
- $0.013 per minute (USD)
- $0.032 minimum per call

Example: 10 contacts, 1 minute each
- Cost: 10 calls × 1 min × $0.013 = $0.13
- Or if calls completed: 10 × $0.032 = $0.32/SOS

Monthly Budget:
- Startup (includes messages): $20 trial credit
- Light usage (10 SOS/month): ~$5
- Heavy usage (100 SOS/month): ~$50

Free Tier: Trial account ($15 credit)
Paid Tier: Pay-as-you-go after credit expires
```

**Estimate**: $20-50/month for moderate usage

---

## 🚀 DEPLOYMENT CHECKLIST

Before going live:

```
TWILIO:
□ Sign up for Twilio account
□ Get Account SID
□ Get Auth Token
□ Get/Buy Twilio phone number
□ Create API Key & Secret
□ Verify phone has credits

FIREBASE:
□ Set all 5 environment variables
□ Verify with: firebase functions:config:get
□ Deploy functions: firebase deploy --only functions
□ Copy function URLs
□ Update Firestore rules

APP CODE:
□ Update Firestore rules
□ (Already updated SOS methods)
□ Flutter pub get
□ Flutter build apk --debug

TESTING:
□ Add emergency contact with real phone number
□ Test SOS call on device
□ Verify you receive call
□ Check Firestore for SOS record
□ Verify call duration in Twilio Console
```

---

## 📞 NEXT STEPS

1. **Set up Twilio account** (Step 1 above)
2. **Configure Firebase env vars** (Step 2 above)
3. **Deploy Cloud Functions** (Step 3 above)
4. **Update pubspec.yaml** (already done ✅)
5. **Build and test app** 
6. **Create SOS alert**
7. **Receive emergency call!**

---

## 📚 ADDITIONAL RESOURCES

**Twilio Documentation**:
- https://www.twilio.com/docs/voice/make-calls
- https://www.twilio.com/docs/voice/twiml
- https://www.twilio.com/docs/usage/api/calls

**Firebase Functions**:
- https://firebase.google.com/docs/functions/get-started
- https://firebase.google.com/docs/functions/manage-functions

**Steve Finder Specific**:
- Cloud Functions code: `functions/index.js`
- App integration: `lib/main.dart` (FirebaseService class)
- SOS dialog: `lib/main.dart` (_showSOSDialog method)

---

## ⚠️ IMPORTANT NOTES

1. **Keep credentials private**: Never commit Twilio keys to GitHub
2. **Monitor costs**: Check Twilio bill regularly
3. **Test thoroughly**: Make test calls before release
4. **Handle failures**: Network errors should be graceful
5. **User consent**: Get explicit consent before calling
6. **Emergency only**: Don't abuse SOS feature
7. **Compliance**: Check local laws for recorded calls
8. **Backup plans**: Have SMS fallback ready

---

**Ready to implement? Follow the 3 steps above and you'll be making emergency calls in 2-3 hours!** 🚀
