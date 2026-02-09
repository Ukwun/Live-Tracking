# TWILIO CREDENTIALS CONFIGURATION FOR FIREBASE
**Date**: February 6, 2026  
**Status**: Ready to Deploy  

---

## ⚠️ SECURITY WARNING

Your Twilio credentials are sensitive. After configuration:
1. **Regenerate your Auth Token and API Secret** immediately
2. Delete this file from version control
3. Add credentials file to `.gitignore`
4. Never commit credentials to git repository
5. Use Firebase's encrypted environment variables (not code)

---

## CREDENTIALS SUMMARY

| Credential | Value | Purpose |
|-----------|-------|---------|
| **Twilio Account SID** | `ACd7dcce3e738fbf9d9a82034861acaaab` | Identifies your Twilio account |
| **Twilio Auth Token** | `47ca268bc028414ad375a643719cc648` | Authenticates API requests |
| **API Key SID** | `SK910bee436ef1889fd0d927f4306f90fa` | Application authentication |
| **API Key Secret** | `DGaGFCoJPwy7EI21iwkDizOEkQaiNhMP` | Application secret auth |

---

## CONFIGURATION METHOD 1: Firebase Console (Easiest) ✅ RECOMMENDED

### Step 1: Open Firebase Console
1. Go to https://console.firebase.google.com
2. Select your project: **steve-finder-app**
3. Navigate to **Functions** → **Overview**

### Step 2: Set Environment Variables (Web UI)
1. Click **Runtime settings** (gear icon)
2. Scroll to "Runtime environment variables"
3. Click **Add variable** for each:

**Add Variable 1: Twilio Account SID**
- **Name**: `TWILIO_ACCOUNT_SID`
- **Value**: `ACd7dcce3e738fbf9d9a82034861acaaab`
- Click **Add variable**

**Add Variable 2: Twilio Auth Token**
- **Name**: `TWILIO_AUTH_TOKEN`
- **Value**: `47ca268bc028414ad375a643719cc648`
- Click **Add variable**

**Add Variable 3: API Key SID**
- **Name**: `TWILIO_API_KEY_SID`
- **Value**: `SK910bee436ef1889fd0d927f4306f90fa`
- Click **Add variable**

**Add Variable 4: API Key Secret**
- **Name**: `TWILIO_API_KEY_SECRET`
- **Value**: `DGaGFCoJPwy7EI21iwkDizOEkQaiNhMP`
- Click **Add variable**

### Step 3: Verify in Functions Code

Your functions/index.js should read these like:
```javascript
const accountSid = process.env.TWILIO_ACCOUNT_SID;
const authToken = process.env.TWILIO_AUTH_TOKEN;
const apiKeySid = process.env.TWILIO_API_KEY_SID;
const apiKeySecret = process.env.TWILIO_API_KEY_SECRET;
```

✅ **Estimated Time**: 5-10 minutes

---

## CONFIGURATION METHOD 2: Firebase CLI (If CLI Works)

### Step 1: Set via Firebase CLI
```bash
cd /path/to/steve_finder/functions

firebase functions:config:set twilio.account_sid="ACd7dcce3e738fbf9d9a82034861acaaab" \
  twilio.auth_token="47ca268bc028414ad375a643719cc648" \
  twilio.api_key_sid="SK910bee436ef1889fd0d927f4306f90fa" \
  twilio.api_key_secret="DGaGFCoJPwy7EI21iwkDizOEkQaiNhMP"
```

### Step 2: Access in Code
```javascript
const config = functions.config();
const accountSid = config.twilio.account_sid;
const authToken = config.twilio.auth_token;
const apiKeySid = config.twilio.api_key_sid;
const apiKeySecret = config.twilio.api_key_secret;
```

✅ **Estimated Time**: 3 minutes (if CLI is working)

---

## CONFIGURATION METHOD 3: Cloud Shell (Most Reliable)

