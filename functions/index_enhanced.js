// Firebase Cloud Functions for Steve Finder SOS Calling - ENHANCED VERSION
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

// ============== INITIALIZATION ==============
admin.initializeApp();

// Twilio credentials (from environment variables)
const TWILIO_ACCOUNT_SID = process.env.TWILIO_ACCOUNT_SID;
const TWILIO_AUTH_TOKEN = process.env.TWILIO_AUTH_TOKEN;
const TWILIO_PHONE_NUMBER = process.env.TWILIO_PHONE_NUMBER;
const TWILIO_API_KEY_SID = process.env.TWILIO_API_KEY_SID || process.env.TWILIO_API_KEY;
const TWILIO_API_KEY_SECRET = process.env.TWILIO_API_KEY_SECRET || process.env.TWILIO_API_SECRET;

if (!TWILIO_ACCOUNT_SID || !TWILIO_AUTH_TOKEN || !TWILIO_PHONE_NUMBER) {
  console.warn('⚠️ WARNING: Twilio credentials not fully configured');
}

const twilioClient = twilio(TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN);

// ============== CONCURRENCY & RATE LIMITING ==============
const SOS_CALL_QUEUE = {
  activeCallsPerUser: new Map(), // Track concurrent calls per user
  maxConcurrentCallsPerUser: 5,
  maxCallsPerHourPerUser: 24, // Max 24 SOS calls per hour per user
  userCallTimestamps: new Map(), // Track call times for rate limiting
};

/**
 * Check if user can make SOS calls (rate limiting)
 */
async function canMakeSOSCall(userId) {
  try {
    const now = Date.now();
    const oneHourAgo = now - 3600000; // 1 hour in milliseconds

    // Get user's call timestamps
    const userDoc = await admin.firestore().collection('users').doc(userId).get();
    if (!userDoc.exists) {
      return { allowed: false, reason: 'User not found' };
    }

    // Get recent SOS calls from Firestore
    const recentCalls = await admin
      .firestore()
      .collection('sosAlerts')
      .where('userId', '==', userId)
      .where('timestamp', '>', new admin.firestore.Timestamp.fromMillis(oneHourAgo))
      .get();

    if (recentCalls.size >= SOS_CALL_QUEUE.maxCallsPerHourPerUser) {
      return {
        allowed: false,
        reason: `Maximum ${SOS_CALL_QUEUE.maxCallsPerHourPerUser} calls per hour exceeded`,
      };
    }

    // Check concurrent calls
    const activeCalls = SOS_CALL_QUEUE.activeCallsPerUser.get(userId) || 0;
    if (activeCalls >= SOS_CALL_QUEUE.maxConcurrentCallsPerUser) {
      return {
        allowed: false,
        reason: `Maximum ${SOS_CALL_QUEUE.maxConcurrentCallsPerUser} concurrent calls exceeded`,
      };
    }

    return { allowed: true };
  } catch (error) {
    console.error('Error checking SOS call limits:', error);
    // Allow the call even if rate limiting check fails
    return { allowed: true };
  }
}

/**
 * Validate phone number format
 */
function isValidPhoneNumber(phone) {
  // Basic validation: should have at least 10 digits
  const digitsOnly = phone.replace(/\D/g, '');
  return digitsOnly.length >= 10;
}

/**
 * Retry logic with exponential backoff
 */
async function retryWithBackoff(fn, maxRetries = 3) {
  let lastError;

  for (let attempt = 0; attempt < maxRetries; attempt++) {
    try {
      return await fn();
    } catch (error) {
      lastError = error;
      const delayMs = Math.pow(2, attempt) * 1000; // 1s, 2s, 4s
      console.log(
        `Attempt ${attempt + 1} failed. Retrying in ${delayMs}ms...`
      );
      await new Promise((resolve) => setTimeout(resolve, delayMs));
    }
  }

  throw lastError;
}

// ============== CORE FUNCTIONS ==============

/**
 * Initiate SOS call to a single emergency contact with retry logic and rate limiting
 */
