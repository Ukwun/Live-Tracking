import '../constants/app_constants.dart';

/// Input validation utility class
///
/// Provides validation methods for common form inputs like email, password, phone, etc.
/// Returns error message if invalid, or null if valid.

class Validators {
  // Private constructor to prevent instantiation
  Validators._();

  /// Validate email address format
  ///
  /// Returns:
  ///   - null if email is valid
  ///   - error message string if invalid
  static String? validateEmail(String? email) {
    if (email == null || email.isEmpty) {
      return 'Email is required';
    }

    final emailRegex = RegExp(AppConstants.emailPattern);
    if (!emailRegex.hasMatch(email)) {
      return AppConstants.errorInvalidEmail;
    }

    return null; // Valid
  }

  /// Validate password strength
  ///
  /// Requirements:
  ///   - Minimum 8 characters
  ///
  /// Returns:
  ///   - null if password is valid
  ///   - error message string if invalid
  static String? validatePassword(String? password) {
    if (password == null || password.isEmpty) {
      return 'Password is required';
    }

    if (password.length < AppConstants.minPasswordLength) {
      return AppConstants.errorWeakPassword;
    }

    return null; // Valid
  }

  /// Validate full name format
  ///
  /// Requirements:
  ///   - Minimum 2 characters
  ///   - Maximum 100 characters
  ///
  /// Returns:
  ///   - null if name is valid
  ///   - error message string if invalid
  static String? validateFullName(String? name) {
    if (name == null || name.isEmpty) {
      return 'Name is required';
    }

    final trimmed = name.trim();

    if (trimmed.length < AppConstants.minNameLength) {
      return AppConstants.errorNameTooShort;
    }

    if (trimmed.length > AppConstants.maxNameLength) {
      return AppConstants.errorNameTooLong;
    }

    return null; // Valid
  }

  /// Validate phone number format
  ///
  /// Requirements:
  ///   - 9-15 digits
  ///   - Optional leading +
  ///   - Optional leading 1 (for US)
  ///
  /// Returns:
  ///   - null if phone is valid
  ///   - error message string if invalid
  static String? validatePhoneNumber(String? phone) {
    if (phone == null || phone.isEmpty) {
      return 'Phone number is required';
    }

    final phoneRegex = RegExp(AppConstants.phonePattern);
    if (!phoneRegex.hasMatch(phone)) {
      return AppConstants.errorInvalidPhone;
    }

    if (phone.length > AppConstants.maxPhoneLength) {
      return 'Phone number is too long';
    }

    return null; // Valid
  }

  /// Validate zone name
  ///
  /// Requirements:
  ///   - Not empty
  ///   - Minimum 2 characters
  ///
  /// Returns:
  ///   - null if valid
  ///   - error message string if invalid
  static String? validateZoneName(String? name) {
    if (name == null || name.isEmpty) {
      return 'Zone name is required';
    }

    if (name.trim().length < 2) {
      return 'Zone name must be at least 2 characters';
    }

    return null; // Valid
  }

  /// Validate geofence radius
  ///
  /// Requirements:
  ///   - Between 50 and 5000 meters
  ///
  /// Returns:
  ///   - null if valid
  ///   - error message string if invalid
  static String? validateRadius(String? radiusStr) {
    if (radiusStr == null || radiusStr.isEmpty) {
      return 'Radius is required';
    }

    try {
      final radius = double.parse(radiusStr);

      if (radius < AppConstants.geofenceMinRadius) {
        return 'Radius must be at least ${AppConstants.geofenceMinRadius.toStringAsFixed(0)}m';
      }

      if (radius > AppConstants.geofenceMaxRadius) {
        return 'Radius cannot exceed ${AppConstants.geofenceMaxRadius.toStringAsFixed(0)}m';
      }

      return null; // Valid
    } catch (e) {
      return 'Please enter a valid number';
    }
  }

  /// Validate required field (not empty)
  ///
  /// Parameters:
  ///   - value: The value to check
  ///   - fieldName: Name of the field (for error message)
  ///
  /// Returns:
  ///   - null if valid
  ///   - error message string if invalid
  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null; // Valid
  }

  /// Validate confirmation password matches password
  ///
  /// Returns:
  ///   - null if passwords match
  ///   - error message string if they don't
  static String? validatePasswordMatch(
    String? password,
    String? confirmPassword,
  ) {
    if (confirmPassword == null || confirmPassword.isEmpty) {
      return 'Please confirm your password';
    }

    if (password != confirmPassword) {
      return 'Passwords do not match';
    }

    return null; // Valid
  }
}