### Step 1: Open Cloud Shell
1. Go to https://console.cloud.google.com
2. Click **Cloud Shell** icon (terminal icon in top right)
3. Wait for shell to initialize

### Step 2: Set Environment Variables
```bash
# Copy and paste this entire block into Cloud Shell:

gcloud functions deploy getTwilioToken \
  --set-env-vars TWILIO_ACCOUNT_SID=ACd7dcce3e738fbf9d9a82034861acaaab,TWILIO_AUTH_TOKEN=47ca268bc028414ad375a643719cc648,TWILIO_API_KEY_SID=SK910bee436ef1889fd0d927f4306f90fa,TWILIO_API_KEY_SECRET=DGaGFCoJPwy7EI21iwkDizOEkQaiNhMP \
  --runtime nodejs18 \
  --trigger-http \
  --allow-unauthenticated
```

### Step 3: Repeat for Each Function
Repeat the command above for:
- `initiateSOSCall`
- `initiateSOSCallToAll`
- `sosCallStatus`
- `handleIncomingSOSCall`
- `getCallHistory`

✅ **Estimated Time**: 15-20 minutes

---

## NEXT STEPS AFTER CREDENTIAL CONFIGURATION

### 1. Add Twilio Phone Number to Functions

You'll need to add your Twilio phone number. Once you get it, add as environment variable:

```
TWILIO_PHONE_NUMBER = +1 (555) 123-4567  (your actual number)
```

### 2. Create Twilio TwiML App

1. Go to Twilio Console → **Phone Numbers** → **Manage** → **TwiML Apps**
2. Create new app named `steve-finder-sos`
3. Set request URLs:
   - **Voice Request URL**: `https://us-central1-steve-finder-app.cloudfunctions.net/handleIncomingSOSCall`
   - **Status Callback URL**: `https://us-central1-steve-finder-app.cloudfunctions.net/sosCallStatus`
4. Save the **TwiML App SID** (looks like: `APxxxxxxxxxxxxxxxx`)
5. Add to Firebase as:
   ```
   TWILIO_TWIML_APP_SID = APxxxxxxxxxxxxxxxx
   ```

### 3. Link Phone Number to TwiML App

1. Go to **Phone Numbers** → **Manage**
2. Click your Twilio phone number
3. Scroll to "Voice & Fax" section
4. Set "Accept incoming calls?" to **Yes**
5. Set "Configure with" → **TwiML App**
6. Select your app: `steve-finder-sos`
7. Click **Save**

---

## VERIFICATION CHECKLIST

After setting credentials:

```
✅ Twilio Account SID configured
✅ Twilio Auth Token configured
✅ API Key SID configured
✅ API Key Secret configured
✅ Twilio Phone Number (once obtained)
✅ TwiML App SID (once created)
✅ TwiML App linked to phone number
✅ Functions deployed with credentials
✅ Security Rules updated in Firestore
```

---

## TESTING CREDENTIALS

### Test 1: Verify Twilio Account Access

Create a test Cloud Function:
```javascript
exports.testTwilioAuth = functions.https.onCall(async (data, context) => {
  const accountSid = process.env.TWILIO_ACCOUNT_SID;
  const authToken = process.env.TWILIO_AUTH_TOKEN;
  
  if (!accountSid || !authToken) {
    return { error: 'Credentials not found' };
  }
  
  const twilio = require('twilio')(accountSid, authToken);
  const account = await twilio.api.accounts(accountSid).fetch();
  
  return {
    status: 'Connected',
    accountName: account.friendlyName,
    accountSid: account.sid,
  };
});
```

Call this from your Flutter app to verify credentials work.

### Test 2: Verify API Key Authentication

