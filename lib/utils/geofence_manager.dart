import 'package:geolocator/geolocator.dart';
import 'logger.dart';

/// Enhanced geofencing system with entry/exit history, overlap detection, and edge case handling
class GeofenceManager {
  // Private constructor to prevent instantiation
  GeofenceManager._();

  // Constants for geofence validation
  static const double minRadiusMeters = 50.0;
  static const double maxRadiusMeters = 5000.0;
  static const double locationJumpThreshold =
      1000.0; // meters - max distance for valid updates

  /// Validate geofence radius
  ///
  /// Parameters:
  ///   - radius: Radius in meters
  ///
  /// Returns:
  ///   - Validation error message, or null if valid
  static String? validateRadius(double radius) {
    if (radius < minRadiusMeters) {
      return 'Minimum radius is ${minRadiusMeters.toStringAsFixed(0)}m';
    }
    if (radius > maxRadiusMeters) {
      return 'Maximum radius is ${maxRadiusMeters.toStringAsFixed(0)}m';
    }
    return null;
  }

  /// Check if point is within geofence radius
  ///
  /// Parameters:
  ///   - userLatitude: User's current latitude
  ///   - userLongitude: User's current longitude
  ///   - zoneLatitude: Zone center latitude
  ///   - zoneLongitude: Zone center longitude
  ///   - radiusMeters: Zone radius in meters
  ///
  /// Returns:
  ///   - true if user is within zone, false otherwise
  static bool isPointInGeofence(
    double userLatitude,
    double userLongitude,
    double zoneLatitude,
    double zoneLongitude,
    double radiusMeters,
  ) {
    final distanceMeters = Geolocator.distanceBetween(
      zoneLatitude,
      zoneLongitude,
      userLatitude,
      userLongitude,
    );

    Logger.debug(
      'Geofence check: ${distanceMeters.toStringAsFixed(2)}m vs ${radiusMeters.toStringAsFixed(2)}m',
    );

    return distanceMeters <= radiusMeters;
  }

  /// Detect if location jump is suspiciously large (possible GPS error)
  ///
  /// Parameters:
  ///   - lastLatitude: Previous latitude
  ///   - lastLongitude: Previous longitude
  ///   - newLatitude: New latitude
  ///   - newLongitude: New longitude
  ///
  /// Returns:
  ///   - true if jump is larger than threshold (suspicious), false otherwise
  static bool isLocationJumpSuspicious(
    double lastLatitude,
    double lastLongitude,
    double newLatitude,
    double newLongitude,
  ) {
    final jumpDistance = Geolocator.distanceBetween(
      lastLatitude,
      lastLongitude,
      newLatitude,
      newLongitude,
    );

    final isSuspicious = jumpDistance > locationJumpThreshold;

    if (isSuspicious) {
      Logger.warning(
        'Suspicious location jump: ${jumpDistance.toStringAsFixed(2)}m (threshold: ${locationJumpThreshold.toStringAsFixed(2)}m)',
      );
    }

    return isSuspicious;
  }

  /// Check for overlapping zones at given location
  ///
  /// Parameters:
  ///   - userLatitude: User's current latitude
  ///   - userLongitude: User's current longitude
  ///   - zones: List of zones to check (each zone: [lat, lon, radius])
  ///
  /// Returns:
  ///   - List of indices of zones that contain the user's location
  static List<int> findOverlappingZones(
    double userLatitude,
    double userLongitude,
    List<Map<String, double>> zones,
  ) {
    final overlappingIndices = <int>[];

    for (int i = 0; i < zones.length; i++) {
      final zone = zones[i];
      final zoneLatitude = zone['latitude'] ?? 0.0;
      final zoneLongitude = zone['longitude'] ?? 0.0;
      final radiusMeters = zone['radius'] ?? 100.0;

      if (isPointInGeofence(
        userLatitude,
        userLongitude,
        zoneLatitude,
        zoneLongitude,
        radiusMeters,
      )) {
        overlappingIndices.add(i);
      }
    }

    if (overlappingIndices.isNotEmpty) {
      Logger.debug(
        'Found ${overlappingIndices.length} overlapping zones at ($userLatitude, $userLongitude)',
      );
    }

    return overlappingIndices;
  }

  /// Get distance from user to zone boundary
  ///
  /// Parameters:
  ///   - userLatitude: User's current latitude
  ///   - userLongitude: User's current longitude
  ///   - zoneLatitude: Zone center latitude
  ///   - zoneLongitude: Zone center longitude
  ///   - radiusMeters: Zone radius in meters
  ///
  /// Returns:
  ///   - Positive value: meters inside zone (user inside)
  ///   - Negative value: abs() = meters outside zone (user outside)
  static double distanceToGeofenceBoundary(
    double userLatitude,
    double userLongitude,
    double zoneLatitude,
    double zoneLongitude,
    double radiusMeters,
  ) {
    final distanceToCenter = Geolocator.distanceBetween(
      zoneLatitude,
      zoneLongitude,
      userLatitude,
      userLongitude,
    );

    // Positive if inside, negative if outside
    return radiusMeters - distanceToCenter;
  }

  /// Smooth location updates to reduce false geofence triggers
  ///
  /// Uses a buffer to ensure user has moved significantly before
  /// triggering entry/exit events
  ///
  /// Parameters:
  ///   - userLatitude: User's current latitude
  ///   - userLongitude: User's current longitude
  ///   - lastInZoneLatitude: Last recorded in-zone position
  ///   - lastInZoneLongitude: Last recorded in-zone position
  ///   - minMovementMeters: Minimum distance to move before reconsidering state
  ///
  /// Returns:
  ///   - true if enough movement detected, false otherwise
  static bool hasMovedSignificantly(
    double userLatitude,
    double userLongitude,
    double lastLatitude,
    double lastLongitude,
    double minMovementMeters,
  ) {
    final movement = Geolocator.distanceBetween(
      lastLatitude,
      lastLongitude,
      userLatitude,
      userLongitude,
    );

    return movement >= minMovementMeters;
  }

  /// Calculate hysteresis-based zone state
  ///
  /// Helps prevent rapid entry/exit oscillation by adding a buffer zone
  ///
  /// Parameters:
  ///   - distanceToCenter: Distance from user to zone center
  ///   - radiusMeters: Zone radius
  ///   - hysteresisFactor: Factor to apply (0.9 = 10% smaller entry radius for exit)
  ///
  /// Returns:
  ///   - true if user is in zone considering hysteresis
  static bool isInZoneWithHysteresis(
    double distanceToCenter,
    double radiusMeters,
    double hysteresisFactor,
  ) {
    // Use smaller radius for exit to prevent oscillation
    final effectiveRadius = radiusMeters * hysteresisFactor;
    return distanceToCenter <= effectiveRadius;
  }

  /// Log geofence event with full context
  static void logGeofenceEvent(
    String eventType,
    String zoneName,
    double latitude,
    double longitude,
    double distanceToCenter,
    double zoneRadius,
  ) {
    Logger.info(
      '$eventType zone "$zoneName" at ($latitude, $longitude) - '
      'Distance: ${distanceToCenter.toStringAsFixed(2)}m, '
      'Radius: ${zoneRadius.toStringAsFixed(2)}m',
    );
  }
}
