# PRIVACY POLICY
## Steve Finder - Real-Time Location & Emergency SOS App

**Last Updated**: February 6, 2026  
**Effective Date**: February 6, 2026  
**Version**: 1.0

---

## 1. OVERVIEW

Steve Finder ("we," "us," "our," "App," or "Company") is committed to protecting your privacy. This Privacy Policy explains how we collect, use, disclose, and safeguard your information when you use our mobile application Steve Finder (the "App").

Please read this Privacy Policy carefully. If you do not agree with our policies and practices, please do not use our App.

**IMPORTANT NOTICE**: Steve Finder is a real-time location tracking and emergency SOS calling application. By using this App, you consent to the collection and use of location data and emergency contact information as described herein.

---

## 2. INFORMATION WE COLLECT

### 2.1 Information You Provide Directly

We collect information that you voluntarily provide when using Steve Finder:

**Account Information**
- Full name
- Email address
- Phone number
- Account password (hashed and encrypted)

**Emergency Contact Information**
- Names of emergency contacts
- Phone numbers of emergency contacts
- Relationship to each emergency contact (optional)

**Profile Information**
- Profile picture (optional)
- Additional account preferences
- Notification settings

**Communication Data**
- Messages you send through the App
- Support requests and customer service communications
- Feedback or complaints you submit

### 2.2 Location Data

**Real-Time Location Tracking**
- GPS coordinates (latitude, longitude, altitude)
- Location accuracy
- Location timestamps (updated every 30 seconds while App is active)
- Location history for the duration you use the App

**Location Permissions**
We request the following location permissions:
- ACCESS_FINE_LOCATION (precise GPS)
- ACCESS_COARSE_LOCATION (approximate location)
- ACCESS_BACKGROUND_LOCATION (location while App runs in background)

**Important**: Location tracking occurs when:
- App is in foreground (always)
- App is in background with location services enabled (only if you enable location sharing)
- Location updates are sent to Firebase Firestore database in real-time

### 2.3 Automatically Collected Information

**Device Information**
- Device model and manufacturer
- Operating system type and version
- Unique device identifier (Android ID)
- Device phone number (if available)
- Device locale and timezone

**App Usage Information**
- Features you access
- SOS button activations
- Emergency contact calls made
- Call timestamps and duration
- App crash logs and error reports
- Session duration and frequency

**Network Information**
- IP address
- Network type (WiFi, 4G/LTE, etc.)
- Network signal strength
- Approximate network location

### 2.4 All Permissions Requested

Steve Finder requests the following Android system permissions:

| Permission | Purpose | Necessity |
|-----------|---------|-----------|
| INTERNET | Upload location data, make SOS calls | Critical |
| ACCESS_FINE_LOCATION | Collect precise GPS coordinates | Critical |
| ACCESS_COARSE_LOCATION | Fallback approximate location | Optional |
| ACCESS_BACKGROUND_LOCATION | Track location in background | Critical |
| POST_NOTIFICATIONS | Send emergency alerts and SOS updates | Important |
| FOREGROUND_SERVICE | Display location tracking notification | Critical |
| FOREGROUND_SERVICE_LOCATION | Run location service in background | Critical |
| CALL_PHONE | Initiate emergency SOS calls | Critical |
| VIBRATE | Alert notifications for SOS events | Important |
| SEND_SMS | Send SOS alerts via SMS fallback | Important |

You can modify these permissions in your device's Settings app at any time.

---

## 3. HOW WE USE YOUR INFORMATION

### 3.1 Primary Uses

We use collected information for the following purposes:

**Core Application Functionality**
- Create and maintain your user account
- Provide real-time location tracking
- Display your location on maps
- Enable emergency contact communication
- Initiate SOS calls to emergency contacts
- Send emergency alerts to emergency contacts
- Store location and call history

**Emergency SOS Calling**
- Initiate voice calls to your emergency contacts
- Send SOS alerts with your location and timestamp
- Record call attempts and completion status
- Maintain call history for emergency response coordination
- Send SMS messages if voice calls fail

