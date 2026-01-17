import 'package:flutter/foundation.dart';

/// Application-wide logging utility for consistent error, warning, and debug logging
///
/// Usage:
/// ```dart
/// Logger.error('Failed to load user', error, stackTrace);
/// Logger.warning('This feature may not work properly');
/// Logger.info('User logged in successfully');
/// Logger.debug('Current user ID: $userId');
/// ```

class Logger {
  // Private constructor to prevent instantiation
  Logger._();

  /// Log an error with optional exception and stack trace
  ///
  /// Parameters:
  ///   - message: Description of the error
  ///   - error: (Optional) The exception that occurred
  ///   - stackTrace: (Optional) Stack trace for debugging
  static void error(String message, [Object? error, StackTrace? stackTrace]) {
    _log('❌ ERROR', message, error, stackTrace);
  }

  /// Log a warning message
  ///
  /// Parameters:
  ///   - message: Description of the warning
  ///   - error: (Optional) Related exception if any
  static void warning(String message, [Object? error]) {
    _log('⚠️  WARNING', message, error);
  }

  /// Log an info message for general information
  ///
  /// Parameters:
  ///   - message: Information to log
  static void info(String message) {
    _log('ℹ️  INFO', message);
  }

  /// Log a debug message (only in debug mode)
  ///
  /// Parameters:
  ///   - message: Debug information
  static void debug(String message) {
    if (kDebugMode) {
      _log('🔍 DEBUG', message);
    }
  }

  /// Internal logging method
  static void _log(
    String level,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    final timestamp = DateTime.now().toString().split(
      '.',
    )[0]; // Remove microseconds
    final logMessage = '[$timestamp] $level: $message';

    debugPrint(logMessage);

    if (error != null) {
      debugPrint('  Error: $error');
    }

    if (stackTrace != null) {
      debugPrintStack(label: '  Stack Trace:', stackTrace: stackTrace);
    }
  }
}
