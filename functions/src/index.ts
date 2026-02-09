import * as admin from 'firebase-admin';

// Initialize Firebase Admin SDK
admin.initializeApp();

// Export Cloud Functions
export {
  verifyBankTransfer,
  manuallyVerifyBankTransfer,
} from './bankTransferWebhook';

// Re-export any other functions if they exist
// export { twilioSendSMS } from './twilio'; // Uncomment when ready