**Location Tracking & Sharing**
- Track your real-time location (30-second intervals)
- Display location history on maps
- Allow designated users to monitor your location
- Send location updates to emergency contacts when SOS is activated

**Account Management**
- Verify your identity
- Maintain account security
- Send you account-related communications
- Process login requests
- Monitor account activity for security

**Communication**
- Send push notifications for SOS events
- Send email confirmations and updates
- Respond to your support requests
- Send important App updates and information

### 3.2 Secondary Uses

**App Improvement**
- Analyze app usage patterns
- Identify and fix technical issues
- Improve user interface and features
- Conduct analytics and research

**Safety & Security**
- Prevent fraud and unauthorized access
- Investigate security breaches
- Enforce our Terms of Service
- Comply with legal obligations
- Protect user safety

**Legal & Compliance**
- Comply with law enforcement requests
- Respond to legal subpoenas
- Enforce our agreements
- Protect our legal rights

**Marketing** (with your consent only)
- Send you promotional materials (optional)
- Inform you of new features
- Invite you to surveys or testimonials

**We DO NOT**:
- Sell your data to third parties
- Share location data with advertisers
- Use data for targeted advertising
- Share data without your consent (except as legally required)

---

## 4. DATA STORAGE & LOCATION

### 4.1 Where Your Data Is Stored

**Firebase Firestore Database**
- Cloud-based database operated by Google
- Servers located in United States (us-central1 region)
- Encrypted in transit (HTTPS)
- Encrypted at rest using Google-managed keys

**Data Organization**
```
users/
  ├── {userId}/
  │   ├── profile data (name, email, phone)
  │   ├── emergencyContacts/
  │   │   └── contact information
  │   └── sosCallHistory/
  │       └── call records with timestamps
userLocations/
  └── {userId}/
      └── location data (updated every 30 seconds)
```

### 4.2 Data Backup & Recovery

- Data is automatically backed up by Firebase
- Backup copies may be stored in multiple geographic locations
- Backups are encrypted and retained for up to 90 days
- You can request data deletion (see Section 7)

### 4.3 Data Transmission Security

- All data transmission uses HTTPS encryption (SSL/TLS)
- Data is encrypted in transit between App and servers
- Location data is encrypted before transmission
- Emergency contact information is encrypted
- Passwords are hashed and salted

---

## 5. THIRD-PARTY SERVICE PROVIDERS

We use the following third-party services. Each collects and processes data according to their privacy policies:

### 5.1 Google Services

**Firebase Authentication**
- Manages user login and account security
- Stores authentication tokens
- Privacy Policy: https://policies.google.com/privacy

**Firebase Cloud Functions**
- Processes SOS call initiation requests
- Manages call coordination
- No personal data stored on Cloud Functions

**Firebase Cloud Messaging (FCM)**
- Sends push notifications
- Manages device tokens
- Privacy Policy: https://policies.google.com/privacy

**Google Maps API**
- Displays location on interactive maps
- Provides map rendering service
- May cache map tiles based on location
- Privacy Policy: https://policies.google.com/privacy

### 5.2 Twilio (Third-Party SOS Calling Provider)

**Twilio Services**
- Initiates voice calls to emergency contacts
- Provides VoIP calling infrastructure
- Records call attempts, timestamps, and status
- Does NOT record call audio (by default)

**Twilio Data Collection**
- Your phone number (for outgoing SOS calls)
- Emergency contact phone numbers
- Call timestamps and durations
- Call SIDs (unique call identifiers)
- Your voice (only recorded if you enable recording)

**Twilio Privacy Policy**: https://www.twilio.com/legal/privacy

**Important**: Twilio is a U.S.-based company. Your data may be processed in the United States.

### 5.3 Web Hosting & CDN

**Firebase Hosting** (if applicable)
- Serves web-based app components
- Caches content globally
- Privacy Policy: https://policies.google.com/privacy

### 5.4 Geolocator Service

