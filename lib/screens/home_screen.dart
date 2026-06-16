import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import '../services/battery_service.dart';
import '../services/location_service.dart';
import '../services/database_service.dart';
import '../models/location_record.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // ── State ──────────────────────────────────────────────────────────────────
  bool _isTracking = false;
  String? _activeSessionId;
  LocationRecord? _lastLocation;
  int _sessionLocationCount = 0;

  int _batteryLevel = -1;
  String _batteryState = 'unknown';

  StreamSubscription<int>? _batterySub;
  StreamSubscription<String>? _batteryStateSub;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    // Restore tracking state (e.g. after app is reopened mid-session).
    final isRunning = await LocationService.isTracking;
    final sessionId = await DatabaseService.instance.getActiveSessionId();
    final lastLoc = await DatabaseService.instance.getLatestLocation();

    if (mounted) {
      setState(() {
        _isTracking = isRunning;
        _activeSessionId = sessionId;
        _lastLocation = lastLoc;
      });
    }

    if (isRunning && sessionId != null) {
      _refreshSessionCount(sessionId);
    }

    // Battery monitoring via platform channel.
    final battery = BatteryService.instance;
    await battery.startMonitoring(interval: const Duration(seconds: 30));

    _batterySub = battery.levelStream.listen((level) {
      if (mounted) setState(() => _batteryLevel = level);
    });
    _batteryStateSub = battery.stateStream.listen((state) {
      if (mounted) setState(() => _batteryState = state);
    });

    setState(() {
      _batteryLevel = battery.currentLevel;
      _batteryState = battery.currentState;
    });

    // Listen for location updates from the background isolate.
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
  }

  void _onTaskData(Object data) {
    if (data is! Map) return;
    final type = data['type'] as String?;
    if (type == 'location_update' && _activeSessionId != null) {
      final record = LocationRecord(
        latitude: data['latitude'] as double,
        longitude: data['longitude'] as double,
        timestamp: DateTime.parse(data['timestamp'] as String),
        accuracy: data['accuracy'] as double,
        sessionId: _activeSessionId!,
      );
      if (mounted) {
        setState(() {
          _lastLocation = record;
          _sessionLocationCount++;
        });
      }
    }
  }

  @override
  void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    _batterySub?.cancel();
    _batteryStateSub?.cancel();
    super.dispose();
  }

  // ── Tracking control ───────────────────────────────────────────────────────

  Future<void> _startTracking() async {
    final hasPermission = await LocationService.requestPermissions();
    if (!hasPermission) {
      _showSnack('Location permission denied. Please grant it in Settings.');
      return;
    }

    setState(() => _isTracking = true);

    final sessionId = await LocationService.startTracking();
    if (sessionId == null) {
      setState(() => _isTracking = false);
      _showSnack('Failed to start tracking. Please try again.');
      return;
    }

    setState(() {
      _activeSessionId = sessionId;
      _sessionLocationCount = 0;
      _lastLocation = null;
    });
  }

  Future<void> _stopTracking() async {
    setState(() => _isTracking = false);
    await LocationService.stopTracking(_activeSessionId);
    setState(() => _activeSessionId = null);
    _showSnack('Session saved.');
  }

  Future<void> _refreshSessionCount(String sessionId) async {
    final locs =
        await DatabaseService.instance.getLocationsBySession(sessionId);
    if (mounted) setState(() => _sessionLocationCount = locs.length);
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GPS Tracker'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _BatteryIndicator(
              level: _batteryLevel,
              state: _batteryState,
            ),
          ),
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HistoryScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusCard(
                isTracking: _isTracking,
                sessionLocationCount: _sessionLocationCount,
              ),
              const SizedBox(height: 16),
              _BatteryCard(level: _batteryLevel, state: _batteryState),
              const SizedBox(height: 16),
              _LastLocationCard(location: _lastLocation),
              const Spacer(),

              // ── START button ─────────────────────────────────────────────
              if (!_isTracking)
                FilledButton.icon(
                  onPressed: _startTracking,
                  icon: const Icon(Icons.play_arrow_rounded, size: 28),
                  label: const Text(
                    'START TRACKING',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                )

              // ── STOP button ──────────────────────────────────────────────
              else
                FilledButton.icon(
                  onPressed: _stopTracking,
                  icon: const Icon(Icons.stop_rounded, size: 28),
                  label: const Text(
                    'STOP TRACKING',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),

              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoryScreen()),
                ),
                icon: const Icon(Icons.list_alt_rounded),
                label: const Text('View History'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

class _StatusCard extends StatelessWidget {
  final bool isTracking;
  final int sessionLocationCount;

  const _StatusCard({
    required this.isTracking,
    required this.sessionLocationCount,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: isTracking ? Colors.green.shade50 : cs.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isTracking ? Colors.green : Colors.grey,
                boxShadow: isTracking
                    ? [
                        BoxShadow(
                          color: Colors.green.withOpacity(0.5),
                          blurRadius: 8,
                          spreadRadius: 2,
                        )
                      ]
                    : null,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTracking ? 'Tracking Active' : 'Not Tracking',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isTracking
                              ? Colors.green.shade800
                              : cs.onSurfaceVariant,
                        ),
                  ),
                  Text(
                    isTracking
                        ? '$sessionLocationCount point${sessionLocationCount == 1 ? '' : 's'} recorded this session'
                        : 'Press START to begin recording',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: isTracking
                              ? Colors.green.shade700
                              : cs.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            if (isTracking)
              const Icon(Icons.gps_fixed, color: Colors.green, size: 28),
          ],
        ),
      ),
    );
  }
}

