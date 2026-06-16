import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'database_service.dart';
import '../models/location_record.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Top-level callback – MUST be annotated with @pragma('vm:entry-point') so it
// survives tree-shaking in release builds.
// ─────────────────────────────────────────────────────────────────────────────
@pragma('vm:entry-point')
void startLocationCallback() {
  FlutterForegroundTask.setTaskHandler(LocationTaskHandler());
}

// ─────────────────────────────────────────────────────────────────────────────
// Background task handler – runs inside the foreground-service isolate.
// onRepeatEvent is fired every 60 s (configured in main.dart).
// ─────────────────────────────────────────────────────────────────────────────
class LocationTaskHandler extends TaskHandler {
  String? _activeSessionId;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // Re-open DB in this isolate and pick up the active session.
    _activeSessionId = await DatabaseService.instance.getActiveSessionId();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _captureAndStore();
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    // Do NOT close the database here: sqflite shares the native connection
    // by file path across isolates/engines, so closing it from this
    // background isolate would also break the main UI isolate's connection
    // to the same file while the app is still running.
  }

  /// Receives data sent from the main isolate via
  /// [FlutterForegroundTask.sendDataToTask].
  @override
  void onReceiveData(Object data) {
    if (data is Map && data['action'] == 'update_session') {
      _activeSessionId = data['sessionId'] as String?;
    }
  }

  Future<void> _captureAndStore() async {
    // Refresh session ID in case it was just created.
    _activeSessionId ??= await DatabaseService.instance.getActiveSessionId();
    if (_activeSessionId == null) return;

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final record = LocationRecord(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: DateTime.now(),
        accuracy: position.accuracy,
        sessionId: _activeSessionId!,
      );

      await DatabaseService.instance.insertLocation(record);

      // Notify the UI isolate (when the app is open).
      FlutterForegroundTask.sendDataToMain({
        'type': 'location_update',
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'timestamp': DateTime.now().toIso8601String(),
      });

      // Update the persistent notification with latest fix.
      final latStr = position.latitude.toStringAsFixed(5);
      final lngStr = position.longitude.toStringAsFixed(5);
      final now = DateTime.now();
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      await FlutterForegroundTask.updateService(
        notificationTitle: 'GPS Tracker – Active',
        notificationText: '$latStr, $lngStr  ·  $timeStr',
      );
    } catch (e) {
      FlutterForegroundTask.sendDataToMain({
        'type': 'error',
        'message': e.toString(),
      });
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LocationService – called from the UI to manage the foreground service.
// ─────────────────────────────────────────────────────────────────────────────
class LocationService {
  LocationService._();

  /// Requests location + notification permissions.
  /// Returns true when at least WhenInUse permission is granted.
  static Future<bool> requestPermissions() async {
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return false;
    }

    // Background location (Android 10+ shows a separate dialog).
    final bgStatus = await Permission.locationAlways.status;
    if (!bgStatus.isGranted) {
      await Permission.locationAlways.request();
    }

    // Notification permission (Android 13+).
    await Permission.notification.request();

    return perm == LocationPermission.whileInUse ||
        perm == LocationPermission.always;
  }

  /// Starts the foreground service and creates a new DB session.
  /// Returns the session ID on success, null on failure.
  static Future<String?> startTracking() async {
    final isRunning = await FlutterForegroundTask.isRunningService;
    if (isRunning) return null;

    final sessionId = await DatabaseService.instance.createSession();

    final result = await FlutterForegroundTask.startService(
      serviceId: 256,
      notificationTitle: 'GPS Tracker – Active',
      notificationText: 'Waiting for first GPS fix…',
      callback: startLocationCallback,
    );

    if (result is ServiceRequestFailure) {
      debugPrint('LocationService.startTracking failed: ${result.error}');
      await DatabaseService.instance.endSession(sessionId);
      return null;
    }

    // Tell the background isolate which session to write to.
    FlutterForegroundTask.sendDataToTask({
      'action': 'update_session',
      'sessionId': sessionId,
    });

    return sessionId;
  }

  /// Stops the foreground service and marks the session as ended.
  static Future<void> stopTracking(String? sessionId) async {
    if (sessionId != null) {
      await DatabaseService.instance.endSession(sessionId);
    }
    await FlutterForegroundTask.stopService();
  }

  /// Whether the foreground service is currently running.
  static Future<bool> get isTracking => FlutterForegroundTask.isRunningService;
}