exports.initiateSOSCall = functions
  .region('us-central1')
  .runWith({ timeoutSeconds: 60, memory: '256MB' })
  .https.onRequest(async (req, res) => {
    res.set('Access-Control-Allow-Origin', '*');
    res.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.set('Access-Control-Allow-Headers', 'Content-Type, Authorization');

    if (req.method === 'OPTIONS') {
      return res.status(204).send('');
    }

    const startTime = Date.now();
    let callSid = null;

    try {
      const { data } = req.body;
      const { userId, contactPhoneNumber, contactName, latitude, longitude } =
        data || {};

      // ========== INPUT VALIDATION ==========
      const validation = validateSOSCallInput({
        userId,
        contactPhoneNumber,
        contactName,
      });

      if (!validation.valid) {
        return res.status(400).json({
          success: false,
          message: validation.error,
        });
      }

      // ========== RATE LIMITING CHECK ==========
      const rateLimitResult = await canMakeSOSCall(userId);
      if (!rateLimitResult.allowed) {
        return res.status(429).json({
          success: false,
          message: rateLimitResult.reason,
          retryAfter: 60, // Suggest retry in 60 seconds
        });
      }

      // Increment active calls counter
      const activeCalls = (SOS_CALL_QUEUE.activeCallsPerUser.get(userId) || 0) + 1;
      SOS_CALL_QUEUE.activeCallsPerUser.set(userId, activeCalls);

      // ========== GET USER DATA ==========
      const userDoc = await admin
        .firestore()
        .collection('users')
        .doc(userId)
        .get();
      const userData = userDoc.exists ? userDoc.data() : {};
      const userName =
        userData?.fullName || userData?.displayName || userData?.email || 'Steve Finder User';

      // ========== CREATE SOS RECORD (BEFORE CALL) ==========
      const sosRecord = {
        userId: userId,
        type: 'voice_call',
        recipientPhone: contactPhoneNumber,
        recipientName: contactName,
        latitude: latitude || null,
        longitude: longitude || null,
        userName: userName,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        status: 'pending',
        retryCount: 0,
        createdAt: new Date().toISOString(),
      };

      const sosDocRef = await admin
        .firestore()
        .collection('sosAlerts')
        .add(sosRecord);

      callSid = null; // Will update when we get it

      // ========== MAKE THE CALL WITH RETRY ==========
      const call = await retryWithBackoff(async () => {
        return await twilioClient.calls.create({
          url: `https://us-central1-steve-finder.cloudfunctions.net/handleIncomingSOSCall?userName=${encodeURIComponent(
            userName
          )}&sosType=emergency&sosRecordId=${sosDocRef.id}`,
          to: contactPhoneNumber,
          from: TWILIO_PHONE_NUMBER,
          statusCallback: `https://us-central1-steve-finder.cloudfunctions.net/sosCallStatus`,
          statusCallbackEvent: ['initiated', 'answered', 'completed'],
          timeout: 30,
        });
      }, 2);

      callSid = call.sid;

      console.log(
        `✓ SOS call initiated: ${callSid} to ${contactName} (${contactPhoneNumber})`
      );

      // ========== UPDATE SOS RECORD WITH CALL SID ==========
      await sosDocRef.update({
        callSid: callSid,
        status: 'initiated',
        initiatedAt: new Date().toISOString(),
        initiationTimeMs: Date.now() - startTime,
      });

      // ========== SUCCESS RESPONSE ==========
      return res.json({
        success: true,
        callSid: callSid,
        sosRecordId: sosDocRef.id,
        message: `Calling ${contactName}...`,
        duration: Date.now() - startTime,
      });
    } catch (error) {
      console.error('❌ Error in initiateSOSCall:', error);

      // Try to update SOS record with failure status
      try {
        if (callSid) {
          await admin
            .firestore()
            .collection('sosAlerts')
            .where('callSid', '==', callSid)
            .limit(1)
            .get()
            .then((snap) => {
              if (!snap.empty) {
                snap.docs[0].ref.update({
                  status: 'failed',
                  error: error.message,
                  failedAt: new Date().toISOString(),
                });
              }
            });
        }
      } catch (updateError) {
        console.error('Error updating failed SOS record:', updateError);
      }

      // ========== ERROR RESPONSE ==========
      const statusCode = error.message.includes('rate limit')
        ? 429
        : error.message.includes('invalid')
          ? 400
          : 500;

      return res.status(statusCode).json({
        success: false,
        message: `Failed to initiate call: ${error.message}`,
        duration: Date.now() - startTime,
      });
    } finally {
      // Decrement active calls counter
      const userId = req.body?.data?.userId;
      if (userId) {
        const activeCalls = (SOS_CALL_QUEUE.activeCallsPerUser.get(userId) ||
          1) - 1;
        if (activeCalls <= 0) {
          SOS_CALL_QUEUE.activeCallsPerUser.delete(userId);
        } else {
          SOS_CALL_QUEUE.activeCallsPerUser.set(userId, activeCalls);
        }
      }
    }
  });

/**
 * Validate SOS call input
 */
