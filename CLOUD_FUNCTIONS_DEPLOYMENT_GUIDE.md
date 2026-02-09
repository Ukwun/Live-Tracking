# Manual Cloud Functions Deployment Guide

**Status**: Firebase CLI installation incomplete due to environment issues. This guide provides alternative deployment methods.

## Option 1: Deploy via Firebase Console Web UI (Recommended - No CLI Required)

### Steps:

1. **Go to Firebase Console**
   - Visit: https://console.firebase.google.com
   - Select your project: `steve-finder-app`
   - Navigate to: Functions → Overview

2. **Deploy Functions Manually**
   - Click "Deploy Function" button
   - Copy-paste the contents of `functions/index.js` into the inline editor
   - For each function, set:
     - **Function name**: (use function names from index.js)
     - **Runtime**: Node.js 18
     - **Trigger type**: Cloud Pub/Sub or HTTP (as needed)
     - **Authentication**: Require authentication

3. **Configure Environment Variables**
   - In Firebase Console → Functions → Runtime settings
   - Set environment variables:
     ```
     TWILIO_ACCOUNT_SID=your_account_sid
     TWILIO_AUTH_TOKEN=your_auth_token
     TWILIO_PHONE_NUMBER=+1xxxxxxxxxx
     TWILIO_API_KEY=your_api_key
     TWILIO_API_SECRET=your_api_secret
     TWILIO_TWIML_APP_SID=your_app_sid
     ```

4. **Deploy**
   - Click "Deploy" button
   - Wait for deployment to complete (2-5 minutes)
   - Copy the function URLs

---

## Option 2: Deploy via Cloud Shell (Google Cloud Console)

1. **Open Cloud Shell**
   - Go to https://console.cloud.google.com
   - Click the Cloud Shell icon (terminal icon) in top right

2. **Clone or Upload Project**
   ```bash
   # If you have git access
   git clone <your-repo-url>
   cd functions
   
   # OR upload the functions folder directly via Cloud Shell editor
   ```

3. **Deploy Functions**
   ```bash
   # Install Firebase CLI in cloud shell (already available)
   firebase login
   firebase deploy --only functions --project steve-finder-app
   ```

4. **Set Environment Variables**
   ```bash
   firebase functions:config:set \
     twilio.account_sid="your_account_sid" \
     twilio.auth_token="your_auth_token" \
     twilio.phone_number="+1xxxxxxxxxx" \
     twilio.api_key="your_api_key" \
     twilio.api_secret="your_api_secret" \
     twilio.twiml_app_sid="your_app_sid"
   ```

---

## Option 3: Use Local Firebase Emulator (For Testing)

```powershell
cd functions
npm install -g @firebase/cli  # Global install with retry

# Start emulator
firebase emulators:start --only functions

# In another terminal, test the functions:
# The emulator will provide local URLs for testing
```

---

## What Each Function Does:

### 1. `getTwilioToken` (HTTP Callable)
- **Purpose**: Issues JWT access tokens for Twilio connections
- **Called from**: Flutter app (TwilioCallingService.getAccessToken)
- **Returns**: `{token: "jwt_token_string"}`

### 2. `initiateSOSCall` (HTTP Callable)
- **Purpose**: Makes a single SOS call to one contact
- **Parameters**: `{userId, contactPhoneNumber, contactName}`
- **Returns**: `{success: bool, callSid: string}`

### 3. `initiateSOSCallToAll` (HTTP Callable)
- **Purpose**: Initiates calls to all emergency contacts in parallel
- **Parameters**: `{userId}`
- **Returns**: `{success: bool, successCount: int, totalContacts: int}`

### 4. `sosCallStatus` (HTTP Webhook)
- **Purpose**: Receives call status callbacks from Twilio
- **Called by**: Twilio webhooks (configured in Twilio console)
- **Updates**: Real-time call status in Firestore

### 5. `handleIncomingSOSCall` (HTTP Webhook)
- **Purpose**: TwiML response for incoming SOS calls
- **Called by**: Twilio when emergency contact answers
- **Serves**: Voice prompt to contact

### 6. `getCallHistory` (HTTP Callable)
- **Purpose**: Retrieves SOS call history for a user
- **Parameters**: `{userId, limit}`
- **Returns**: Array of call records with timestamps and status

---

## Troubleshooting

### Issue: "Firebase CLI not found"
**Solution**: Use Cloud Shell or Firebase Console UI (no CLI needed)

### Issue: "Missing environment variables"
**Solution**: Set them in Firebase Console → Functions → Runtime settings

### Issue: "Functions deploy but calls fail"
**Solution**: 
1. Check Firestore security rules are updated
2. Verify Twilio credentials in environment variables
3. Test with Twilio SendGrid test credentials first

### Issue: "Permission denied when deploying"
**Solution**:
1. Ensure you have Owner or Editor role on Firebase project
2. Run: `gcloud auth login` and select your Google account

---

## Next Steps After Deployment:

1. ✅ Get deployed function URLs from Firebase Console
2. ✅ Update Twilio TwiML App Request URL with deployed function URL
3. ✅ Test SOS calling flow on real Android device
4. ✅ Verify Firestore records for each call
5. ✅ Check Cloud Function logs in Firebase Console

---

## Function URLs (After Deployment)

Once deployed, your functions will be available at:

```
https://us-central1-steve-finder-app.cloudfunctions.net/getTwilioToken
https://us-central1-steve-finder-app.cloudfunctions.net/initiateSOSCall
https://us-central1-steve-finder-app.cloudfunctions.net/initiateSOSCallToAll
https://us-central1-steve-finder-app.cloudfunctions.net/sosCallStatus
https://us-central1-steve-finder-app.cloudfunctions.net/handleIncomingSOSCall
https://us-central1-steve-finder-app.cloudfunctions.net/getCallHistory
```

**Note**: Replace `us-central1` with your actual region if different.

---

## Estimated Time

- **Option 1 (Console UI)**: 10-15 minutes
- **Option 2 (Cloud Shell)**: 5-10 minutes  
- **Option 3 (Local Emulator)**: 20 minutes + debugging

**Recommendation**: Use Option 2 (Cloud Shell) as it's fastest and most reliable.
