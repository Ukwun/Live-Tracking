import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'logger_service.dart';
import 'dart:async';

/// Types of monitored events
enum MonitoredEventType {
  locationUpdate,
  sosCall,
  sosCallSuccess,
  sosCallFailure,
  geofenceEntry,
  geofenceExit,
  userLogin,
  userLogout,
  emergencyContactAdded,
  emergencyContactRemoved,
  safeZoneCreated,
  safeZoneDeleted,
  networkError,
  databaseError,
  cloudFunctionError,
  appCrash,
  batteryLow,
  permissionDenied,
}

/// Represents a monitored event for analytics and debugging
class MonitoredEvent {
  final String id;
  final MonitoredEventType type;
  final String userId;
  final Map<String, dynamic> metadata;
  final DateTime timestamp;
  final String? severity; // 'info', 'warning', 'error', 'critical'

  MonitoredEvent({
    required this.id,
    required this.type,
    required this.userId,
    required this.metadata,
    DateTime? timestamp,
    this.severity = 'info',
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'type': type.toString().split('.').last,
    'userId': userId,
    'metadata': metadata,
    'timestamp': FieldValue.serverTimestamp(),
    'severity': severity,
    'appVersion': '1.0.0', // Can be set from environment
  };
}

/// Production monitoring service
/// Tracks errors, metrics, and performance
class MonitoringService {
  static final MonitoringService _instance = MonitoringService._internal();

  factory MonitoringService() {
    return _instance;
  }

  MonitoringService._internal();

  final _firestore = FirebaseFirestore.instance;
  final _eventBuffer = <MonitoredEvent>[];
  late Timer _bufferFlushTimer;
  bool _initialized = false;
  static const int _bufferSize = 50; // Flush when buffer reaches this size
  static const int _flushIntervalSeconds = 30; // Or flush every 30 seconds

  /// Initialize monitoring
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      // Start timer to periodically flush events to Firestore
      _bufferFlushTimer = Timer.periodic(
        const Duration(seconds: _flushIntervalSeconds),
        (_) => _flushEventBuffer(),
      );