function validateSOSCallInput({ userId, contactPhoneNumber, contactName }) {
  if (!userId || userId.trim().length === 0) {
    return { valid: false, error: 'userId is required' };
  }

  if (!contactPhoneNumber || contactPhoneNumber.trim().length === 0) {
    return { valid: false, error: 'contactPhoneNumber is required' };
  }

  if (!isValidPhoneNumber(contactPhoneNumber)) {
    return {
      valid: false,
      error: 'contactPhoneNumber must have at least 10 digits',
    };
  }

  if (!contactName || contactName.trim().length === 0) {
    return { valid: false, error: 'contactName is required' };
  }

  if (contactName.length > 100) {
    return { valid: false, error: 'contactName is too long (max 100 chars)' };
  }

  return { valid: true };
}

/**
 * Initiate SOS calls to ALL emergency contacts with concurrency management
 */
exports.initiateSOSCallToAll = functions
  .region('us-central1')
  .runWith({ timeoutSeconds: 120, memory: '512MB' })
  .https.onRequest(async (req, res) => {
    res.set('Access-Control-Allow-Origin', '*');
    res.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.set('Access-Control-Allow-Headers', 'Content-Type, Authorization');

    if (req.method === 'OPTIONS') {
      return res.status(204).send('');
    }

    try {
      const { data } = req.body;
      const { userId, latitude, longitude, emergencyContacts } = data || {};

      if (!userId || userId.trim().length === 0) {
        return res.status(400).json({
          success: false,
          message: 'userId is required',
        });
      }

      // Rate limiting check
      const rateLimitResult = await canMakeSOSCall(userId);
      if (!rateLimitResult.allowed) {
        return res.status(429).json({
          success: false,
          message: rateLimitResult.reason,
        });
      }

      // Get user details
      const userDoc = await admin
        .firestore()
        .collection('users')
        .doc(userId)
        .get();
      const userData = userDoc.exists ? userDoc.data() : {};
      const userName =
        userData?.fullName || userData?.displayName || userData?.email || 'Steve Finder User';

      // Get emergency contacts
      let contacts = emergencyContacts || [];

      if (!contacts || contacts.length === 0) {
        const contactsSnapshot = await admin
          .firestore()
          .collection('users')
          .doc(userId)
          .collection('emergencyContacts')
          .limit(10) // Max 10 concurrent calls
          .get();

        contacts = contactsSnapshot.docs.map((doc) => ({
          id: doc.id,
          name: doc.data().name || 'Unknown',
          phone: doc.data().phone || '',
          enabled: doc.data().enabled !== false, // Default to enabled
        }));
      }

      // Filter valid contacts
      const validContacts = contacts.filter(
        (c) => c.enabled !== false && isValidPhoneNumber(c.phone)
      );

      if (!validContacts || validContacts.length === 0) {
        return res.json({
          success: false,
          successCount: 0,
          totalContacts: 0,
          validContacts: 0,
          message: 'No valid emergency contacts found',
        });
      }

      // Increment active calls
      SOS_CALL_QUEUE.activeCallsPerUser.set(
        userId,
        (SOS_CALL_QUEUE.activeCallsPerUser.get(userId) || 0) + validContacts.length
      );

      try {
        const results = [];
        let successCount = 0;

        // Limit to 10 concurrent calls to avoid overwhelming Twilio
        const MAX_CONCURRENT = 10;
        for (let i = 0; i < validContacts.length; i += MAX_CONCURRENT) {
          const batch = validContacts.slice(i, i + MAX_CONCURRENT);

          const batchPromises = batch.map((contact) =>
            initiateCallWithTracking(
              userId,
              userName,
              contact,
              latitude,
              longitude
            )
              .then((callData) => {
                successCount++;
                return { success: true, ...callData };
              })
              .catch((error) => ({
                success: false,
                contactName: contact.name,
                error: error.message,
              }))
          );

          const batchResults = await Promise.all(batchPromises);
          results.push(...batchResults);
        }

        return res.json({
          success: successCount > 0,
          successCount: successCount,
          totalContacts: contacts.length,
          validContacts: validContacts.length,
          results: results,
          message: `Emergency calls initiated to ${successCount} of ${validContacts.length} valid contacts`,
        });
      } finally {
        // Decrement active calls
        const activeCalls = (SOS_CALL_QUEUE.activeCallsPerUser.get(userId) ||
          0) - validContacts.length;
        if (activeCalls <= 0) {
          SOS_CALL_QUEUE.activeCallsPerUser.delete(userId);
        } else {
          SOS_CALL_QUEUE.activeCallsPerUser.set(userId, activeCalls);
        }
      }
    } catch (error) {
      console.error('❌ Error in initiateSOSCallToAll:', error);
      return res.status(500).json({
        success: false,
        message: error.message,
      });
    }
  });

/**
 * Helper: Initiate call with tracking
 */