```javascript
exports.testTwilioAPIKey = functions.https.onCall(async (data, context) => {
  const apiKeySid = process.env.TWILIO_API_KEY_SID;
  const apiKeySecret = process.env.TWILIO_API_KEY_SECRET;
  const accountSid = process.env.TWILIO_ACCOUNT_SID;
  
  const twilio = require('twilio')(accountSid, {
    username: apiKeySid,
    password: apiKeySecret,
  });
  
  return {
    status: 'API Key Auth Working',
    apiKeySid: apiKeySid,
  };
});
```

---

## SECURITY BEST PRACTICES

### 1. Regenerate Tokens Immediately (IMPORTANT!)

⚠️ **Your credentials are now exposed in this file.** You should:

1. Go to Twilio Console
2. **Regenerate your Auth Token**:
   - Account → Settings
   - Click "Generate New Token"
   - Save the new token
   - Update Firebase config with new token

3. **Regenerate your API Secret**:
   - API Keys → [Your key]
   - Click "Regenerate Secret"
   - Save the new secret
   - Update Firebase config with new secret

### 2. Restrict Twilio API Access

1. Go to Twilio Console → Account
2. Security → "API Key Restrictions"
3. Limit access to only needed APIs:
   - REST API (needed for calls)
   - Twilio Messaging (if using SMS)
   - Remove unused APIs

### 3. Monitor Twilio Usage

1. Set up billing alerts
2. Review usage monthly
3. Watch for unexpected charges (runaway calls)
4. Set account limits if needed

### 4. Limit Firebase Function Permissions

Ensure credentials are only accessible by your Cloud Functions, not exposed in client code.

---

## TROUBLESHOOTING

### "Credentials not set" Error

**Solution**:
1. Verify credentials are set in Firebase Console
2. Redeploy functions: `firebase deploy --only functions`
3. Wait 2-3 minutes for functions to reload
4. Test again

### "Invalid Twilio Credentials"

**Solution**:
1. Copy-paste credentials again (verify exact match)
2. Check for extra spaces or line breaks
3. Confirm credentials haven't been revoked
4. Test in Twilio Console directly

### "Authentication Failed"

**Solution**:
1. Verify Auth Token (not Account SID)
2. Check if token was regenerated elsewhere
3. Regenerate new token if needed

### "API Key Invalid"

**Solution**:
1. Confirm API Key SID (starts with `SK`)
2. Check API Secret hasn't expired
3. Regenerate API Key if needed

---

## FILE: .env (Local Development - DO NOT COMMIT)

If developing locally, create `.env` file:

```
TWILIO_ACCOUNT_SID=ACd7dcce3e738fbf9d9a82034861acaaab
TWILIO_AUTH_TOKEN=47ca268bc028414ad375a643719cc648
TWILIO_API_KEY_SID=SK910bee436ef1889fd0d927f4306f90fa
TWILIO_API_KEY_SECRET=DGaGFCoJPwy7EI21iwkDizOEkQaiNhMP
```

**Add to .gitignore**:
```
.env
.env.local
credentials.json
*-key.json
twilio-credentials.md
```

---

## NEXT IMMEDIATE ACTION

### Choose One Configuration Method:

**Option A: Firebase Console (Easiest)** ✅ RECOMMENDED
- Open Firebase Console
- Add 4 environment variables manually
- Time: 5-10 minutes

**Option B: Firebase CLI**
- Run 1 command in terminal
- Time: 3 minutes (if CLI working)

**Option C: Cloud Shell** (Most Reliable)
- Copy/paste commands in Google Cloud Shell
- Time: 15-20 minutes

**→ I recommend Option A (Firebase Console): Safe, visual, straightforward.**

---

## AFTER CREDENTIALS ARE SET

Once credentials are configured:
1. ✅ Deploy Cloud Functions
2. ✅ Create Twilio TwiML App
3. ✅ Link phone number to TwiML App
4. ✅ Test SOS calling on real device
5. ✅ Verify Firestore records created

---

**Configuration Ready**: February 6, 2026  
**Estimated Total Time**: 10-30 minutes depending on method  
**Status**: Ready to Deploy ✅
