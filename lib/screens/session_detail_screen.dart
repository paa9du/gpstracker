import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/location_record.dart';
import '../models/tracking_session.dart';
import '../services/database_service.dart';

class SessionDetailScreen extends StatefulWidget {
  final TrackingSession session;

  const SessionDetailScreen({super.key, required this.session});

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  late Future<List<LocationRecord>> _locationsFuture;

  @override
  void initState() {
    super.initState();
    _locationsFuture =
        DatabaseService.instance.getLocationsBySession(widget.session.id);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat('dd MMM yyyy').format(widget.session.startTime)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _StatChip(
                  icon: Icons.timer_outlined,
                  label: widget.session.formattedDuration,
                ),
                const SizedBox(width: 8),
                _StatChip(
                  icon: Icons.location_on_outlined,
                  label: '${widget.session.locationCount} points',
                ),
                if (widget.session.isActive) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'LIVE',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      body: FutureBuilder<List<LocationRecord>>(
        future: _locationsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final locations = snapshot.data ?? [];
          if (locations.isEmpty) {
            return const Center(
              child: Text('No locations recorded yet for this session.'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: locations.length,
            itemBuilder: (context, index) => _LocationTile(
              loc: locations[index],
              index: index + 1,
              isFirst: index == 0,
              isLast: index == locations.length - 1,
            ),
          );
        },
      ),
    );
  }
}

class _LocationTile extends StatelessWidget {
  final LocationRecord loc;
  final int index;
  final bool isFirst;
  final bool isLast;

  const _LocationTile({
    required this.loc,
    required this.index,
    required this.isFirst,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final timeFmt = DateFormat('HH:mm:ss');
    final dateFmt = DateFormat('dd MMM');

    return IntrinsicHeight(
      child: Row(
        children: [
          // Timeline column
          SizedBox(
            width: 40,
            child: Column(
              children: [
                if (!isFirst)
                  Container(width: 2, height: 16, color: cs.primaryContainer),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isFirst ? cs.primary : cs.primaryContainer,
                  ),
                  child: Center(
                    child: Text(
                      '$index',
                      style: TextStyle(
                        color:
                            isFirst ? cs.onPrimary : cs.onPrimaryContainer,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: cs.primaryContainer),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Content card
          Expanded(
            child: Card(
              elevation: 0,
              margin: EdgeInsets.only(bottom: isLast ? 0 : 8),
              color: cs.surfaceContainerHighest,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          timeFmt.format(loc.timestamp),
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        Text(
                          dateFmt.format(loc.timestamp),
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _DataRow('Lat', loc.latitude.toStringAsFixed(6)),
                    const SizedBox(height: 3),
                    _DataRow('Lng', loc.longitude.toStringAsFixed(6)),
                    const SizedBox(height: 3),
                    _DataRow('Acc', '±${loc.accuracy.toStringAsFixed(1)} m'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  final String label;
  final String value;

  const _DataRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        SizedBox(
          width: 32,
          child: Text(label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant)),
        ),
        Text(value,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(fontFamily: 'monospace')),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StatChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cs.onPrimaryContainer),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  color: cs.onPrimaryContainer,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
