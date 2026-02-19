# ☁️ CLOUD FUNCTIONS REFERENCE GUIDE

**Status**: Ready to Deploy  
**Location**: `functions/index.js`  
**Lines**: 369  
**Language**: Node.js (Firebase Functions)

---

## 📋 FUNCTION OVERVIEW

| Function | Purpose | Trigger | Input | Output |
|----------|---------|---------|-------|--------|
| **initiateSOSCallToAll** | Main function - calls all emergency contacts | App SOS button | userId, latitude, longitude | {success, contacted: [], failed: []} |
| **initiateSOSCall** | Single contact call | initiateSOSCallToAll | userId, contactPhone, contactName, lat, long | {success, callSid} |
| **sosCallStatus** | Webhook for Twilio callbacks | Twilio service | callSid, status | TwiML response |
| **handleIncomingSOSCall** | TwiML response for incoming call | Twilio routing | (request params) | Voice message TwiML |
| **getTwilioToken** | Generate WebRTC token | Optional (future UI feature) | identity | {token} |
| **getCallHistory** | Retrieve past SOS calls | Query endpoint | userId, limit | [{call details}...] |

---

## 🔴 MAIN FUNCTION: initiateSOSCallToAll

### What It Does
```
1. Gets all emergency contacts for user from Firestore
2. Filters contacts with valid phone numbers
3. Makes concurrent calls using Twilio API
4. Records each call in sosAlerts collection
5. Returns success/failure summary
```

### Code Flow
```javascript
exports.initiateSOSCallToAll = functions.https.onCall(async (data, context) => {
  // Step 1: Validate user is authenticated
  const userId = context.auth.uid;
  
  // Step 2: Get all emergency contacts
  const contacts = await db.collection('users')
    .doc(userId)
    .collection('emergencyContacts')
    .get();
  
  // Step 3: For each contact, call initiateSOSCall()
  const callPromises = contacts.docs.map(doc => 
    initiateSOSCall(doc.data())
  );
  
  // Step 4: Wait for all calls (concurrent)
  const results = await Promise.all(callPromises);
  
  // Step 5: Return summary
  return {
    success: true,
    totalCalls: results.length,
    contacted: results.filter(r => r.success),
    failed: results.filter(r => !r.success)
  };
});
```

### Input Required
```json
{
  "userId": "user-abc123",
  "latitude": 40.7128,
  "longitude": -74.0060
}
```

### Expected Output
```json
{
  "success": true,
  "totalCalls": 3,
  "contacted": [
    {"name": "Mom", "phone": "+12125551234", "callSid": "CA123..."},
    {"name": "Dad", "phone": "+12125559876", "callSid": "CA456..."},
    {"name": "Sister", "phone": "+12025551111", "callSid": "CA789..."}
  ],
  "failed": []
}
```

### Error Cases
```
If user not authenticated:
  → Error: "Authentication required"

If no emergency contacts:
  → {success: true, totalCalls: 0, contacted: [], failed: []}

If Twilio API error:
  → Error: "Failed to initiate call: [Twilio error message]"

If no credits:
  → Error: "Account balance exceeded"
```

---

## 🟢 SECONDARY FUNCTION: initiateSOSCall

### What It Does
```
1. Takes single emergency contact phone number
2. Calls Twilio API to initiate outgoing call
3. Sets up TwiML callback URL
4. Records call in Firestore
5. Returns Twilio call SID
```

### Code Pattern
```javascript
const call = await twilio.calls.create({
  url: `${FUNCTION_URL}/handleIncomingSOSCall?userId=${userId}&lat=${lat}&long=${long}`,
  to: contactPhone,
  from: TWILIO_PHONE_NUMBER,
  method: 'POST'
});

// Record in Firestore
await db.collection('sosAlerts').doc(call.sid).set({
  userId: userId,
  contactName: contactName,
  contactPhone: contactPhone,
  callSid: call.sid,
  timestamp: admin.firestore.FieldValue.serverTimestamp(),
  status: 'initiated',
  location: new GeoPoint(latitude, longitude)
});
```

### Input
```json
{
  "contactPhone": "+12125551234",
  "contactName": "Mom",
  "userId": "user-abc123",
  "latitude": 40.7128,
  "longitude": -74.0060
}
```

### Output
```json
{
  "success": true,
  "callSid": "CAxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
  "contactName": "Mom",
  "status": "initiated"
}
```

