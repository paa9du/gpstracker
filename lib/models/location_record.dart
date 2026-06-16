/// A single GPS location reading captured during a tracking session.
class LocationRecord {
  final int? id;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final double accuracy;
  final String sessionId;

  const LocationRecord({
    this.id,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.accuracy,
    required this.sessionId,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'accuracy': accuracy,
      'session_id': sessionId,
    };
  }

  factory LocationRecord.fromMap(Map<String, dynamic> map) {
    return LocationRecord(
      id: map['id'] as int?,
      latitude: map['latitude'] as double,
      longitude: map['longitude'] as double,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      accuracy: map['accuracy'] as double,
      sessionId: map['session_id'] as String,
    );
  }

  @override
  String toString() =>
      'LocationRecord(lat: $latitude, lng: $longitude, '
      'accuracy: ${accuracy.toStringAsFixed(1)}m, ts: $timestamp)';
}
