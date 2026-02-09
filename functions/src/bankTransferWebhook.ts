import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';

const db = admin.firestore();

/**
 * Bank Transfer Webhook Handler
 * Endpoint: POST /api/webhooks/bank-transfer-verify
 * 
 * Purpose: Verify and process bank transfers for subscription payments
 * Expected payload from payment gateway or manual verification:
 * {
 *   transferReference: string,  // Transaction reference from Steve Finder
 *   userId: string,             // Firebase user ID
 *   amount: number,             // Amount transferred in NGN
 *   bankCode: string,           // Bank code (e.g., '057' for Zenith)
 *   transactionHash: string,    // HMAC verification (optional)
 * }
 */

interface BankTransferPayload {
  transferReference: string;
  userId: string;
  amount: number;
  bankCode: string;
  transactionHash?: string;
}

/**
 * HTTP Cloud Function to handle bank transfer verification
 * Validates transfer and upgrades user subscription
 */
export const verifyBankTransfer = functions.https.onRequest(
  async (req, res) => {
    // Enable CORS
    res.set('Access-Control-Allow-Origin', '*');
    res.set(
      'Access-Control-Allow-Methods',
      'GET, HEAD, OPTIONS, POST, PUT, DELETE'
    );
    res.set('Access-Control-Allow-Headers', 'Content-Type, Authorization');

    // Handle preflight
    if (req.method === 'OPTIONS') {
      res.status(204).send('');
      return;
    }

    // Only accept POST requests
    if (req.method !== 'POST') {
      res.status(405).json({error: 'Method not allowed'});
      return;
    }

    try {
      const payload = req.body as BankTransferPayload;

      // Validate payload
      if (
        !payload.transferReference ||
        !payload.userId ||
        !payload.amount ||
        !payload.bankCode
      ) {
        res.status(400).json({
          error: 'Missing required fields',
          required: [
            'transferReference',
            'userId',
            'amount',
            'bankCode',
          ],
        });
        return;
      }

      functions.logger.info(
        `Bank transfer verification requested: ${payload.transferReference}`
      );

      // Verify webhook secret if using one
      const webhookSecret = process.env['BANK_WEBHOOK_SECRET'];
      if (webhookSecret && payload.transactionHash) {
        // TODO: Implement HMAC verification if needed
        // const expectedHash = crypto
        //   .createHmac('sha256', webhookSecret)
        //   .update(transferReference + amount + userId)
        //   .digest('hex');
        // if (transactionHash !== expectedHash) {
        //   res.status(403).json({error: 'Invalid transaction hash'});
        //   return;
        // }
      }

      // Look up transaction in Firestore
      const paymentRef = db
        .collection('users')
        .doc(payload.userId)
        .collection('payments')
        .doc(payload.transferReference);

      const paymentDoc = await paymentRef.get();

      if (!paymentDoc.exists) {
        functions.logger.warn(
          `Payment not found: ${payload.transferReference}`
        );
        res.status(404).json({
          error: 'Payment not found',
          reference: payload.transferReference,
        });
        return;
      }

      const paymentData = paymentDoc.data();
      if (!paymentData) {
        functions.logger.error(
          `Payment data not found for ${payload.transferReference}`
        );
        res.status(404).json({
          error: 'Payment data not found',
          reference: payload.transferReference,
        });
        return;
      }

      // Validate amount matches
      if (Math.abs(paymentData.amount - payload.amount) > 0.01) {
        functions.logger.error(
          `Amount mismatch for ${payload.transferReference}: ` +
            `expected ${paymentData.amount}, got ${payload.amount}`
        );
        res.status(400).json({
          error: 'Amount mismatch',
          expected: paymentData.amount,
          received: payload.amount,
        });
        return;
      }

      // Check if already verified
      if (paymentData.status === 2) {
        // status 2 = completed
        res.status(200).json({
          message: 'Payment already verified',
          reference: payload.transferReference,
        });
        return;
      }

      // Update transaction status to completed
      await paymentRef.update({
        status: 2, // PaymentStatus.completed
        completedAt: admin.firestore.FieldValue.serverTimestamp(),
        verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        verificationMethod: 'bank_transfer_webhook',
      });

      // Upgrade user subscription
      const userRef = db.collection('users').doc(payload.userId);
      const userDoc = await userRef.get();

      if (userDoc.exists) {
        const userData = userDoc.data();
        if (userData) {

        // Map payment planTier to subscription level
        const planTierMap: {[key: number]: string} = {
          0: 'guardian', // Free
          1: 'protector', // Intermediate
          2: 'safeguard', // Premium
        };

        const newTier = planTierMap[paymentData.planTier] || 'guardian';

        // Update subscription
        await userRef.update({
          currentPlan: newTier,
          subscriptionStatus: 'active',
          subscriptionStartDate: admin.firestore.FieldValue.serverTimestamp(),
          subscriptionEndDate: getSubscriptionEndDate(newTier),
          lastPaymentDate: admin.firestore.FieldValue.serverTimestamp(),
          lastPaymentAmount: payload.amount,
          lastPaymentMethod: 'bank_transfer',
        });

        functions.logger.info(
          `Subscription upgraded for user ${payload.userId} to ${newTier}`
        );
        }
      }

      // Return success response
      res.status(200).json({
        success: true,
        message: 'Bank transfer verified successfully',
        reference: payload.transferReference,
        userId: payload.userId,
        plan: paymentData.planTier,
        verifiedAt: new Date().toISOString(),
      });
    } catch (error) {
      functions.logger.error('Bank transfer verification error:', error);
      res.status(500).json({
        error: 'Internal server error',
        message: error instanceof Error ? error.message : 'Unknown error',
      });
    }
  }
);