      _initialized = true;
      Logger.info('MonitoringService initialized');
    } catch (e) {
      Logger.error('Error initializing MonitoringService', e);
    }
  }

  /// Log a monitored event
  void logEvent(
    MonitoredEventType type,
    String userId, {
    Map<String, dynamic>? metadata,
    String severity = 'info',
  }) {
    if (!_initialized) {
      Logger.warn('MonitoringService not initialized');
      return;
    }

    try {
      final event = MonitoredEvent(
        id: '${DateTime.now().millisecondsSinceEpoch}_${type.index}',
        type: type,
        userId: userId,
        metadata: metadata ?? {},
        severity: severity,
      );

      _eventBuffer.add(event);
      Logger.info('Event logged: ${type.toString()}');

      // Flush if buffer is full
      if (_eventBuffer.length >= _bufferSize) {
        _flushEventBuffer();
      }
    } catch (e) {
      Logger.error('Error logging event', e);
    }
  }

  /// Flush buffered events to Firestore
  Future<void> _flushEventBuffer() async {
    if (_eventBuffer.isEmpty) return;

    try {
      final batch = _firestore.batch();
      final collectionRef = _firestore.collection('monitoring_events');

      for (final event in _eventBuffer) {
        batch.set(collectionRef.doc(event.id), event.toMap());
      }

      await batch.commit();
      Logger.info('Flushed ${_eventBuffer.length} monitoring events');
      _eventBuffer.clear();
    } catch (e) {
      Logger.error('Error flushing event buffer', e);
      // Keep events in buffer for next flush attempt
    }
  }

  /// Log location update
  void logLocationUpdate(String userId, double lat, double lon) {
    logEvent(
      MonitoredEventType.locationUpdate,
      userId,
      metadata: {'latitude': lat, 'longitude': lon},
    );
  }

  /// Log SOS call
  void logSOSCall(
    String userId, {
    required String contactName,
    required String contactPhone,
    double? latitude,
    double? longitude,
  }) {
    logEvent(
      MonitoredEventType.sosCall,
      userId,
      metadata: {
        'contactName': contactName,
        'contactPhone': contactPhone,
        'latitude': latitude,
        'longitude': longitude,
      },
      severity: 'critical',
    );
  }

  /// Log SOS call success
  void logSOSCallSuccess(
    String userId, {
    required String contactName,
    int? callDurationSeconds,
  }) {
    logEvent(
      MonitoredEventType.sosCallSuccess,
      userId,
      metadata: {
        'contactName': contactName,
        'callDurationSeconds': callDurationSeconds,
      },
      severity: 'info',
    );
  }

  /// Log SOS call failure
  void logSOSCallFailure(
    String userId, {
    required String contactName,
    required String reason,
  }) {
    logEvent(
      MonitoredEventType.sosCallFailure,
      userId,
      metadata: {'contactName': contactName, 'failureReason': reason},
      severity: 'error',
    );
  }

  /// Log network error
  void logNetworkError(String userId, String operationName, dynamic error) {
    logEvent(
      MonitoredEventType.networkError,
      userId,
      metadata: {
        'operationName': operationName,
        'errorMessage': error.toString(),
      },
      severity: 'warning',
    );
  }

  /// Log database error (critical!)
  void logDatabaseError(String userId, String operationName, dynamic error) {
    logEvent(
      MonitoredEventType.databaseError,
      userId,
      metadata: {
        'operationName': operationName,
        'errorMessage': error.toString(),
      },
      severity: 'critical',
    );
  }

  /// Log Cloud Functions error (critical!)
  void logCloudFunctionError(
    String userId,
    String functionName,
    dynamic error,
  ) {
    logEvent(
      MonitoredEventType.cloudFunctionError,
      userId,
      metadata: {
        'functionName': functionName,
        'errorMessage': error.toString(),
      },
      severity: 'critical',
    );
  }

  /// Get monitoring metrics for admin dashboard
  Future<Map<String, dynamic>> getMetrics({int? lastHourSeconds}) async {
    try {
      final cutoffTime = lastHourSeconds != null
          ? DateTime.now().subtract(Duration(seconds: lastHourSeconds))
          : DateTime.now().subtract(const Duration(hours: 1));

      final snapshot = await _firestore
          .collection('monitoring_events')
          .where('timestamp', isGreaterThan: Timestamp.fromDate(cutoffTime))
          .limit(1000)
          .get();

      var locationUpdates = 0;
      var sosCalls = 0;
      var sosSuccess = 0;
      var sosFailures = 0;
      var networkErrors = 0;
      var criticalErrors = 0;

      for (final doc in snapshot.docs) {
        final type = doc['type'] as String?;
        final severity = doc['severity'] as String?;

        switch (type) {
          case 'locationUpdate':
            locationUpdates++;
            break;
          case 'sosCall':
            sosCalls++;
            break;
          case 'sosCallSuccess':
            sosSuccess++;
            break;
          case 'sosCallFailure':
            sosFailures++;
            break;
          case 'networkError':
            networkErrors++;
            break;
        }

        if (severity == 'critical') {
          criticalErrors++;
        }
      }

      return {
        'locationUpdates': locationUpdates,
        'sosCalls': sosCalls,
        'sosCallSuccess': sosSuccess,
        'sosCallFailures': sosFailures,
        'networkErrors': networkErrors,
        'criticalErrors': criticalErrors,
        'lastUpdated': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      Logger.error('Error getting metrics', e);
      return {};
    }
  }

  /// Cleanup old monitoring data (runs periodically)
  /// Keeps only last 30 days
  Future<void> cleanupOldEvents({int daysToKeep = 30}) async {
    try {
      final cutoffDate = DateTime.now().subtract(Duration(days: daysToKeep));

      await _firestore
          .collection('monitoring_events')
          .where('timestamp', isLessThan: Timestamp.fromDate(cutoffDate))
          .limit(5000)
          .get()
          .then((snapshot) {
            final batch = _firestore.batch();

            for (final doc in snapshot.docs) {
              batch.delete(doc.reference);
            }

            batch.commit();
          });

      Logger.info('Cleaned up monitoring events older than $daysToKeep days');
    } catch (e) {
      Logger.error('Error cleaning up old monitoring events', e);
    }
  }

  /// Dispose and cleanup
  Future<void> dispose() async {
    // Flush remaining events before shutdown
    await _flushEventBuffer();
    _bufferFlushTimer.cancel();
    _initialized = false;
  }
}

/// Quick logging shortcuts
class Monitor {
  /// Log location update
  static void location(String userId, double lat, double lon) {
    MonitoringService().logLocationUpdate(userId, lat, lon);
  }

  /// Log SOS call
  static void sosCall(
    String userId, {
    required String contactName,
    required String contactPhone,
  }) {
    MonitoringService().logSOSCall(
      userId,
      contactName: contactName,
      contactPhone: contactPhone,
    );
  }

  /// Log error
  static void error(String userId, String operation, dynamic error) {
    MonitoringService().logDatabaseError(userId, operation, error);
  }

  /// Log network error
  static void networkError(String userId, String operation, dynamic error) {
    MonitoringService().logNetworkError(userId, operation, error);
  }
}
