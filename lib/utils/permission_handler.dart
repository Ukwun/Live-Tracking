import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'logger.dart';

/// Utility class for handling location and app permissions with user-friendly messages
///
/// Provides methods to request permissions and show appropriate error messages
/// when permissions are denied.

class PermissionHandler {
  // Private constructor to prevent instantiation
  PermissionHandler._();

  /// Request location permission from the user
  ///
  /// Returns:
  ///   - true if permission granted
  ///   - false if denied
  ///
  /// Shows user-friendly messages and suggests enabling in settings
  static Future<bool> requestLocationPermission() async {
    try {
      final permission = await Geolocator.checkPermission();

      // If already denied forever, open settings
      if (permission == LocationPermission.deniedForever) {
        Logger.warning('Location permission denied forever');
        return false;
      }

      // If already granted, return true
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        Logger.info('Location permission already granted');
        return true;
      }

      // Request permission
      final result = await Geolocator.requestPermission();

      if (result == LocationPermission.whileInUse ||
          result == LocationPermission.always) {
        Logger.info('Location permission granted');
        return true;
      } else if (result == LocationPermission.deniedForever) {
        Logger.warning('Location permission denied forever by user');
        return false;
      } else {
        Logger.warning('Location permission denied by user');
        return false;
      }
    } catch (e) {
      Logger.error('Error requesting location permission', e);
      return false;
    }
  }

  /// Check if location services are enabled on device
  ///
  /// Returns:
  ///   - true if enabled
  ///   - false if disabled
  static Future<bool> isLocationServiceEnabled() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        Logger.warning('Location services are disabled');
      }
      return enabled;
    } catch (e) {
      Logger.error('Error checking location service status', e);
      return false;
    }
  }

  /// Get user-friendly error message for location permission status
  ///
  /// Parameters:
  ///   - permission: The LocationPermission status
  ///
  /// Returns: Error message string or empty string if permission is granted
  static String getLocationPermissionErrorMessage(
    LocationPermission permission,
  ) {
    switch (permission) {
      case LocationPermission.denied:
        return 'Location permission is required to track your location and enable emergency features.';
      case LocationPermission.deniedForever:
        return 'Location permission has been permanently denied. Please enable it in app settings (Settings > Permissions > Location).';
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        return ''; // Permission granted
      case LocationPermission.unableToDetermine:
        return 'Unable to determine location permission status. Please check your settings.';
    }
  }

  /// Request notification permission
  ///
  /// Returns:
  ///   - true if permission granted or already granted
  ///   - false if denied
  static Future<bool> requestNotificationPermission() async {
    try {
      final status = await ph.Permission.notification.request();

      if (status.isGranted) {
        Logger.info('Notification permission granted');
        return true;
      } else if (status.isDenied) {
        Logger.warning('Notification permission denied');
        return false;
      } else if (status.isPermanentlyDenied) {
        Logger.warning('Notification permission permanently denied');
        return false;
      }
      return false;
    } catch (e) {
      Logger.error('Error requesting notification permission', e);
      return false;
    }
  }

  /// Open app settings for the user to manually enable permissions
  ///
  /// This is shown when permission is permanently denied
  static Future<void> openAppSettings() async {
    try {
      await Geolocator.openLocationSettings();
      Logger.info('Opened location settings');
    } catch (e) {
      Logger.error('Error opening location settings', e);
      // Fallback to general app settings
      try {
        await ph.openAppSettings();
      } catch (e2) {
        Logger.error('Error opening app settings', e2);
      }
    }
  }

  /// Check all critical permissions and return their status
  ///
  /// Returns: Map with permission names and their boolean status
  static Future<Map<String, bool>> checkAllPermissions() async {
    try {
      final locationPerm = await Geolocator.checkPermission();
      final notificationPerm = await ph.Permission.notification.status;

      return {
        'location':
            locationPerm == LocationPermission.whileInUse ||
            locationPerm == LocationPermission.always,
        'notification': notificationPerm.isGranted,
      };
    } catch (e) {
      Logger.error('Error checking all permissions', e);
      return {'location': false, 'notification': false};
    }
  }
}