/**
 * Calculate subscription end date based on plan tier
 * All plans renew monthly
 */
function getSubscriptionEndDate(tier: string): admin.firestore.Timestamp {
  const endDate = new Date();

  switch (tier) {
    case 'protector':
    case 'safeguard':
      endDate.setMonth(endDate.getMonth() + 1);
      break;
    case 'guardian':
    default:
      // Free tier doesn't expire, but set to 1 year for tracking
      endDate.setFullYear(endDate.getFullYear() + 1);
      break;
  }

  return admin.firestore.Timestamp.fromDate(endDate);
}

/**
 * Verify bank transfer manually (for testing/fallback)
 * Can be called from app UI if automated webhook doesn't work
 */
export const manuallyVerifyBankTransfer = functions.https.onRequest(
  async (req, res) => {
    res.set('Access-Control-Allow-Origin', '*');
    res.set(
      'Access-Control-Allow-Methods',
      'GET, HEAD, OPTIONS, POST, PUT, DELETE'
    );
    res.set('Access-Control-Allow-Headers', 'Content-Type, Authorization');

    if (req.method === 'OPTIONS') {
      res.status(204).send('');
      return;
    }

    if (req.method !== 'POST') {
      res.status(405).json({error: 'Method not allowed'});
      return;
    }

    try {
      // Require authentication token
      const token = req.headers.authorization?.split(' ')[1];
      if (!token) {
        res.status(401).json({error: 'Unauthorized'});
        return;
      }

      // Verify Firebase token
      const decodedToken = await admin.auth().verifyIdToken(token);
      const userId = decodedToken.uid;

      const {transferReference} = req.body;

      if (!transferReference) {
        res.status(400).json({error: 'transferReference required'});
        return;
      }

      // Verify ownership
      const paymentRef = db
        .collection('users')
        .doc(userId)
        .collection('payments')
        .doc(transferReference);

      const paymentDoc = await paymentRef.get();

      if (!paymentDoc.exists) {
        res.status(404).json({error: 'Payment not found'});
        return;
      }

      // Update to completed
      await paymentRef.update({
        status: 2,
        completedAt: admin.firestore.FieldValue.serverTimestamp(),
        verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        verificationMethod: 'manual_verification',
      });

      // Upgrade subscription
      const userRef = db.collection('users').doc(userId);
      const paymentData = paymentDoc.data();
      if (!paymentData) {
        functions.logger.error(
          `Payment data not found for ${transferReference}`
        );
        res.status(404).json({
          error: 'Payment data not found',
          reference: transferReference,
        });
        return;
      }

      const planTierMap: {[key: number]: string} = {
        0: 'guardian',
        1: 'protector',
        2: 'safeguard',
      };

      const newTier = planTierMap[paymentData.planTier] || 'guardian';

      await userRef.update({
        currentPlan: newTier,
        subscriptionStatus: 'active',
        subscriptionStartDate: admin.firestore.FieldValue.serverTimestamp(),
        subscriptionEndDate: getSubscriptionEndDate(newTier),
      });

      res.status(200).json({
        success: true,
        message: 'Manual verification successful',
      });
    } catch (error) {
      functions.logger.error('Manual verification error:', error);
      res.status(500).json({error: 'Internal server error'});
    }
  }
);
