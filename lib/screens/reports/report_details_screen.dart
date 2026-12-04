// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';
import 'rescue_tracking_screen.dart';

class ReportDetailsScreen extends StatefulWidget {
  const ReportDetailsScreen({super.key, required this.reportId});

  final String reportId;

  @override
  State<ReportDetailsScreen> createState() => _ReportDetailsScreenState();
}

class _ReportDetailsScreenState extends State<ReportDetailsScreen> {
  late final _stream = FirebaseFirestore.instance
      .collection('emergency_reports')
      .doc(widget.reportId)
      .snapshots();

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(title: 'Report Details'),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const ResqnetEmptyState(
                icon: Icons.error_outline,
                message: 'Could not load this report.',
              );
            }
            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: ResqnetColors.navy),
              );
            }
            final data = snapshot.data!.data();
            if (data == null) {
              return const ResqnetEmptyState(
                icon: Icons.search_off,
                message: 'Report not found.',
              );
            }
            final cached = snapshot.data!.metadata.isFromCache;
            return _body(Emergency(snapshot.data!.id, data), cached);
          },
        ),
      ),
    );
  }

  Widget _body(Emergency r, bool cached) {
    final lat = r.latitude;
    final lng = r.longitude;
    final team = r.text(
      'assignedTeamName',
      r.text('assignedTeamId', 'Not assigned'),
    );
    final teamContact = r.text('assignedTeamContact');
    final description = r.text('description');

    return ListView(
      padding: const EdgeInsets.all(ResqnetSpacing.lg),
      children: [
        if (cached) const ResqnetCacheBanner(),

        // Summary Header Card
        ResqnetCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: ResqnetSpacing.sm,
                      runSpacing: ResqnetSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          r.type,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: ResqnetColors.navy,
                          ),
                        ),
                        StatusBadge.status(r.status, r.statusGroup),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ResqnetSpacing.xs),
              Text(
                'ID: ${r.id}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: ResqnetColors.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: ResqnetSpacing.sm),
              Wrap(
                spacing: ResqnetSpacing.sm,
                runSpacing: ResqnetSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusBadge.severity(r.severity),
                  Text(
                    'People affected: ${r.text('peopleAffected')}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: ResqnetColors.textSecondary,
                    ),
                  ),
                ],
              ),
              if (description != 'Not available') ...[
                const SizedBox(height: ResqnetSpacing.sm),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 14,
                    color: ResqnetColors.textPrimary,
                  ),
                ),
              ],
              const Divider(height: 24, color: ResqnetColors.divider),
              _row('Location', r.address),
              _row('Reported', formatDate(r.createdAt)),
            ],
          ),
        ),

        // Rescue Team Card
        ResqnetCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Rescue team',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: ResqnetColors.navy,
                ),
              ),
              const SizedBox(height: ResqnetSpacing.sm),
              _row('Assigned team', team),
              _row('Team contact', teamContact),
              _row('Current status', r.status),
              const SizedBox(height: ResqnetSpacing.sm),
              OutlinedButton.icon(
                icon: const Icon(Icons.track_changes_outlined),
                label: const Text('Live Emergency Tracking'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RescueTrackingScreen(reportId: r.id),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Status Timeline Card
        ResqnetCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Status timeline',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: ResqnetColors.navy,
                ),
              ),
              const SizedBox(height: ResqnetSpacing.md),
              ..._timeline(r),
            ],
          ),
        ),

        // Map Preview Card
        ResqnetCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Location',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: ResqnetColors.navy,
                ),
              ),
              const SizedBox(height: ResqnetSpacing.sm),
              if (lat == null || lng == null)
                const Text(
                  'No GPS coordinates saved for this report.',
                  style: TextStyle(color: ResqnetColors.muted),
                )
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(ResqnetRadius.input),
                  child: SizedBox(
                    height: 170,
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: LatLng(lat, lng),
                        initialZoom: 15,
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.none,
                        ),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.resqnet_app',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: LatLng(lat, lng),
                              width: 44,
                              height: 44,
                              alignment: Alignment.topCenter,
                              child: const Icon(
                                Icons.location_pin,
                                color: ResqnetColors.red,
                                size: 44,
                              ),
                            ),
                          ],
                        ),
                        SimpleAttributionLayer.singleLink(
                          text: 'OpenStreetMap contributors',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: ResqnetSpacing.sm),
                Text(
                  '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: ResqnetColors.muted,
                  ),
                ),
                const SizedBox(height: ResqnetSpacing.sm),
                OutlinedButton.icon(
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('View on Map'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _ReportMap(LatLng(lat, lng)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // Shows only what the report actually records
  List<Widget> _timeline(Emergency r) {
    final history = r.data['statusHistory'];
    final entries = <(String, DateTime?)>[('Submitted', r.createdAt)];

    if (history is List) {
      for (final item in history.whereType<Map>()) {
        final status = item['status']?.toString() ?? '';
        if (status.isNotEmpty && status.toLowerCase() != 'submitted') {
          entries.add((status, toDate(item['at'])));
        }
      }
    }
    final last = entries.last.$1.toLowerCase();
    if (last != r.status.toLowerCase() && r.data['status'] != null) {
      entries.add((r.status, toDate(r.data['updatedAt'])));
    }

    final showNotYetResolved =
        r.statusGroup != 'Resolved' && r.statusGroup != 'Rejected';

    final items = <(String, String, bool)>[
      for (final (status, time) in entries) (status, formatDate(time), true),
      if (showNotYetResolved) ('Resolved', 'Not yet', false),
    ];

    return [
      for (var i = 0; i < items.length; i++)
        _TimelineRow(
          title: items[i].$1,
          subtitle: items[i].$2,
          completed: items[i].$3,
          isLast: i == items.length - 1,
        ),
    ];
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label: ',
                style: const TextStyle(
                  color: ResqnetColors.muted,
                  fontSize: 13.5,
                ),
              ),
              TextSpan(
                text: value,
                style: const TextStyle(
                  color: ResqnetColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      );
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.title,
    required this.subtitle,
    required this.completed,
    required this.isLast,
  });

  final String title;
  final String subtitle;
  final bool completed;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Icon(
                  completed ? Icons.check_circle : Icons.circle,
                  size: 22,
                  color: completed
                      ? ResqnetColors.navy
                      : ResqnetColors.border,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: ResqnetColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: ResqnetSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: isLast ? 0 : ResqnetSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: completed
                          ? ResqnetColors.textPrimary
                          : ResqnetColors.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: ResqnetColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportMap extends StatelessWidget {
  const _ReportMap(this.point);

  final LatLng point;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        appBar: const ResqnetAppBar(title: 'Reported Location'),
        body: FlutterMap(
          options: MapOptions(initialCenter: point, initialZoom: 15),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.resqnet_app',
            ),
            MarkerLayer(markers: [
              Marker(
                point: point,
                width: 44,
                height: 44,
                alignment: Alignment.topCenter,
                child: const Icon(
                  Icons.location_pin,
                  color: ResqnetColors.red,
                  size: 44,
                ),
              ),
            ]),
            SimpleAttributionLayer.singleLink(
              text: 'OpenStreetMap contributors',
            ),
          ],
        ),
      ),
    );
  }
}
