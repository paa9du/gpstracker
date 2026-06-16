/// Represents a single tracking session (one press of START → STOP).
class TrackingSession {
  final String id;
  final DateTime startTime;
  final DateTime? endTime;
  final bool isActive;
  final int locationCount;

  const TrackingSession({
    required this.id,
    required this.startTime,
    this.endTime,
    required this.isActive,
    this.locationCount = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'start_time': startTime.millisecondsSinceEpoch,
      'end_time': endTime?.millisecondsSinceEpoch,
      'is_active': isActive ? 1 : 0,
    };
  }

  factory TrackingSession.fromMap(Map<String, dynamic> map) {
    return TrackingSession(
      id: map['id'] as String,
      startTime: DateTime.fromMillisecondsSinceEpoch(map['start_time'] as int),
      endTime: map['end_time'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['end_time'] as int)
          : null,
      isActive: (map['is_active'] as int) == 1,
      locationCount: (map['location_count'] as int?) ?? 0,
    );
  }

  Duration get duration {
    final end = endTime ?? DateTime.now();
    return end.difference(startTime);
  }

  String get formattedDuration {
    final d = duration;
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    }
    return '${d.inMinutes}m ${d.inSeconds.remainder(60)}s';
  }
}
