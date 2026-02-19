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
exports.initiateSOSCall = functions.https.onCall(async (data, context) => {
  try {
    if (!context.auth) {
      throw new functions.https.HttpsError(
        'unauthenticated',
        'User must be authenticated'
      );
    }

    const { userId, contactPhoneNumber, contactName } = data;

    // Validate inputs
    if (!contactPhoneNumber || !contactName) {
      throw new functions.https.HttpsError(
        'invalid-argument',
        'contactPhoneNumber and contactName are required'
      );
    }

    // Get user details from Firestore
    const userDoc = await admin.firestore().collection('users').doc(userId).get();
    const userData = userDoc.data();

    if (!userData) {
      throw new functions.https.HttpsError('not-found', 'User not found');
    }

    // Make the call using Twilio
    try {
      const call = await twilioClient.calls.create({
        url: `${process.env.TWILIO_TWIML_URL}?userName=${encodeURIComponent(userData.fullName || userData.email)}&sosType=emergency`,
        to: contactPhoneNumber, // Number to call (emergency contact)
        from: TWILIO_PHONE_NUMBER, // Your Twilio number
        statusCallback: `${process.env.CLOUD_FUNCTION_URL}/sosCallStatus`,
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
          timestamp: admin.firestore.FieldValue.serverTimestamp(),
          status: 'initiated',
        });

      return {
        success: true,
        callSid: call.sid,
        message: `Calling ${contactName}...`,
      };
    } catch (twilioError) {
      console.error('Twilio call error:', twilioError);
      throw new functions.https.HttpsError(
        'internal',
        `Failed to initiate call: ${twilioError.message}`
      );
    }
  } catch (error) {
    console.error('Error in initiateSOSCall:', error);
    throw new functions.https.HttpsError('internal', error.message);
  }
});

/**
 * Initiate SOS calls to ALL emergency contacts
 * Batch process multiple calls
 */
exports.initiateSOSCallToAll = functions.https.onCall(async (data, context) => {
  try {
    if (!context.auth) {
      throw new functions.https.HttpsError(
        'unauthenticated',
        'User must be authenticated'
      );
    }

    const userId = data.userId;

    // Get user details
    const userDoc = await admin.firestore().collection('users').doc(userId).get();
    const userData = userDoc.data();

    // Get all emergency contacts
    const contactsSnapshot = await admin.firestore()
      .collection('users')
      .doc(userId)
      .collection('emergencyContacts')
      .get();

    if (contactsSnapshot.empty) {
      return {
        success: false,
        successCount: 0,
        message: 'No emergency contacts found',
      };
    }

    let successCount = 0;
    const callPromises = [];

    // Initiate calls to all contacts in parallel
    contactsSnapshot.docs.forEach((doc) => {
      const contact = doc.data();

      if (contact.phone) {
        const callPromise = twilioClient.calls
          .create({
            url: `${process.env.TWILIO_TWIML_URL}?userName=${encodeURIComponent(userData.fullName || userData.email)}&sosType=emergency`,
            to: contact.phone,
            from: TWILIO_PHONE_NUMBER,
            statusCallback: `${process.env.CLOUD_FUNCTION_URL}/sosCallStatus`,
            statusCallbackEvent: ['initiated', 'answered', 'completed'],
            timeout: 30,
          })
          .then((call) => {
            successCount++;
            console.log(`SOS call initiated to ${contact.name} (${contact.phone})`);

            // Record in Firestore
            admin.firestore().collection('sosAlerts').add({
              userId: userId,
              type: 'voice_call',
              recipientPhone: contact.phone,
              recipientName: contact.name,
              callSid: call.sid,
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

    return {
      success: successCount > 0,
      successCount: successCount,
      totalContacts: contactsSnapshot.size,
      results: results,
      message: `Emergency calls initiated to ${successCount} of ${contactsSnapshot.size} contacts`,
    };
  } catch (error) {
    console.error('Error in initiateSOSCallToAll:', error);
    throw new functions.https.HttpsError('internal', error.message);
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

// Export all functions
module.exports = {
  getTwilioToken,
  initiateSOSCall,
  initiateSOSCallToAll,
  sosCallStatus,
  handleIncomingSOSCall,
  getCallHistory,
};
