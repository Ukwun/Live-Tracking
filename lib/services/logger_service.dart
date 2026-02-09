import 'package:flutter/foundation.dart';

/// Simple logging service for the app
class Logger {
  static const String _tag = 'STEVE_FINDER';
  static bool _enableLogging = true;

  /// Enable/disable logging
  static set enableLogging(bool enable) => _enableLogging = enable;

  /// Log info message
  static void info(String message, [dynamic extra]) {
    if (!_enableLogging) return;
    debugPrint('[$_tag INFO] $message${extra != null ? '\n$extra' : ''}');
  }

  /// Log warning message
  static void warn(String message, [dynamic extra]) {
    if (!_enableLogging) return;
    debugPrint('[$_tag WARN] $message${extra != null ? '\n$extra' : ''}');
  }

  /// Log error message
  static void error(
    String message, [
    dynamic exception,
    StackTrace? stackTrace,
  ]) {
    if (!_enableLogging) return;
    debugPrint('[$_tag ERROR] $message');
    if (exception != null) {
      debugPrint('Exception: $exception');
    }
    if (stackTrace != null) {
      debugPrint('StackTrace: $stackTrace');
    }
  }

  /// Log debug message
  static void debug(String message, [dynamic extra]) {
    if (!_enableLogging) return;
    debugPrint('[$_tag DEBUG] $message${extra != null ? '\n$extra' : ''}');
  }
}
