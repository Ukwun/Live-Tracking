class User {
  final String id;
  final String email;
  final String fullName;
  final double latitude;
  final double longitude;
  final DateTime lastLocationUpdate;
  final List<EmergencyContact> emergencyContacts;

  User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.latitude,
    required this.longitude,
    required this.lastLocationUpdate,
    this.emergencyContacts = const [],
  });

  factory User.fromMap(Map<String, dynamic> map, String id) {
    return User(
      id: id,
      email: map['email'] ?? '',
      fullName: map['fullName'] ?? '',
      latitude: (map['latitude'] ?? 0.0).toDouble(),
      longitude: (map['longitude'] ?? 0.0).toDouble(),
      lastLocationUpdate: map['lastLocationUpdate'] != null
          ? DateTime.parse(map['lastLocationUpdate'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'fullName': fullName,
      'latitude': latitude,
      'longitude': longitude,
      'lastLocationUpdate': lastLocationUpdate.toIso8601String(),
    };
  }
}

class EmergencyContact {
  final String id;
  final String name;
  final String phone;
  final DateTime addedAt;

  EmergencyContact({
    required this.id,
    required this.name,
    required this.phone,
    required this.addedAt,
  });

  factory EmergencyContact.fromMap(Map<String, dynamic> map, String id) {
    return EmergencyContact(
      id: id,
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      addedAt: map['addedAt'] != null
          ? DateTime.parse(map['addedAt'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {'name': name, 'phone': phone, 'addedAt': addedAt.toIso8601String()};
  }
}
