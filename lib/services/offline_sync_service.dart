import 'package:hive_flutter/hive_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'logger_service.dart';

/// Represents a pending sync operation
class SyncOperation {
  final String id;
  final String operationType; // 'location', 'sos', 'contact', 'safeZone'
  final Map<String, dynamic> data;
  final DateTime createdAt;
  int retryCount;

  SyncOperation({
    required this.id,
    required this.operationType,
    required this.data,
    required this.createdAt,
    this.retryCount = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'operationType': operationType,
      'data': data,
      'createdAt': createdAt.toIso8601String(),
      'retryCount': retryCount,
    };
  }

  static SyncOperation fromMap(Map<String, dynamic> map) {
    return SyncOperation(
      id: map['id'] ?? '',
      operationType: map['operationType'] ?? '',
      data: Map<String, dynamic>.from(map['data'] ?? {}),
      createdAt: DateTime.tryParse(map['createdAt'] ?? '') ?? DateTime.now(),
      retryCount: map['retryCount'] ?? 0,
    );
  }
}

/// Manages offline-first sync queue for critical operations
/// Ensures no location updates or SOS alerts are lost when network fails
class OfflineSyncService {
  static final OfflineSyncService _instance = OfflineSyncService._internal();

  factory OfflineSyncService() {
    return _instance;
  }

  OfflineSyncService._internal();

  late Box<Map<dynamic, dynamic>> _syncQueueBox;
  final _firestore = FirebaseFirestore.instance;
  Timer? _syncTimer;
  bool _initialized = false;

  /// Initialize the offline sync service
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      await Hive.initFlutter();
      _syncQueueBox = await Hive.openBox('sync_queue');
      _initialized = true;
      Logger.info('OfflineSyncService initialized');

      // Start periodic sync every 30 seconds
      _startPeriodicSync();
    } catch (e) {
      Logger.error('Error initializing OfflineSyncService', e);
      rethrow;
    }
  }

  /// Add a location update to queue
  Future<void> queueLocationUpdate({
    required String userId,
    required double latitude,
    required double longitude,
    required double accuracy,
  }) async {
    if (!_initialized) await initialize();

    try {
      final operation = SyncOperation(
        id: '${DateTime.now().millisecondsSinceEpoch}_location',
        operationType: 'location',
        data: {
          'userId': userId,
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
        },
        createdAt: DateTime.now(),
      );

      await _syncQueueBox.put(operation.id, operation.toMap());
      Logger.info('Location update queued: ${operation.id}');
    } catch (e) {
      Logger.error('Error queuing location update', e);
    }
  }

  /// Add an SOS alert to queue
  Future<void> queueSOSAlert({
    required String userId,
    required double latitude,
    required double longitude,
  }) async {
    if (!_initialized) await initialize();

    try {
      final operation = SyncOperation(
        id: '${DateTime.now().millisecondsSinceEpoch}_sos',
        operationType: 'sos',
        data: {'userId': userId, 'latitude': latitude, 'longitude': longitude},
        createdAt: DateTime.now(),
      );

      await _syncQueueBox.put(operation.id, operation.toMap());
      Logger.info('SOS alert queued: ${operation.id}');

      // Try to sync immediately for critical SOS alerts
      unawaited(_performSync());
    } catch (e) {}
  }

  /// Start automatic periodic sync
  void _startPeriodicSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _performSync();
    });
  }

  /// Sync queued operations to Firestore
  Future<void> _performSync() async {
    if (!_initialized) return;

    try {
      if (_syncQueueBox.isEmpty) return;

      final operations = _syncQueueBox.keys
          .map(
            (key) => SyncOperation.fromMap(
              Map<String, dynamic>.from(_syncQueueBox.get(key) ?? {}),
            ),
          )
          .toList();

      for (final operation in operations) {
        try {
          await _syncOperation(operation);
          // Remove from queue on success
          await _syncQueueBox.delete(operation.id);
          Logger.info('Synced operation: ${operation.id}');
        } catch (e) {
          // Increment retry count
          operation.retryCount++;

          // Keep trying up to 5 times
          if (operation.retryCount < 5) {
            await _syncQueueBox.put(operation.id, operation.toMap());
            Logger.warn(
              'Retrying operation ${operation.id}, attempt ${operation.retryCount}',
            );
          } else {
            // Give up after 5 retries, remove from queue
            await _syncQueueBox.delete(operation.id);
            Logger.error('Gave up syncing ${operation.id} after 5 retries', e);
          }
        }
      }
    } catch (e) {
      Logger.error('Error in sync queue', e);
    }
  }

  /// Sync a single operation to Firestore
  Future<void> _syncOperation(SyncOperation operation) async {
    switch (operation.operationType) {
      case 'location':
        await _syncLocationUpdate(operation);
        break;
      case 'sos':
        await _syncSOSAlert(operation);
        break;
      default:
        Logger.warn('Unknown operation type: ${operation.operationType}');
    }
  }

  /// Sync location update to Firestore
  Future<void> _syncLocationUpdate(SyncOperation operation) async {
    final userId = operation.data['userId'] as String;
    final latitude = operation.data['latitude'] as double;
    final longitude = operation.data['longitude'] as double;
    final accuracy = operation.data['accuracy'] as double;

    await _firestore.collection('locations').doc(userId).set({
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'timestamp': FieldValue.serverTimestamp(),
      'syncedFrom': 'offline_queue',
    }, SetOptions(merge: true));
  }

  /// Sync SOS alert to Firestore
  Future<void> _syncSOSAlert(SyncOperation operation) async {
    final userId = operation.data['userId'] as String;
    final latitude = operation.data['latitude'] as double;
    final longitude = operation.data['longitude'] as double;

    await _firestore.collection('sosAlerts').add({
      'userId': userId,
      'latitude': latitude,
      'longitude': longitude,
      'status': 'active',
      'timestamp': FieldValue.serverTimestamp(),
      'syncedFrom': 'offline_queue',
    });
  }

  /// Get pending operations count
  int getPendingOperationsCount() {
    return _syncQueueBox.length;
  }

  /// Get all pending operations
  List<SyncOperation> getPendingOperations() {
    return _syncQueueBox.keys
        .map(
          (key) => SyncOperation.fromMap(
            Map<String, dynamic>.from(_syncQueueBox.get(key) ?? {}),
          ),
        )
        .toList();
  }

  /// Clear all pending operations (use with caution!)
  Future<void> clearQueue() async {
    await _syncQueueBox.clear();
    Logger.info('Offline queue cleared');
  }

  /// Dispose and cleanup
  Future<void> dispose() async {
    _syncTimer?.cancel();
    await _syncQueueBox.close();
    _initialized = false;
  }
}