class _BatteryCard extends StatelessWidget {
  final int level;
  final String state;

  const _BatteryCard({required this.level, required this.state});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isCharging = state == 'charging';
    final displayLevel = level < 0 ? 'N/A' : '$level%';

    Color batteryColor = Colors.green;
    if (level >= 0 && level <= 20) {
      batteryColor = Colors.red;
    } else if (level > 20 && level <= 50) {
      batteryColor = Colors.orange;
    }

    return Card(
      elevation: 0,
      color: cs.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Icon(
              isCharging
                  ? Icons.battery_charging_full_rounded
                  : _batteryIcon(level),
              color: batteryColor,
              size: 32,
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Battery',
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                Row(
                  children: [
                    Text(
                      displayLevel,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: batteryColor,
                          ),
                    ),
                    if (isCharging) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.bolt, color: Colors.amber, size: 18),
                      Text('Charging',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _batteryIcon(int level) {
    if (level < 0) return Icons.battery_unknown_rounded;
    if (level <= 10) return Icons.battery_0_bar_rounded;
    if (level <= 25) return Icons.battery_1_bar_rounded;
    if (level <= 40) return Icons.battery_2_bar_rounded;
    if (level <= 55) return Icons.battery_3_bar_rounded;
    if (level <= 70) return Icons.battery_4_bar_rounded;
    if (level <= 85) return Icons.battery_5_bar_rounded;
    return Icons.battery_full_rounded;
  }
}

class _LastLocationCard extends StatelessWidget {
  final LocationRecord? location;

  const _LastLocationCard({this.location});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      color: cs.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_on_rounded, color: cs.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Last Recorded Location',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (location == null)
              Text(
                'No location recorded yet',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: cs.onSurfaceVariant),
              )
            else ...[
              _CoordRow('Latitude', location!.latitude.toStringAsFixed(6)),
              const SizedBox(height: 4),
              _CoordRow('Longitude', location!.longitude.toStringAsFixed(6)),
              const SizedBox(height: 4),
              _CoordRow(
                  'Accuracy', '±${location!.accuracy.toStringAsFixed(1)} m'),
              const SizedBox(height: 4),
              _CoordRow(
                'Time',
                _formatTime(location!.timestamp),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    final day = dt.day.toString().padLeft(2, '0');
    final mon = dt.month.toString().padLeft(2, '0');
    return '$day/$mon/${dt.year}  $h:$m:$s';
  }
}

class _CoordRow extends StatelessWidget {
  final String label;
  final String value;

  const _CoordRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _BatteryIndicator extends StatelessWidget {
  final int level;
  final String state;

  const _BatteryIndicator({required this.level, required this.state});

  @override
  Widget build(BuildContext context) {
    if (level < 0) return const SizedBox.shrink();
    final isCharging = state == 'charging';
    Color color = Colors.green;
    if (level <= 20) color = Colors.red;
    else if (level <= 50) color = Colors.orange;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isCharging
              ? Icons.battery_charging_full_rounded
              : Icons.battery_full_rounded,
          color: color,
          size: 20,
        ),
        const SizedBox(width: 4),
        Text('$level%',
            style: TextStyle(color: color, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