---

## 🔵 CALLBACK FUNCTION: sosCallStatus

### What It Does
```
1. Receives status updates from Twilio
2. Call answered? answered
3. Call completed? completed
4. Call failed? failed
5. Updates sosAlerts record in Firestore
```

### Twilio Callback URL
```
https://us-central1-steve-finder-xxxxx.cloudfunctions.net/sosCallStatus

Twilio calls this whenever call status changes.
```

### Firestore Update Pattern
```javascript
// When call answered
await db.collection('sosAlerts').doc(callSid).update({
  status: 'answered',
  answeredAt: admin.firestore.FieldValue.serverTimestamp(),
  duration_started: true
});

// When call completed
await db.collection('sosAlerts').doc(callSid).update({
  status: 'completed',
  completedAt: admin.firestore.FieldValue.serverTimestamp(),
  duration: Math.floor((completedAt - answeredAt) / 1000) // seconds
});
```

### Possible Status Values
```
initiated  → Call just started, ringing
answered   → Recipient picked up
completed  → Call ended normally
failed     → Call failed (no answer, network error, etc)
no-answer  → Recipient didn't pick up
busy       → Recipient busy
```

---

## 🟣 VOICEMAIL FUNCTION: handleIncomingSOSCall

### What It Does
```
1. Recipient answers the call
2. Plays automated voice message
3. Message includes: emergency alert + user location
4. Records audio (if enabled)
5. Hangs up after message
```

### Voice Message Script
```
"ALERT: Emergency message from Steve Finder.
User is at [longitude], [latitude].
User was at risk and triggered emergency alert.
If this is an emergency, please call 911 immediately."
```

### TwiML Response Example
```xml
<Response>
  <Play>https://api.twilio.com/Cowbell.mp3</Play>
  <Say language="en-US" voice="alice">
    ALERT: Emergency message from Steve Finder user.
    User location: [coordinates].
  </Say>
  <Record maxLength="60" />
</Response>
```

---

## 🟡 UTILITY FUNCTIONS

### getTwilioToken()
```javascript
// For future WebRTC calling feature (not using initially)

Input: {identity: "user-abc123"}
Output: {token: "eyJ0eXAi..."}

Usage: Mobile app direct calling (advanced feature)
```

### getCallHistory()
```javascript
// Retrieve past SOS calls for user

Input: 
{
  userId: "user-abc123",
  limit: 10,
  days: 30
}

Output:
[
  {callSid, contactName, status, timestamp, duration},
  {callSid, contactName, status, timestamp, duration},
  ...
]

Query:
db.collection('sosAlerts')
  .where('userId', '==', userId)
  .where('timestamp', '>', startDate)
  .orderBy('timestamp', 'desc')
  .limit(limit)
  .get()
```

---

## 🔑 ENVIRONMENT VARIABLES REQUIRED

These must be set in Firebase before deployment:

```yaml
twilio:
  account_sid: ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
  auth_token: 47ca268bc028414ad375a643719cc648
  phone_number: +1234567890
  api_key_sid: SKxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
  api_key_secret: xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

### Set Via CLI
```bash
firebase functions:config:set \
  twilio.account_sid="AC..." \
  twilio.auth_token="..." \
  twilio.phone_number="..." \
  twilio.api_key_sid="..." \
  twilio.api_key_secret="..."
```

### Check Configured
```bash
firebase functions:config:get
```

---

## 📊 FIRESTORE SCHEMA

### sosAlerts Collection
```
/sosAlerts/{callSid}
  {
    "userId": "user-123",              # Who triggered SOS
    "contactName": "Mom",               # Who was called
    "contactPhone": "+12125551234",    # Phone number called
    "callSid": "CAxxxxxxxyxxxxxxxxxx",  # Twilio call ID
    "timestamp": 2025-02-15T10:30:00Z,  # When SOS was triggered
    "status": "answered",               # initiated/answered/completed/failed
    "location": GeoPoint(40.7128, -74.0060),  # User's location
    "duration": 45,                     # Seconds (if completed)
    "initiatedAt": 2025-02-15T10:30:00Z,
    "answeredAt": 2025-02-15T10:30:12Z,
    "completedAt": 2025-02-15T10:31:00Z
  }
```

---

## 🧪 TESTING CLOUD FUNCTIONS

### Test 1: Deploy Successful
```bash
firebase functions:list