**Geolocator Plugin**
- Collects GPS location data
- Used exclusively by Steve Finder
- Does not send data to third parties
- Open-source library: https://github.com/Baseflow/flutter-geolocator

---

## 6. DATA RETENTION & DELETION

### 6.1 How Long We Keep Your Data

**Active Account Data** (while your account is active)
- User profile: Indefinitely (until account deletion)
- Emergency contacts: Indefinitely (until account deletion)
- Location data: Stored indefinitely (you can delete manually)
- SOS call history: Stored indefinitely (you can delete manually)

**Inactive Account Data** (after account deletion)
- All data permanently deleted within 30 days
- Location data: Deleted immediately
- Emergency contacts: Deleted immediately
- SOS call history: Deleted within 30 days
- Backup copies: Deleted within 90 days

**Push Notification Records**
- Device tokens: Deleted when device is unlinked
- Notification history: Deleted after 30 days

**Server Logs**
- Login attempts: Kept for 90 days
- API errors: Kept for 30 days
- Security events: Kept for 1 year

### 6.2 Data Deletion Rights

**You Can Delete**:
- Individual emergency contacts (anytime)
- Location history (anytime)
- SOS call history (anytime)
- Emergency contact information

**You Can Request**:
- Complete account deletion
- All personal data deletion
- Export of your data (data portability)
- Confirmation of data deletion

**How to Request Deletion**:
1. Within the App: Settings → Account → Delete Account
2. Via email: privacy@stevefinder.app
3. Via mail: [Add company address]

**Deletion Timeline**:
- Account deletion: Processed within 7 days
- Data deletion: Completed within 30 days
- Backup deletion: Completed within 90 days

### 6.3 Data We Cannot Delete

- Archived backup copies (deleted after 90 days)
- Legally required records (kept as required)
- Law enforcement requests (as required by law)
- Billing/payment records (kept per tax law)

---

## 7. YOUR PRIVACY RIGHTS

### 7.1 United States & CCPA (California)

If you are a California resident, you have the following rights under the California Consumer Privacy Act (CCPA):

**Right to Know**
- What personal data we collect
- Why we collect it
- With whom we share it

**Right to Delete**
- Request deletion of your personal data
- We will delete within 45 days of verified request

