library;

/// Application-wide constants and configuration values
///
/// This file consolidates all magic numbers and hardcoded values
/// used throughout the app for easy maintenance and updates.

class AppConstants {
  // ============== SCREEN TIMING ==============
  /// Duration of splash/intro screen before navigation (in seconds)
  static const int introScreenDuration = 9;

  /// Duration of page auto-scroll on intro screens (in seconds)
  static const int introAutoScrollDuration = 9;

  // ============== LOCATION SETTINGS ==============
  /// Minimum distance change to trigger location update (in meters)
  static const double locationDistanceFilter = 10.0;

  /// Desired location accuracy level
  static const String locationAccuracy = 'high';

  /// Interval for continuous location sync to Firestore (in seconds)
  static const int locationSyncIntervalSeconds = 30;

  // ============== GEOFENCING SETTINGS ==============
  /// Default radius for safe zones when created (in meters)
  static const double geofenceDefaultRadius = 200.0;

  /// Minimum radius allowed for safe zones (in meters)
  static const double geofenceMinRadius = 50.0;

  /// Maximum radius allowed for safe zones (in meters)
  static const double geofenceMaxRadius = 5000.0;

  // ============== NOTIFICATIONS ==============
  /// Channel ID for SOS alert notifications
  static const String sosAlertChannelId = 'sos_alerts';

  /// Channel name for SOS alert notifications
  static const String sosAlertChannelName = 'SOS Alerts';

  /// Notification ID for SOS alerts
  static const int sosAlertNotificationId = 1;

  // ============== VALIDATION ==============
  /// Minimum password length (characters)
  static const int minPasswordLength = 8;

  /// Minimum full name length (characters)
  static const int minNameLength = 2;

  /// Maximum full name length (characters)
  static const int maxNameLength = 100;

  /// Maximum phone number length (characters)
  static const int maxPhoneLength = 20;

  /// Regular expression pattern for email validation
  static const String emailPattern =
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$';

  /// Regular expression pattern for phone number validation (basic)
  static const String phonePattern = r'^\+?1?\d{9,15}$';

  // ============== UI DIMENSIONS ==============
  /// Standard border radius for rounded corners
  static const double borderRadius = 15.0;

  /// Standard padding for page content
  static const double standardPadding = 30.0;

  /// Standard spacing between elements
  static const double standardSpacing = 16.0;

  /// Height of primary buttons
  static const double buttonHeight = 75.0;

  /// Font size for titles
  static const double titleFontSize = 32.0;

  /// Font size for headings
  static const double headingFontSize = 24.0;

  /// Font size for body text
  static const double bodyFontSize = 16.0;

  // ============== COLORS ==============
  /// Primary red color for emergency/danger actions
  static const int primaryRed = 0xFFD32F2F;

  /// Secondary pink/magenta color for accents
  static const int accentPink = 0xFFFF2E9E;

  /// Dark background color
  static const int darkBackground = 0xFF121F2F;

  // ============== TIMEOUTS ==============
  /// Timeout for network requests (in seconds)
  static const int networkTimeoutSeconds = 30;

  /// Timeout for location requests (in seconds)
  static const int locationTimeoutSeconds = 15;

  // ============== FIRESTORE ==============
  /// Maximum number of SOS alerts to display in history
  static const int maxSOSHistoryItems = 50;

  /// Maximum number of geofence events to keep in history
  static const int maxGeofenceEventItems = 100;

  // ============== FONTS ==============
  /// Custom font family for titles and accents
  static const String titleFontFamily = 'Jolly Lodger';

  /// Standard font family for body text
  static const String bodyFontFamily = 'Inter';

  // ============== ERROR MESSAGES ==============
  static const String errorInvalidEmail = 'Please enter a valid email address';
  static const String errorWeakPassword =
      'Password must be at least 8 characters';
  static const String errorNameTooShort = 'Name must be at least 2 characters';
  static const String errorNameTooLong =
      'Name must be less than 100 characters';
  static const String errorInvalidPhone = 'Please enter a valid phone number';
  static const String errorLoadingData =
      'Error loading data. Please try again.';
  static const String errorNetwork =
      'Network error. Please check your connection.';
  static const String errorLocationDenied =
      'Location permission denied. Please enable location in settings.';
  static const String errorLocationDisabled =
      'Location services are disabled. Please enable them in settings.';
  static const String errorUnknown =
      'An unknown error occurred. Please try again.';

  // ============== SUCCESS MESSAGES ==============
  static const String successSOSAlertSent =
      'Emergency alert sent to all contacts!';
  static const String successContactAdded = 'Contact added successfully!';
  static const String successContactRemoved = 'Contact removed successfully!';
  static const String successZoneCreated = 'Safe zone created successfully!';
  static const String successZoneRemoved = 'Safe zone removed successfully!';
  static const String successSettingsSaved = 'Settings saved successfully!';

  // ============== LOADING MESSAGES ==============
  static const String loadingSigningUp = 'Creating account...';
  static const String loadingLoggingIn = 'Signing in...';
  static const String loadingAddingContact = 'Adding contact...';
  static const String loadingRemovingContact = 'Removing contact...';
  static const String loadingCreatingZone = 'Creating safe zone...';
  static const String loadingSendingSOS = 'Sending emergency alert...';
}