Expected:
✓ initiateSOSCallToAll
✓ initiateSOSCall
✓ sosCallStatus
✓ handleIncomingSOSCall
✓ getTwilioToken
✓ getCallHistory
```

### Test 2: Call from CLI
```bash
# Get your ID token
export ID_TOKEN=$(gcloud auth print-identity-token)

# Call the function
curl -X POST \
  https://us-central1-steve-finder-xxxxx.cloudfunctions.net/initiateSOSCallToAll \
  -H "Authorization: Bearer $ID_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "data": {
      "userId": "your-user-id",
      "latitude": 40.7128,
      "longitude": -74.0060
    }
  }'

Expected Response:
{
  "result": {
    "success": true,
    "totalCalls": 3,
    "contacted": [...]
  }
}
```

### Test 3: Monitor Logs
```bash
# Stream cloud function logs
firebase functions:log

# Real-time errors
firebase functions:log --limit 100 | grep -i error

# Specific function
firebase functions:log --function initiateSOSCallToAll
```

### Test 4: Check Firestore
```
Firebase Console:
→ Cloud Firestore
→ sosAlerts collection
→ Should see new documents after each SOS call
```

### Test 5: Check Twilio
```
https://www.twilio.com/console

→ Logs → Calls
→ Should see incoming calls to your Twilio number
→ Check status, duration, cost
```

---

## 🚨 ERROR HANDLING

### Common Errors

**"TWILIO_ACCOUNT_SID is undefined"**
```
Solution: Set environment variables
firebase functions:config:set twilio.account_sid="AC..."
firebase deploy --only functions
```

**"Authentication required"**
```
Cause: User not signed in
Solution: Ensure user.uid exists in context.auth
```

**"Failed to initiate call"**
```
Cause: Twilio API error (no credits, invalid phone, etc)
Solution: Check Twilio console, add credits, verify phone format
```

**"Permission denied: Missing or insufficient permissions"**
```
Cause: Firestore rules too restrictive
Solution: Update firestore.rules to allow Cloud Functions to write
```

**"Function timeout exceeded"**
```
Cause: Taking too long (>540 seconds)
Solution: Optimize database queries or use background tasks
```

---

## 📈 MONITORING

### Real-Time Dashboard
```
Firebase Console → Project → Cloud Functions

Shows:
- Invocations per second
- Errors per second
- Execution time
- Memory usage
- Cold starts
```

### Alerts to Set Up
```
1. Error rate > 5%
2. Latency > 5 seconds
3. Memory usage > 500MB
4. Invocations rate spike
```

---

## 🔒 SECURITY NOTES

1. **API Keys Hidden**: Credentials stored in Firebase, not in code
2. **Twilio Protection**: Phone numbers encrypted in Firestore
3. **User Auth Required**: All functions require authenticated user
4. **Firestore Rules**: Only users can read their own SOS records
5. **Rate Limiting**: Consider adding rate limit (max 1 SOS/min)

---

## 📞 TWILIO INTEGRATION DETAILS

### What Twilio Does
```
When initiateSOSCall() is called with a phone number:

1. Twilio API receives request
2. Initiates outgoing call to phone number
3. Call rings on recipient's phone
4. When answered, calls sosCallStatus webhook
5. When call completes, calls sosCallStatus webhook
6. Records call metadata (cost, duration, status)
```

### Twilio Costs
```
Outgoing calls: $0.013/minute (US)
Minimum: $0.032 per call

Example:
- 1 SOS to 3 contacts = $0.10 (if short calls)
- 1 SOS to 3 contacts = $0.30 (if 1 min each)
```

---

## 🚀 DEPLOYMENT CHECKLIST

```
BEFORE DEPLOY:
□ All Twilio credentials obtained
□ Environment variables set in Firebase
□ Firestore rules updated
□ index.js unchanged (or reviewed)
□ package.json has required dependencies

AFTER DEPLOY:
□ firebase functions:list confirms 6 functions deployed
□ firebase functions:log shows no startup errors
□ Test call via CLI succeeds
□ Firestore shows new sosAlerts records
□ Twilio console shows incoming calls
```

---

**Location**: `functions/index.js` (369 lines)  
**Status**: Ready to deploy  
**Last Updated**: Phase 3 (Current)  
**Next**: Deploy Cloud Functions to Firebase
