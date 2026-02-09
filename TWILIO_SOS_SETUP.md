# 🎯 TWILIO SOS CALLING SETUP GUIDE

## Overview
This guide explains how to set up Twilio voice calling for real-time SOS emergency calls in Steve Finder. Users who tap the SOS button will trigger automatic calls to all emergency contacts with voice alerts.

---

## ✅ PREREQUISITES

- ✅ Twilio account (free tier available at twilio.com)
- ✅ Firebase project with Cloud Functions enabled
- ✅ Node.js 18+ installed locally
- ✅ Firebase CLI installed (`npm install -g firebase-tools`)
- ✅ Steve Finder Flutter app code with Twilio integration

---

## 📋 STEP 1: Create Twilio Account

### 1.1 Sign Up
1. Go to [twilio.com](https://www.twilio.com)
2. Click "Sign Up"
3. Complete account creation with phone verification
4. Accept Terms of Service

### 1.2 Get Twilio Credentials
1. Go to Twilio Console Dashboard
2. Find "Account Info" section:
   - **Account SID**: Copy this (looks like: `ACxxxxxxxxxxxxxxxx...`)
   - **Auth Token**: Copy this (32-character string)

### 1.3 Get Twilio Phone Number
1. In Twilio Console, go to "Phone Numbers" → "Manage"
2. Click "Get Your First Twilio Number"
3. Select country (your location)
4. Accept the number offered (looks like: `+1 (555) 123-4567`)
5. **Save this number** - you'll use it as the "from" number for SOS calls

### 1.4 Generate Twilio API Key
1. In Twilio Console, go to "API Keys & Tokens"
2. Click "Create API Key and Secret"
3. Give it a name: `steve-finder-sos`
4. Save both the key and secret
   - **API Key**: (looks like: `SKxxxxxxxxxxxxxxxx...`)
   - **API Secret**: (32-character random string)

**⚠️ IMPORTANT: Save all these credentials securely!**

---

## 📋 STEP 2: Configure Firebase Project

### 2.1 Enable Cloud Functions
1. Go to Firebase Console for your project
2. Select "Functions" from left menu
3. Click "Get Started" if not enabled
4. Select a region (e.g., `us-central1`)
5. Confirm billing upgrade (needed for outbound calls)

### 2.2 Set Environment Variables
In your Firebase project directory:

```bash
# Set Twilio credentials in Firebase environment
firebase functions:config:set twilio.account_sid="ACxxxxxxxxxxxxxxxx..." \
  twilio.auth_token="your_auth_token_here" \
  twilio.phone_number="+1 (555) 123-4567" \
  twilio.api_key="SKxxxxxxxxxxxxxxxx..." \
  twilio.api_secret="your_api_secret_here"
```

### 2.3 Get TwiML App SID
1. In Twilio Console, go to "Products" → "Voice" → "TwiML Apps"
2. Click "Create TwiML App"
3. Name: `Steve Finder SOS`
4. Voice Configuration:
   - **Request URL**: `https://us-central1-YOUR_PROJECT_ID.cloudfunctions.net/handleIncomingSOSCall` (you'll update this after deploying)
   - Keep POST selected
5. Click Save
6. **Copy the SID** (looks like: `APxxxxxxxxxxxxxxxx...`)

### 2.4 Set TwiML App SID in Environment
```bash
firebase functions:config:set twilio.twiml_app_sid="APxxxxxxxxxxxxxxxx..."
```

---

## 📋 STEP 3: Deploy Cloud Functions

### 3.1 Initialize Functions (if not already done)
```bash
cd path/to/Steve_Finder
firebase init functions
```
- Select your Firebase project
- Choose JavaScript or TypeScript
- Answer questions about ESLint (optional)

### 3.2 Replace Functions Code
1. Delete the contents of `functions/index.js`
2. Copy the code from `functions/index.js` provided in this project
3. Update `functions/package.json` with dependencies listed

### 3.3 Install Dependencies
```bash
cd functions
npm install
```

### 3.4 Deploy Functions
```bash
cd ..
firebase deploy --only functions
```

**Output will show:**
```
✔ Deploy complete!

Function URL (will vary):
- getTwilioToken: https://us-central1-USER_PROJECT.cloudfunctions.net/getTwilioToken
- initiateSOSCall: https://us-central1-USER_PROJECT.cloudfunctions.net/initiateSOSCall
- initiateSOSCallToAll: https://us-central1-USER_PROJECT.cloudfunctions.net/initiateSOSCallToAll
```

### 3.5 Update TwiML App Request URL
1. Go to Twilio Console → Products → Voice → TwiML Apps
2. Select the "Steve Finder SOS" app you created
3. Update **Voice Request URL** to:
   ```
   https://us-central1-YOUR_PROJECT_ID.cloudfunctions.net/handleIncomingSOSCall
   ```
4. Save changes

---

## 📋 STEP 4: Update Flutter App Configuration

### 4.1 Update Environment Variables in Functions
In `functions/index.js`, make sure these environment variables are set:
- ✅ TWILIO_ACCOUNT_SID
- ✅ TWILIO_AUTH_TOKEN
- ✅ TWILIO_PHONE_NUMBER
- ✅ TWILIO_API_KEY
- ✅ TWILIO_API_SECRET
- ✅ TWILIO_TWIML_APP_SID

### 4.2 Firebase Security Rules
Ensure Firestore security rules allow Cloud Functions to write SOS call records:

```firestore
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /sosAlerts/{document=**} {
      // Allow Cloud Functions and user to write
      allow create, read, update, delete: if 
        request.auth != null && 
        (request.auth.uid == resource.data.userId || 
         request.auth.token.firebase.sign_in_provider == 'anonymous');
    }
  }
}
```

---

## 🧪 TESTING

### Test 1: Verify Functions Deployed
```bash
firebase functions:log
```
You should see no errors in the logs.

### Test 2: Simulate SOS Call
1. Open Steve Finder app
2. Login to your account
3. Make sure you have at least one emergency contact with a phone number
4. Tap the red "Send SOS" button
5. Check Firebase logs for call initiation:
   ```bash
   firebase functions:log
   ```
   Should show: "SOS call initiated to [contact name]"

### Test 3: Check Firestore Records
1. Go to Firebase Console → Firestore
2. Check `sosAlerts` collection
3. Should see new records with:
   - `type: "voice_call"`
   - `status: "initiated"`
   - Emergency contact phone number

### Test 4: Receive SOS Call
1. Have another phone number available
2. Add it as an emergency contact in the app
3. Tap SOS button
4. Your number will receive a call
5. **Answer the call**
6. You'll hear: "You are receiving an emergency SOS call from [user name] for assistance."
7. Press 1 to accept, 2 to decline

---

## 💰 PRICING

### Twilio Costs
- **Outbound Calls**: $0.02-0.05 per minute (varies by destination country)
- **Account**: Free tier available (includes phone number + $10.50 credits)
- **Example**: 10 SOS calls × 5 min average = ~$2.50-5.00/month

### Firebase Costs
- **Cloud Functions**: ~$0.40 per 1M requests (usually free tier)
- **Firestore**: Variable based on usage

### Estimated Monthly Cost
- Low usage (1-10 SOS calls/month): **$1-5** + Firebase
- Medium usage (50+ SOS calls/month): **$5-25** + Firebase
- Heavy usage (200+ calls/month): **$20-100+** + Firebase

---

## 🐛 TROUBLESHOOTING

### Problem: "Permission Denied" when deploying functions
**Solution**: 
1. Check Firebase permissions with: `firebase login`
2. Make sure you're logged in with correct account
3. Ensure project is selected: `firebase use --add`

### Problem: SOS call doesn't go through
**Solution**:
1. Check Firestore security rules allow `sosAlerts` writes
2. Verify Twilio credentials are correct in Firebase config
3. Check Cloud Functions logs: `firebase functions:log`
4. Ensure emergency contact has valid phone number in format: `+1 (555) 123-4567`

### Problem: "Twilio API not found" error
**Solution**:
1. Verify Twilio Account SID is correct
2. Check Auth Token hasn't expired
3. Regenerate API credentials if needed
4. Update Firebase environment variables with new credentials

### Problem: Incoming call has no audio/message
**Solution**:
1. Check TwiML App Request URL is updated correctly
2. Verify URL points to deployed `handleIncomingSOSCall` function
3. Check function logs for errors
4. Verify phone number format is correct

### Problem: Can't receive calls
**Solution**:
1. Ensure phone is not on Do Not Disturb
2. Check phone number is in International format (e.g., +1 for US)
3. Verify Twilio number is active and has incoming calls enabled
4. Check call logs in Twilio Console to see if calls are being placed

---

## 📞 USAGE FLOW

### User Initiates SOS
```
1. User taps "Send SOS" button in app
   ↓
2. App gets user's current location
   ↓
3. App calls Cloud Function: `initiateSOSCallToAll`
   ↓
4. Function retrieves all emergency contacts from Firestore
   ↓
5. Function calls Twilio API for each contact in parallel
   ↓
6. Twilio initiates calls to each phone number
   ↓
7. SOS alert record created in Firestore for each call
   ↓
8. User sees: "Emergency calls initiated to X contacts"
```

### Emergency Contact Receives Call
```
1. Phone rings with Twilio number
   ↓
2. Person answers call
   ↓
3. Hears: "You are receiving an emergency SOS call from [name]"
   ↓
4. Prompt: "Press 1 to accept, 2 to decline"
   ↓
5. Choice recorded in Firestore
   ↓
6. Call status updated to "answered" or "completed"
```

---

## 🔒 SECURITY NOTES

1. **Credentials**: Never commit Twilio credentials to GitHub
2. **Rate Limiting**: Consider adding rate limits to prevent abuse
3. **Verification**: All Cloud Functions check Firebase authentication
4. **Logging**: SOS calls are logged for emergency response tracking
5. **Data**: Call records include location and contact info for emergency use

---

## 📚 ADDITIONAL RESOURCES

- **Twilio Docs**: https://www.twilio.com/docs/voice
- **Firebase Functions**: https://firebase.google.com/docs/functions
- **TwiML Reference**: https://www.twilio.com/docs/voice/twiml

---

## ✅ DEPLOYMENT CHECKLIST

- [ ] Twilio account created
- [ ] Twilio phone number assigned
- [ ] Twilio API Key & Secret created
- [ ] Firebase Cloud Functions enabled
- [ ] Environment variables set in Firebase
- [ ] TwiML App created with App SID
- [ ] Cloud Functions deployed
- [ ] TwiML App Request URL updated
- [ ] Firestore security rules updated
- [ ] Test: Functions log shows no errors
- [ ] Test: SOS call initiates and goes through
- [ ] Test: Emergency contact receives call with message
- [ ] Test: Call status recorded in Firestore
- [ ] Production: Ready for Play Store

---

## 🎉 NEXT STEPS

After setting up Twilio and deploying Cloud Functions:
1. Test thoroughly with real phone numbers
2. Create privacy policy addressing voice calling
3. Update Terms of Service with call recording disclaimer
4. Submit app to Play Store with voice calling feature
5. Monitor Twilio usage and costs
6. Add fallback to phone dialer if Twilio fails

---

**Configuration Status**: ✅ Ready for SOS calling setup

**Support**: If you encounter issues, check Twilio and Firebase logs for detailed error messages.
