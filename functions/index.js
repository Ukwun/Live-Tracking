// Firebase Cloud Functions for Steve Finder SOS Calling
// Deploy these functions using: firebase deploy --only functions
// Requires: npm install twilio firebase-functions firebase-admin

const functions = require('firebase-functions');
const admin = require('firebase-admin');
const twilio = require('twilio');

// Load environment variables from .env.local if available (for local development)
try {
  require('dotenv').config({ path: __dirname + '/.env.local' });
} catch (e) {
  // dotenv not installed - OK, will use environment variables
}

// Initialize Firebase Admin SDK
admin.initializeApp();

// Twilio credentials (from environment variables)
// Set via: firebase functions:config:set or environment variables
const TWILIO_ACCOUNT_SID = process.env.TWILIO_ACCOUNT_SID;
const TWILIO_AUTH_TOKEN = process.env.TWILIO_AUTH_TOKEN;
const TWILIO_PHONE_NUMBER = process.env.TWILIO_PHONE_NUMBER; // Your Twilio number
const TWILIO_API_KEY_SID = process.env.TWILIO_API_KEY_SID || process.env.TWILIO_API_KEY;
const TWILIO_API_KEY_SECRET = process.env.TWILIO_API_KEY_SECRET || process.env.TWILIO_API_SECRET;

// Validate credentials on startup
if (!TWILIO_ACCOUNT_SID || !TWILIO_AUTH_TOKEN || !TWILIO_PHONE_NUMBER) {
  console.warn('⚠️ WARNING: Twilio credentials not fully configured. SOS calling will not work until credentials are set.');
  console.warn('Set via: firebase functions:config:set twilio.account_sid="..." twilio.auth_token="..." twilio.phone_number="..."');
}

const twilioClient = twilio(TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN);

/**
 * Get Twilio access token for establishing peer-to-peer connections
 * Used for WebRTC / programmable voice
 */
exports.getTwilioToken = functions.https.onCall(async (data, context) => {
  try {
    // Verify user is authenticated
    if (!context.auth) {
      throw new functions.https.HttpsError(
        'unauthenticated',
        'User must be authenticated'
      );
    }

    const identity = data.identity;
    const AccessToken = twilio.jwt.AccessToken;
    const VoiceGrant = AccessToken.VoiceGrant;

    const voiceGrant = new VoiceGrant({
      outgoingApplicationSid: process.env.TWILIO_TWIML_APP_SID,
      incomingAllow: true,
    });

    const token = new AccessToken(
      TWILIO_ACCOUNT_SID,
      TWILIO_API_KEY,
      TWILIO_API_SECRET
    );

    token.addGrant(voiceGrant);
    token.identity = identity;

    return {
      token: token.toJwt(),
    };
  } catch (error) {
    console.error('Error generating token:', error);
    throw new functions.https.HttpsError('internal', error.message);
  }
});

/**
 * Initiate SOS call to a single emergency contact
 * This function makes a programmatic call using Twilio
 */