async function initiateCallWithTracking(
  userId,
  userName,
  contact,
  latitude,
  longitude
) {
  const sosRecord = {
    userId: userId,
    type: 'voice_call',
    recipientPhone: contact.phone,
    recipientName: contact.name,
    contactId: contact.id,
    latitude: latitude || null,
    longitude: longitude || null,
    userName: userName,
    timestamp: admin.firestore.FieldValue.serverTimestamp(),
    status: 'pending',
  };

  const sosDocRef = await admin
    .firestore()
    .collection('sosAlerts')
    .add(sosRecord);

  const call = await retryWithBackoff(async () => {
    return await twilioClient.calls.create({
      url: `https://us-central1-steve-finder.cloudfunctions.net/handleIncomingSOSCall?userName=${encodeURIComponent(
        userName
      )}&sosType=emergency&sosRecordId=${sosDocRef.id}`,
      to: contact.phone,
      from: TWILIO_PHONE_NUMBER,
      statusCallback: `https://us-central1-steve-finder.cloudfunctions.net/sosCallStatus`,
      statusCallbackEvent: ['initiated', 'answered', 'completed'],
      timeout: 30,
    });
  }, 2);

  await sosDocRef.update({
    callSid: call.sid,
    status: 'initiated',
  });

  console.log(
    `✓ Call ${call.sid} to ${contact.name} (${contact.phone})`
  );

  return {
    callSid: call.sid,
    contactName: contact.name,
    sosRecordId: sosDocRef.id,
  };
}

/**
 * Handle SOS call status callbacks from Twilio
 */
exports.sosCallStatus = functions
  .region('us-central1')
  .https.onRequest(async (req, res) => {
    try {
      const {
        CallSid,
        CallStatus,
        From,
        To,
        CallDuration,
      } = req.body;

      console.log(`📞 Call ${CallSid} status: ${CallStatus}`);

      // Update call status in Firestore
      const alertsSnapshot = await admin
        .firestore()
        .collection('sosAlerts')
        .where('callSid', '==', CallSid)
        .limit(1)
        .get();

      if (!alertsSnapshot.empty) {
        const alertDoc = alertsSnapshot.docs[0];

        const updateData = {
          callStatus: CallStatus,
          lastStatusUpdate: new Date().toISOString(),
        };

        if (CallStatus === 'completed' && CallDuration) {
          updateData.callDuration = parseInt(CallDuration);
          updateData.status = 'completed';
          updateData.completedAt = new Date().toISOString();
        } else if (CallStatus === 'answered') {
          updateData.status = 'answered';
          updateData.answeredAt = new Date().toISOString();
        } else if (CallStatus === 'failed' || CallStatus === 'busy' || CallStatus === 'no-answer') {
          updateData.status = 'failed';
          updateData.failureReason = CallStatus;
          updateData.failedAt = new Date().toISOString();
        }

        await alertDoc.ref.update(updateData);
        console.log(`✓ Updated SOS record ${alertDoc.id} with status ${CallStatus}`);
      }

      res.status(200).send('Call status recorded');
    } catch (error) {
      console.error('❌ Error handling call status:', error);
      res.status(500).send('Error recording call status');
    }
  });

/**
 * Get SOS call metrics and status
 */
exports.getSOSMetrics = functions
  .region('us-central1')
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError(
        'unauthenticated',
        'User must be authenticated'
      );
    }

    const userId = context.auth.uid;

    try {
      const now = Date.now();
      const oneHourAgo = now - 3600000;

      // Get calls in last hour
      const recentCalls = await admin
        .firestore()
        .collection('sosAlerts')
        .where('userId', '==', userId)
        .where('timestamp', '>', new admin.firestore.Timestamp.fromMillis(oneHourAgo))
        .get();

      const metrics = {
        callsInLastHour: recentCalls.size,
        callsRemaining:
          Math.max(0, SOS_CALL_QUEUE.maxCallsPerHourPerUser - recentCalls.size),
        maxCallsPerHour: SOS_CALL_QUEUE.maxCallsPerHourPerUser,
        activeCalls: SOS_CALL_QUEUE.activeCallsPerUser.get(userId) || 0,
        maxConcurrentCalls: SOS_CALL_QUEUE.maxConcurrentCallsPerUser,
      };

      return metrics;
    } catch (error) {
      console.error('Error getting SOS metrics:', error);
      throw new functions.https.HttpsError('internal', error.message);
    }
  });

console.log('✓ Cloud Functions loaded with concurrency management and rate limiting');
module.exports.getTwilioToken = exports.getTwilioToken;
module.exports.initiateSOSCall = exports.initiateSOSCall;
module.exports.initiateSOSCallToAll = exports.initiateSOSCallToAll;
module.exports.sosCallStatus = exports.sosCallStatus;
module.exports.getSOSMetrics = exports.getSOSMetrics;
