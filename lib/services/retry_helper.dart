import 'dart:async';
import 'package:flutter/foundation.dart';
import 'logger_service.dart';

/// Exception thrown when retry exhausted
class RetryExhaustedException implements Exception {
  final String message;
  final int attempts;
  final dynamic lastError;

  RetryExhaustedException({
    required this.message,
    required this.attempts,
    required this.lastError,
  });

  @override
  String toString() =>
      'RetryExhaustedException: $message (after $attempts attempts)';
}

/// Configuration for retry behavior
class RetryConfig {
  /// Initial delay before first retry (milliseconds)
  final int initialDelayMs;

  /// Maximum delay between retries (milliseconds)
  final int maxDelayMs;

  /// Multiplier for exponential backoff (e.g., 2.0 = double each time)
  final double backoffMultiplier;

  /// Maximum number of retry attempts
  final int maxAttempts;

  /// Jitter factor (0.0-1.0) for random delay variation
  /// Prevents thundering herd problem
  final double jitterFactor;

  const RetryConfig({
    this.initialDelayMs = 1000, // 1 second
    this.maxDelayMs = 30000, // 30 seconds
    this.backoffMultiplier = 2.0,
    this.maxAttempts = 3,
    this.jitterFactor = 0.1, // 10% jitter
  });

  /// Conservative config for critical operations (SOS, auth)
  const RetryConfig.conservative()
    : initialDelayMs = 500,
      maxDelayMs = 5000,
      backoffMultiplier = 2.0,
      maxAttempts = 2,
      jitterFactor = 0.05;

  /// Aggressive config for less critical operations (metrics, logs)
  const RetryConfig.aggressive()
    : initialDelayMs = 100,
      maxDelayMs = 2000,
      backoffMultiplier = 1.5,
      maxAttempts = 1,
      jitterFactor = 0.0;

  /// Standard config for most operations
  const RetryConfig.standard()
    : initialDelayMs = 1000,
      maxDelayMs = 10000,
      backoffMultiplier = 2.0,
      maxAttempts = 3,
      jitterFactor = 0.1;
}

/// Retry helper with exponential backoff
///
/// USAGE:
/// ```dart
/// final result = await retry(
///   () => firestore.collection('users').doc(userId).get(),
///   config: RetryConfig.conservative(),
/// );
/// ```
Future<T> retry<T>(
  Future<T> Function() operation, {
  RetryConfig config = const RetryConfig.standard(),
  ValueChanged<int>? onRetry,
  ValueChanged<dynamic>? onError,
}) async {
  int attempt = 0;
  dynamic lastError;

  while (attempt < config.maxAttempts) {
    try {
      Logger.info(
        'Attempting operation (attempt ${attempt + 1}/${config.maxAttempts})',
      );
      return await operation();
    } catch (e) {
      lastError = e;
      attempt++;

      if (attempt >= config.maxAttempts) {
        // All retries exhausted
        Logger.error(
          'Operation failed after ${config.maxAttempts} attempts',
          e,
        );
        throw RetryExhaustedException(
          message: 'Operation failed after ${config.maxAttempts} attempts: $e',
          attempts: attempt,
          lastError: e,
        );
      }

      // Calculate delay with exponential backoff and jitter
      final delayMs = _calculateDelay(
        attempt,
        config.initialDelayMs,
        config.maxDelayMs,
        config.backoffMultiplier,
        config.jitterFactor,
      );

      Logger.warn('Attempt $attempt failed, retrying in ${delayMs}ms: $e');

      onError?.call(e);

      // Wait before retrying
      await Future<void>.delayed(Duration(milliseconds: delayMs));

      onRetry?.call(attempt);
    }
  }

  // Should never reach here, but just in case
  throw RetryExhaustedException(
    message: 'Operation exhausted all $attempt attempts',
    attempts: attempt,
    lastError: lastError,
  );
}

/// Calculate delay with exponential backoff and jitter
///
/// Formula: min(initialDelay * (multiplier ^ attempt) + jitter, maxDelay)
/// This prevents:
/// - Too-frequent retries (exponential backoff)
/// - Runaway delays (max delay cap)
/// - Thundering herd (jitter adds randomness)
int _calculateDelay(
  int attempt,
  int initialDelayMs,
  int maxDelayMs,
  double backoffMultiplier,
  double jitterFactor,
) {
  // Exponential backoff: base * (multiplier ^ attempt)
  final exponentialDelay = (initialDelayMs * (backoffMultiplier * attempt))
      .toInt();

  // Cap at maximum delay
  final cappedDelay = exponentialDelay > maxDelayMs
      ? maxDelayMs
      : exponentialDelay;

  // Add jitter (random variation)
  final jitterMs = (cappedDelay * jitterFactor * (2 * random() - 1)).toInt();
  final finalDelay = (cappedDelay + jitterMs).abs();

  return finalDelay;
}

/// Simple random number generator
/// In production, use dart:math for better randomness
double random() => DateTime.now().microsecond / 1000000;

/// Retry wrapper for critical operations
///
/// Returns error to user if retry fails
class RetryHelper {
  static final RetryHelper _instance = RetryHelper._internal();

  factory RetryHelper() {
    return _instance;
  }

  RetryHelper._internal();

  /// Retry with user-friendly error handling
  Future<T?> retryWithErrorHandling<T>(
    Future<T> Function() operation, {
    RetryConfig config = const RetryConfig.standard(),
    required String operationName,
    String? friendlyErrorMessage,
  }) async {
    try {
      return await retry(
        operation,
        config: config,
        onRetry: (attempt) {
          Logger.warn('Retrying $operationName (attempt $attempt)');
        },
        onError: (error) {
          Logger.error('Error in $operationName: $error', error);
        },
      );
    } catch (e) {
      Logger.error('Failed to complete $operationName after retries', e);

      // Log for monitoring
      _logFailure(operationName, e);

      return null; // Return null instead of throwing
    }
  }

  /// Log failure for monitoring/alerting
  void _logFailure(String operationName, dynamic error) {
    // In production, send to monitoring service (Firebase, Sentry, etc.)
    Logger.error('CRITICAL: Operation failed: $operationName', error);
  }
}

/// Stream retry wrapper for continuous operations
class StreamRetryHelper {
  /// Retry a stream operation with reconnection logic
  static Stream<T> retryStream<T>(
    Stream<T> Function() streamFactory, {
    RetryConfig config = const RetryConfig.standard(),
  }) async* {
    int attempt = 0;

    while (attempt < config.maxAttempts) {
      try {
        yield* streamFactory();
        attempt = 0; // Reset on success
      } catch (e) {
        attempt++;

        if (attempt >= config.maxAttempts) {
          Logger.error('Stream retry exhausted after $attempt attempts', e);
          rethrow;
        }

        final delayMs = _calculateDelay(
          attempt,
          config.initialDelayMs,
          config.maxDelayMs,
          config.backoffMultiplier,
          config.jitterFactor,
        );

        Logger.warn(
          'Stream error, reconnecting in ${delayMs}ms (attempt $attempt/${config.maxAttempts}): $e',
        );

        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
  }
}
