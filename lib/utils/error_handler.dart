import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'logger.dart';

/// Categorizes different types of errors and provides user-friendly messages
/// with recovery suggestions
enum ErrorType {
  networkError, // No internet connection
  serverError, // Firebase/backend error
  authError, // Authentication error
  permissionError, // Missing permissions
  validationError, // Input validation error
  notFoundError, // Resource not found
  unknownError, // Unexpected error
}

/// Error information with type and recovery suggestions
class AppError {
  final ErrorType type;
  final String userMessage;
  final String? developerMessage;
  final String? recoveryAction;
  final Object? originalException;

  AppError({
    required this.type,
    required this.userMessage,
    this.developerMessage,
    this.recoveryAction,
    this.originalException,
  });

  @override
  String toString() => 'AppError($type): $userMessage';
}

/// Utility class for handling and categorizing errors
class ErrorHandler {
  // Private constructor to prevent instantiation
  ErrorHandler._();

  /// Analyze exception and return categorized AppError
  ///
  /// Parameters:
  ///   - error: The exception that occurred
  ///   - context: Optional context about where error occurred (e.g., "login", "location_sync")
  ///
  /// Returns:
  ///   - AppError with type, message, and recovery suggestions
  static AppError categorizeError(Object? error, {String? context}) {
    Logger.error('Categorizing error in context: $context', error);

    // Handle Firebase Auth errors
    if (error is FirebaseAuthException) {
      return _handleAuthError(error, context);
    }

    // Handle Firestore errors
    if (error is FirebaseException) {
      return _handleFirebaseError(error, context);
    }

    // Handle network-related errors
    if (error is SocketException || error.toString().contains('Network')) {
      return AppError(
        type: ErrorType.networkError,
        userMessage:
            'No internet connection. Please check your connection and try again.',
        developerMessage: error.toString(),
        recoveryAction: 'retry',
        originalException: error,
      );
    }

    // Default: unknown error
    return AppError(
      type: ErrorType.unknownError,
      userMessage: 'An unexpected error occurred. Please try again later.',
      developerMessage: error.toString(),
      recoveryAction: 'contact_support',
      originalException: error,
    );
  }

  /// Handle Firebase Authentication errors
  static AppError _handleAuthError(
    FirebaseAuthException error,
    String? context,
  ) {
    final code = error.code;
    Logger.warning('Firebase Auth Error: $code', error);

    switch (code) {
      case 'user-not-found':
        return AppError(
          type: ErrorType.authError,
          userMessage: 'No account found with this email address.',
          developerMessage: error.message,
          recoveryAction: 'signup',
          originalException: error,
        );

      case 'wrong-password':
        return AppError(
          type: ErrorType.authError,
          userMessage: 'Incorrect password. Please try again.',
          developerMessage: error.message,
          recoveryAction: 'retry',
          originalException: error,
        );

      case 'email-already-in-use':
        return AppError(
          type: ErrorType.authError,
          userMessage: 'An account with this email already exists.',
          developerMessage: error.message,
          recoveryAction: 'login',
          originalException: error,
        );

      case 'weak-password':
        return AppError(
          type: ErrorType.validationError,
          userMessage:
              'Password is too weak. Use at least 8 characters with letters and numbers.',
          developerMessage: error.message,
          recoveryAction: 'retry',
          originalException: error,
        );

      case 'invalid-email':
        return AppError(
          type: ErrorType.validationError,
          userMessage: 'Invalid email address format.',
          developerMessage: error.message,
          recoveryAction: 'retry',
          originalException: error,
        );

      case 'too-many-requests':
        return AppError(
          type: ErrorType.serverError,
          userMessage:
              'Too many failed login attempts. Please try again later.',
          developerMessage: error.message,
          recoveryAction: 'wait',
          originalException: error,
        );

      case 'network-request-failed':
        return AppError(
          type: ErrorType.networkError,
          userMessage: 'Network error. Please check your connection.',
          developerMessage: error.message,
          recoveryAction: 'retry',
          originalException: error,
        );

      default:
        return AppError(
          type: ErrorType.authError,
          userMessage: 'Authentication failed. Please try again.',
          developerMessage: '${error.code}: ${error.message}',
          recoveryAction: 'retry',
          originalException: error,
        );
    }
  }

  /// Handle Firebase/Firestore errors
  static AppError _handleFirebaseError(
    FirebaseException error,
    String? context,
  ) {
    final code = error.code;
    Logger.warning('Firebase Error: $code', error);

    switch (code) {
      case 'permission-denied':
        return AppError(
          type: ErrorType.permissionError,
          userMessage: 'You do not have permission to perform this action.',
          developerMessage: error.message,
          recoveryAction: 'contact_support',
          originalException: error,
        );

      case 'not-found':
        return AppError(
          type: ErrorType.notFoundError,
          userMessage: 'The requested item was not found.',
          developerMessage: error.message,
          recoveryAction: 'retry',
          originalException: error,
        );

      case 'unavailable':
        return AppError(
          type: ErrorType.networkError,
          userMessage:
              'Service is temporarily unavailable. Please try again later.',
          developerMessage: error.message,
          recoveryAction: 'retry',
          originalException: error,
        );

      case 'deadline-exceeded':
        return AppError(
          type: ErrorType.networkError,
          userMessage:
              'Request took too long. Please check your connection and try again.',
          developerMessage: error.message,
          recoveryAction: 'retry',
          originalException: error,
        );

      case 'unauthenticated':
        return AppError(
          type: ErrorType.authError,
          userMessage: 'Your session has expired. Please log in again.',
          developerMessage: error.message,
          recoveryAction: 'logout',
          originalException: error,
        );

      case 'resource-exhausted':
        return AppError(
          type: ErrorType.serverError,
          userMessage: 'Request limit exceeded. Please try again later.',
          developerMessage: error.message,
          recoveryAction: 'wait',
          originalException: error,
        );

      default:
        return AppError(
          type: ErrorType.serverError,
          userMessage: 'Server error. Please try again later.',
          developerMessage: '${error.code}: ${error.message}',
          recoveryAction: 'retry',
          originalException: error,
        );
    }
  }

  /// Determine if error is retryable
  static bool isRetryable(AppError error) {
    return error.type == ErrorType.networkError ||
        error.recoveryAction == 'retry' ||
        error.recoveryAction == 'wait';
  }

  /// Log error with full context for debugging
  static void logErrorContext(
    AppError error,
    String context,
    StackTrace? stackTrace,
  ) {
    Logger.error(
      'Error in $context: ${error.userMessage}',
      error.originalException,
      stackTrace,
    );
  }
}
