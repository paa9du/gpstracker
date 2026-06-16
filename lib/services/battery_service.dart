import 'dart:async';
import 'package:flutter/services.dart';

/// Communicates with the native Android (Kotlin) and iOS (Swift)
/// platform implementations via a MethodChannel.
///
/// Channel: "com.example.gps_tracking/battery"
/// Methods:
///   getBatteryLevel  → int    (0–100)
///   getBatteryState  → String ("charging" | "discharging")
class BatteryService {
  BatteryService._internal();
  static final BatteryService instance = BatteryService._internal();

  static const MethodChannel _channel =
      MethodChannel('com.example.gps_tracking/battery');

  int _level = -1;
  String _state = 'unknown';
  Timer? _timer;

  final _levelController = StreamController<int>.broadcast();
  final _stateController = StreamController<String>.broadcast();

  Stream<int> get levelStream => _levelController.stream;
  Stream<String> get stateStream => _stateController.stream;

  int get currentLevel => _level;
  String get currentState => _state;

  /// Fetches battery info immediately and starts periodic refresh.
  Future<void> startMonitoring({
    Duration interval = const Duration(seconds: 30),
  }) async {
    await _refresh();
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => _refresh());
  }

  void stopMonitoring() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _refresh() async {
    await Future.wait([_fetchLevel(), _fetchState()]);
  }

  Future<void> _fetchLevel() async {
    try {
      final level = await _channel.invokeMethod<int>('getBatteryLevel');
      if (level != null && level != _level) {
        _level = level;
        _levelController.add(_level);
      }
    } on PlatformException catch (e) {
      if (_level != -1) {
        _level = -1;
        _levelController.add(_level);
      }
      // ignore: avoid_print
      print('[BatteryService] getBatteryLevel error: ${e.message}');
    }
  }

  Future<void> _fetchState() async {
    try {
      final state = await _channel.invokeMethod<String>('getBatteryState');
      if (state != null && state != _state) {
        _state = state;
        _stateController.add(_state);
      }
    } on PlatformException catch (e) {
      // ignore: avoid_print
      print('[BatteryService] getBatteryState error: ${e.message}');
    }
  }

  void dispose() {
    stopMonitoring();
    _levelController.close();
    _stateController.close();
  }
}