exports.initiateSOSCall = functions.https.onRequest(async (req, res) => {
  // Set CORS headers
  res.set('Access-Control-Allow-Origin', '*');
  res.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.set('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  
  // Handle preflight requests
  if (req.method === 'OPTIONS') {
    return res.status(204).send('');
  }

  try {
    // Parse request body
    const { data } = req.body;
    const { userId, contactPhoneNumber, contactName, latitude, longitude } = data || {};

    // Validate inputs
    if (!userId || !contactPhoneNumber || !contactName) {
      return res.status(400).json({
        success: false,
        message: 'userId, contactPhoneNumber, and contactName are required',
      });
    }

    // Get user details from Firestore
    const userDoc = await admin.firestore().collection('users').doc(userId).get();
    const userData = userDoc.exists ? userDoc.data() : {};
    const userName = userData?.fullName || userData?.displayName || userData?.email || 'Steve Finder User';

    // Make the call using Twilio
    try {
      const call = await twilioClient.calls.create({
        url: `https://us-central1-steve-finder.cloudfunctions.net/handleIncomingSOSCall?userName=${encodeURIComponent(userName)}&sosType=emergency`,
        to: contactPhoneNumber,
        from: TWILIO_PHONE_NUMBER,
        statusCallback: `https://us-central1-steve-finder.cloudfunctions.net/sosCallStatus`,
        statusCallbackEvent: ['initiated', 'answered', 'completed'],
        timeout: 30,
      });

      console.log(`SOS call initiated to ${contactName} (${contactPhoneNumber})`);

      // Record the call attempt in Firestore
      await admin.firestore()
        .collection('sosAlerts')
        .add({
          userId: userId,
          type: 'voice_call',
          recipientPhone: contactPhoneNumber,
          recipientName: contactName,
          callSid: call.sid,
          latitude: latitude || null,
          longitude: longitude || null,
          timestamp: admin.firestore.FieldValue.serverTimestamp(),
          status: 'initiated',
        });

      return res.json({
        success: true,
        callSid: call.sid,
        message: `Calling ${contactName}...`,
      });
    } catch (twilioError) {
      console.error('Twilio call error:', twilioError);
      return res.status(500).json({
        success: false,
        message: `Failed to initiate call: ${twilioError.message}`,
      });
    }
  } catch (error) {
    console.error('Error in initiateSOSCall:', error);
    return res.status(500).json({
      success: false,
      message: error.message,
    });
  }
});

/**
 * Initiate SOS calls to ALL emergency contacts
 * Batch process multiple calls
 */
exports.initiateSOSCallToAll = functions.https.onRequest(async (req, res) => {
  // Set CORS headers
  res.set('Access-Control-Allow-Origin', '*');
  res.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.set('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  
  // Handle preflight requests
  if (req.method === 'OPTIONS') {
    return res.status(204).send('');
  }

  try {
    // Parse request body
    const { data } = req.body;
    const { userId, latitude, longitude, emergencyContacts } = data || {};

    // Validate inputs
    if (!userId) {
      return res.status(400).json({
        success: false,
        message: 'userId is required',
      });
    }

    const actualUserId = userId;

    // Get user details (safely handle if document doesn't exist)
    const userDoc = await admin.firestore().collection('users').doc(userId).get();
    const userData = userDoc.exists ? userDoc.data() : {};
    const userName = userData?.fullName || userData?.displayName || userData?.email || 'Steve Finder User';

    // Use emergency contacts from request body, or fallback to Firestore query
    let contacts = emergencyContacts || [];
    
    if (!contacts || contacts.length === 0) {
      // Fallback: Get all emergency contacts from Firestore if not provided in request
      const contactsSnapshot = await admin.firestore()
        .collection('users')
        .doc(userId)
        .collection('emergencyContacts')
        .get();

      contacts = contactsSnapshot.docs.map(doc => ({
        id: doc.id,
        name: doc.data().name || 'Unknown',
        phone: doc.data().phone || '',
      }));
    }

    if (!contacts || contacts.length === 0) {
      return res.json({
        success: false,
        successCount: 0,
        totalContacts: 0,
        message: 'No emergency contacts found',
      });
    }

    let successCount = 0;
    const callPromises = [];

    // Initiate calls to all contacts in parallel
    contacts.forEach((contact) => {
      if (contact.phone) {
        const callPromise = twilioClient.calls
          .create({
            url: `https://us-central1-steve-finder.cloudfunctions.net/handleIncomingSOSCall?userName=${encodeURIComponent(userName)}&sosType=emergency`,
            to: contact.phone,
            from: TWILIO_PHONE_NUMBER,
            statusCallback: `https://us-central1-steve-finder.cloudfunctions.net/sosCallStatus`,
            statusCallbackEvent: ['initiated', 'answered', 'completed'],
            timeout: 30,
          })
          .then((call) => {
            successCount++;
            console.log(`SOS call initiated to ${contact.name} (${contact.phone})`);

            // Record in Firestore
            admin.firestore().collection('sosAlerts').add({
              userId: actualUserId,
              type: 'voice_call',
              recipientPhone: contact.phone,
              recipientName: contact.name,
              callSid: call.sid,
              latitude: latitude || null,
              longitude: longitude || null,
              timestamp: admin.firestore.FieldValue.serverTimestamp(),
              status: 'initiated',
            });

            return { success: true, contact: contact.name };
          })
          .catch((error) => {
            console.error(`Failed to call ${contact.name}:`, error);
            return { success: false, contact: contact.name, error: error.message };
          });

        callPromises.push(callPromise);
      }
    });

    // Wait for all calls to initiate
    const results = await Promise.all(callPromises);

    return res.json({
      success: successCount > 0,
      successCount: successCount,
      totalContacts: contacts.length,
      results: results,
      message: `Emergency calls initiated to ${successCount} of ${contacts.length} contacts`,
    });
  } catch (error) {
    console.error('Error in initiateSOSCallToAll:', error);
    return res.status(500).json({
      success: false,
      message: error.message,
    });
  }
});

/**
 * Handle SOS call status callbacks from Twilio
 * Tracks call progress in Firestore
 */
exports.sosCallStatus = functions.https.onRequest(async (req, res) => {
  try {
    const { CallSid, CallStatus, From, To } = req.body;

    console.log(`Call ${CallSid} status: ${CallStatus}`);

    // Update call status in Firestore
    const alertsSnapshot = await admin.firestore()
      .collection('sosAlerts')
      .where('callSid', '==', CallSid)
      .limit(1)
      .get();

    if (!alertsSnapshot.empty) {
      const alertDoc = alertsSnapshot.docs[0];
      await alertDoc.ref.update({
        status: CallStatus,
        lastUpdate: admin.firestore.FieldValue.serverTimestamp(),
      });

      // If call was answered, log it
      if (CallStatus === 'answered') {
        console.log(`SOS call answered: ${CallSid}`);
        await alertDoc.ref.update({
          answered: true,
          answeredTime: admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      // If call completed, finalize it
      if (CallStatus === 'completed') {
        console.log(`SOS call completed: ${CallSid}`);
        await alertDoc.ref.update({
          completed: true,
          completedTime: admin.firestore.FieldValue.serverTimestamp(),
        });
      }
    }

    // Send TwiML response to Twilio
    const twiml = new twilio.twiml.VoiceResponse();
    twiml.say('Emergency alert from Steve Finder.');
    res.type('text/xml');
    res.send(twiml.toString());
  } catch (error) {
    console.error('Error in sosCallStatus:', error);
    res.status(500).send('Error processing call status');
  }
});

/**
 * Handle incoming SOS calls (when emergency contact receives SOS call)
 * Generates TwiML response for the incoming call
 */
exports.handleIncomingSOSCall = functions.https.onRequest(async (req, res) => {
  try {
    const { userName, sosType } = req.query;

    const twiml = new twilio.twiml.VoiceResponse();

    // Provide caller information
    if (sosType === 'emergency') {
      twiml.say(
        `You are receiving an emergency SOS call from ${userName || 'someone'} for assistance.`
      );
    } else {
      twiml.say(`You are receiving a call from ${userName || 'someone'}.`);
    }

    // Allow recipient to accept/reject
    twiml.gather({
      numDigits: 1,
      action: '/handleIncomingSOSCallAction',
      method: 'POST',
    }).say('Press 1 to accept, 2 to decline.');

    res.type('text/xml');
    res.send(twiml.toString());
  } catch (error) {
    console.error('Error in handleIncomingSOSCall:', error);
    res.status(500).send('Error handling incoming call');
  }
});

/**
 * Get call history for a user
 * Used to display SOS alert history with call details
 */
exports.getCallHistory = functions.https.onCall(async (data, context) => {
  try {
    if (!context.auth) {
      throw new functions.https.HttpsError(
        'unauthenticated',
        'User must be authenticated'
      );
    }

    const { userId, limit = 50 } = data;

    if (userId !== context.auth.uid) {
      throw new functions.https.HttpsError(
        'permission-denied',
        'Cannot access other users data'
      );
    }

    const snapshot = await admin.firestore()
      .collection('sosAlerts')
      .where('userId', '==', userId)
      .where('type', '==', 'voice_call')
      .orderBy('timestamp', 'desc')
      .limit(limit)
      .get();

    const history = snapshot.docs.map((doc) => ({
      id: doc.id,
      ...doc.data(),
    }));

    return { history };
  } catch (error) {
    console.error('Error in getCallHistory:', error);
    throw new functions.https.HttpsError('internal', error.message);
  }
});