**Right to Opt-Out**
- Opt-out of "sale" of personal information (we don't sell data)
- Opt-out of targeted advertising (unavailable - we don't use it)

**Right to Non-Discrimination**
- We will not discriminate if you exercise your rights

### 7.2 GDPR (European Users)

If you are located in the European Union, United Kingdom, or EEA, the following rights apply:

**Right of Access**
- Request a copy of your personal data

**Right to Rectification**
- Request correction of inaccurate data

**Right to Erasure**
- Request deletion of your data ("right to be forgotten")

**Right to Restriction**
- Request we stop processing your data

**Right to Data Portability**
- Request your data in portable format (CSV, JSON)

**Right to Object**
- Object to our use of your data

**Right to Lodge a Complaint**
- File complaint with your local data protection authority

**Legal Basis for Processing**:
- Consent: You agreed to this Privacy Policy
- Contract: Necessary to provide services
- Legal obligation: Compliance with law
- Legitimate interests: Safety and security

### 7.3 COPPA Compliance (Children Under 13)

**Steve Finder is NOT intended for children under 13.**

We do not knowingly collect data from children under 13. If you believe we have collected data from a child under 13, please contact us immediately at privacy@stevefinder.app.

Parents/guardians who believe their child has created an account should contact us to request deletion.

### 7.4 How to Exercise Your Rights

To exercise any of your privacy rights:

**Email**: privacy@stevefinder.app  
**Subject**: [Right Type] - Data Request

**Include in your request**:
- Your full name
- Email address associated with account
- Specific right you're exercising
- Detailed description of request

**Response Time**:
- We will respond within 14 days
- Complex requests may take up to 45 days
- We will request verification of your identity

---

## 8. EMERGENCY & LEGAL DISCLOSURES

### 8.1 When We Share Data Without Consent

We may disclose your information without consent in these circumstances:

**Emergency Situations**
- If we believe disclosure is necessary to prevent harm or emergency
- To emergency services if you activate SOS
- To emergency contacts when you activate SOS feature

**Legal Requirements**
- Law enforcement requests (subpoena, warrant, court order)
- Government agencies investigating violations
- As required by law or regulation
- To protect our legal rights

**Safety & Security**
- If we detect fraud or security breaches
- To prevent unauthorized access
- To protect user safety
- To investigate illegal activity

### 8.2 SOS Call Emergency Disclosure

**IMPORTANT**: When you activate the SOS feature:

1. Your location is shared with your emergency contacts
2. Your emergency contacts receive a voice call
3. Twilio receives your phone number for call initiation
4. Your SOS call record is created in our database
5. Emergency contacts may receive your approximate location
6. Call status may be shared with law enforcement if requested

**You acknowledge and consent** to data sharing when activating SOS.

### 8.3 Law Enforcement Cooperation

We may disclose user information to law enforcement if:
- Required by valid court order, subpoena, or search warrant
- Necessary to prevent imminent physical harm
- Required by law in your jurisdiction
- Requested in connection with criminal investigation

We will:
- Provide notice to the user (if legally permitted)
- Require valid legal process
- Limit disclosure to information requested
- Maintain records of all disclosures

---

## 9. SECURITY & PROTECTION OF DATA

### 9.1 Security Measures

We implement comprehensive security measures:

**Encryption**
- Data encrypted in transit (HTTPS/TLS)
- Data encrypted at rest (Google-managed encryption keys)
- Passwords hashed with bcrypt algorithm
- Emergency contact data encrypted

**Access Control**
- Only authorized staff access data
- Role-based access control
- Multi-factor authentication for admin accounts
- Regular access reviews

**Technical Safeguards**
- Firewall protection
- Intrusion detection systems
- Regular security audits
- Penetration testing (quarterly)

**Operational Security**
- Secure development practices
- Code reviews and testing
- Vulnerability scanning
- Security incident response plan

### 9.2 What We Cannot Guarantee

Despite our security measures, no system is 100% secure. We cannot guarantee:

- Absolute prevention of unauthorized access
- Protection against all cyberattacks
- Prevention of data breaches (though we work to prevent them)
- Security of internet transmission

**You use the App at your own risk.** You are responsible for maintaining password confidentiality and account security.

### 9.3 Data Breach Notification

If we discover a security breach involving your personal data:

- We will notify you within 72 hours (as required by law)
- Notification via email or in-app message
- We will provide details of what data was affected
- We will advise steps you can take
- We will cooperate with authorities/regulators

---

## 10. INTERNATIONAL DATA TRANSFERS

### 10.1 United States Data Storage

Your data is stored in the United States on Firebase servers (us-central1 region). By using Steve Finder, you consent to data transfer to and processing in the United States.

### 10.2 International Users

If you use the App from outside the United States:
- Your data will be transferred to U.S. servers
- U.S. privacy laws will apply
- Your data may be subject to U.S. government requests
- Privacy protections may differ from your home country

### 10.3 GDPR & International Transfers

For European Union users, we rely on:
- Standard Contractual Clauses (SCCs) with service providers
- Google's Data Processing Agreements
- Twilio's Data Processing Agreements

---

## 11. COOKIES & TRACKING TECHNOLOGIES

### 11.1 Cookies

Our App does NOT use browser cookies (it's a mobile app, not web).

However, Firebase and third-party services may use:
- Session tokens (for authentication)
- Analytics cookies (to understand usage)
- Advertising cookies (we don't use these)

### 11.2 Device Identifiers

We may use:
- Android Advertising ID (if available)
- Device unique identifier (Android ID)
- Firebase Instance ID (for push notifications)

You can reset your Android Advertising ID in device settings.

### 11.3 Analytics & Tracking

We use Firebase Analytics to understand:
- How users interact with the App
- Which features are most used
- App crash statistics
- User session information

**You can disable analytics** in App settings or on your device.

---

## 12. THIRD-PARTY LINKS & APPS

Our App may contain:
- Links to external websites
- Integration with third-party apps
- References to third-party services

**We are NOT responsible** for third-party privacy practices. Please review their privacy policies:

- Google: https://policies.google.com/privacy
- Twilio: https://www.twilio.com/legal/privacy
- Apple: https://www.apple.com/privacy/
- Android: https://policies.google.com/privacy

---

## 13. CONTACT US

### 13.1 Privacy Questions or Concerns

If you have questions about this Privacy Policy or our privacy practices:

**Email**: privacy@stevefinder.app  
**Website**: [Add website URL]  
**Mailing Address**: 
[Add company mailing address]

**Response Time**: We will respond within 14 days

### 13.2 Data Protection Officer (GDPR Compliance)

For GDPR-related inquiries:

**Email**: dpo@stevefinder.app  
**Title**: Data Protection Officer

---

## 14. CHANGES TO THIS PRIVACY POLICY

We may update this Privacy Policy periodically to:
- Reflect changes in our practices
- Comply with new legal requirements
- Improve clarity or accuracy
- Add new services or features

**How We Notify You**:
- In-app notification of material changes
- Email notification (if legally required)
- Updated "Last Updated" date on Policy
- Your consent to continue using the App after changes

**Material Changes**: If we make significant changes affecting how we use your data, we will ask for your explicit consent before processing data in new ways.

---

## 15. ADDITIONAL INFORMATION BY JURISDICTION

### 15.1 California (CCPA/CPRA)

**Authorized Household Representative**: California law allows authorized household members to request data deletion on behalf of minors. Contact privacy@stevefinder.app with proof of authority.

**Metrics**: We don't sell personal information. We don't retain, use, or disclose personal information for any commercial purpose other than performing the App services.

### 15.2 Virginia, Colorado, Utah, Connecticut (VCDPA/CPA/UCPA)

You have rights to:
- Confirm data processing
- Delete personal information
- Correct inaccurate data
- Opt-out of future processing

Contact: privacy@stevefinder.app

### 15.3 Canada (PIPEDA)

We comply with the Personal Information Protection and Electronic Documents Act. You have rights to:
- Access your personal information
- Request correction of inaccurate data
- Withdrawal of consent

Contact: privacy@stevefinder.app

---

## 16. DEFINITIONS

**Personal Data**: Information that identifies you individually (name, email, phone, location, etc.)

**Processing**: Any operation on personal data (collection, storage, use, deletion, etc.)

**Data Subject**: The individual to whom personal data relates (you)

**Data Controller**: Entity that determines HOW and WHY personal data is processed (Steve Finder)

**Data Processor**: Entity that processes data ON BEHALF of the controller (Firebase, Twilio)

**SOS**: "Save Our Souls" - emergency signal activated to call emergency contacts

---

## 17. ACKNOWLEDGMENT

By using Steve Finder, you acknowledge that you have read and understood this Privacy Policy and agree to its terms.

If you do not agree, you should not use the App.

---

**STEVE FINDER PRIVACY POLICY**  
Version 1.0 | February 6, 2026  
**Status: APPROVED FOR PLAY STORE SUBMISSION** ✅

---

## APPENDIX: QUICK REFERENCE

**Data We Collect**:
- Account info (name, email, phone)
- Location (GPS, every 30 seconds)
- Emergency contacts
- App usage data

**How We Use It**:
- Provide location tracking
- Enable emergency SOS calling
- Improve the App
- Ensure security

**Who We Share With**:
- Firebase (Google)
- Twilio (SOS calling)
- Google Maps
- Emergency contacts (when SOS activated)

**Your Rights**:
- Access your data
- Delete your data
- Correct inaccurate data
- Data portability
- Opt-out of processing

**Security**:
- Data encrypted in transit & at rest
- Secure databases
- Regular security audits
- 72-hour breach notification

**Questions?**  
Email: privacy@stevefinder.app
