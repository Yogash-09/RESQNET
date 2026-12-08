import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../models/sos_draft.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tracking_widgets.dart';
import 'rescue_team_screen.dart';

class RescueTrackingScreen extends StatefulWidget {
  const RescueTrackingScreen({super.key, required this.reportId});

  final String reportId;

  @override
  State<RescueTrackingScreen> createState() => _RescueTrackingScreenState();
}

class _RescueTrackingScreenState extends State<RescueTrackingScreen> {
  final _map = MapController();
  late final Timer _timer;
  bool _mapReady = false;
  LatLng? _lastTeamPoint;

  @override
  void initState() {
    super.initState();
    // Keeps "minutes ago" correct while no new data arrives
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    _map.dispose();
    super.dispose();
  }

  LatLng? _validPoint(Emergency e) {
    final lat = e.latitude;
    final lng = e.longitude;
    if (lat == null || lng == null || lat.abs() > 90 || lng.abs() > 180) {
      return null;
    }
    return LatLng(lat, lng);
  }

  @override
  Widget build(BuildContext context) {
    final path = 'emergency_reports/${widget.reportId}';

    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'Emergency Tracking',
          actions: [Call112Button()],
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            LiveDocument(
              path: path,
              builder: (data) {
                if (data == null) {
                  return const InfoCard('Emergency Report', [
                    Text(
                      'Report not found.',
                      style: TextStyle(color: ResqnetColors.muted),
                    ),
                  ]);
                }
                final report = Emergency(widget.reportId, data);
                final closed = report.statusGroup == 'Resolved' ||
                    report.statusGroup == 'Rejected';
                final reportPoint = _validPoint(report);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InfoCard(
                      'Emergency Report',
                      [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: ResqnetColors.navyTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                typeIcon(report.category),
                                color: ResqnetColors.navy,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: ResqnetSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    report.type,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: ResqnetColors.navy,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: ResqnetSpacing.xs,
                                    runSpacing: ResqnetSpacing.xs,
                                    children: [
                                      StatusBadge.status(
                                        report.status,
                                        report.statusGroup,
                                      ),
                                      StatusBadge.severity(report.severity),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24, color: ResqnetColors.divider),
                        InfoRow(
                          'Report ID',
                          report.id,
                          trailing: IconButton(
                            tooltip: 'Copy Report ID',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 40,
                            ),
                            padding: EdgeInsets.zero,
                            icon: const Icon(
                              Icons.copy_outlined,
                              size: 18,
                              color: ResqnetColors.navy,
                            ),
                            onPressed: () => copyText(
                              context,
                              report.id,
                              label: 'Report ID copied',
                            ),
                          ),
                        ),
                        InfoRow('Location', report.address),
                        InfoRow('Description', report.text('description')),
                        InfoRow('Submitted', formatDate(report.createdAt)),
                        InfoRow(
                          'Last updated',
                          formatDate(toDate(data['updatedAt'])),
                        ),
                      ],
                    ),
                    LiveDocument(
                      path: '$path/assignment/current',
                      builder: (team) => _assignment(team, closed, reportPoint),
                    ),
                    InfoCard(
                      'Rescue Progress',
                      _timeline(report),
                      trailing: Text(
                        formatDate(toDate(data['updatedAt'])),
                        style: const TextStyle(
                          fontSize: 12,
                          color: ResqnetColors.muted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _assignment(
    Map<String, dynamic>? data,
    bool closed,
    LatLng? reportPoint,
  ) {
    if (data == null) {
      return InfoCard('Assigned Team', [
        Row(
          children: [
            const Icon(Icons.groups_outlined, color: ResqnetColors.muted),
            const SizedBox(width: ResqnetSpacing.sm),
            Expanded(
              child: Text(
                closed
                    ? 'No rescue team was recorded for this report.'
                    : 'No rescue team is assigned yet.',
                style: const TextStyle(color: ResqnetColors.textSecondary),
              ),
            ),
          ],
        ),
      ]);
    }

    final team = Emergency('current', data);
    final teamPoint = _validPoint(team);
    final located = toDate(data['locationUpdatedAt']);
    final age =
        located == null ? null : DateTime.now().difference(located).inMinutes;
    final eta = toDate(data['estimatedArrival']);
    final phone = team.text('contactPhone', '');
    final leader = team.text('leaderName', '');
    final assignmentStatus = team.text('assignmentStatus');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoCard(
          'Assigned Team',
          [
            InfoRow('Team', team.text('teamName')),
            if (team.text('teamId', '').isNotEmpty)
              InfoRow('Team ID', team.text('teamId')),
            if (leader.isNotEmpty) InfoRow('Leader', leader),
            InfoRow('Assignment status', assignmentStatus),
            // ETA is shown only when it was recorded, never calculated
            if (!closed && eta != null)
              InfoRow(
                'Estimated arrival',
                _etaLabel(eta),
                valueColor: eta.isBefore(DateTime.now())
                    ? ResqnetColors.red
                    : ResqnetColors.navy,
              ),
            InfoRow('Last updated', formatDate(toDate(data['updatedAt']))),
            const SizedBox(height: ResqnetSpacing.sm),
            Wrap(
              spacing: ResqnetSpacing.sm,
              runSpacing: ResqnetSpacing.sm,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.groups_outlined, size: 18),
                  label: const Text('Rescue Team Details'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          RescueTeamScreen(reportId: widget.reportId),
                    ),
                  ),
                ),
                if (phone.isNotEmpty)
                  FilledButton.icon(
                    icon: const Icon(Icons.call, size: 18),
                    label: const Text('Call Team'),
                    onPressed: () => callNumber(context, phone),
                  ),
              ],
            ),
          ],
          trailing: StatusBadge(
            label: assignmentStatus,
            foreground: ResqnetColors.navy,
            background: ResqnetColors.navyTint,
            icon: Icons.local_shipping_outlined,
          ),
        ),
        // Team location appears only if recorded and report is active
        if (!closed && teamPoint != null)
          InfoCard(
            'Team Location',
            [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: ResqnetSpacing.md,
                  vertical: ResqnetSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: (age == null || age > 5)
                      ? ResqnetColors.redSoft
                      : ResqnetColors.successSoft,
                  borderRadius: BorderRadius.circular(ResqnetRadius.input),
                ),
                child: Row(
                  children: [
                    Icon(
                      (age == null || age > 5)
                          ? Icons.warning_amber_rounded
                          : Icons.gps_fixed,
                      size: 16,
                      color: (age == null || age > 5)
                          ? ResqnetColors.red
                          : ResqnetColors.success,
                    ),
                    const SizedBox(width: ResqnetSpacing.sm),
                    Expanded(
                      child: Text(
                        age == null
                            ? 'Update time unknown. Location may be outdated.'
                            : age > 5
                                ? 'OUTDATED: last updated $age min ago.'
                                : 'Updated $age min ago.',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: (age == null || age > 5)
                              ? ResqnetColors.redDark
                              : ResqnetColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ResqnetSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(ResqnetRadius.input),
                child: SizedBox(
                  height: 220,
                  child: Stack(
                    children: [
                      _mapWidget(teamPoint, reportPoint),
                      Positioned(
                        right: ResqnetSpacing.sm,
                        top: ResqnetSpacing.sm,
                        child: Column(
                          children: [
                            _mapControl(
                              Icons.my_location,
                              'Center on team',
                              () => _map.move(teamPoint, 14),
                            ),
                            const SizedBox(height: 6),
                            _mapControl(
                              Icons.add,
                              'Zoom in',
                              () => _map.move(
                                _map.camera.center,
                                (_map.camera.zoom + 1).clamp(3, 18),
                              ),
                            ),
                            const SizedBox(height: 6),
                            _mapControl(
                              Icons.remove,
                              'Zoom out',
                              () => _map.move(
                                _map.camera.center,
                                (_map.camera.zoom - 1).clamp(3, 18),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (reportPoint != null) ...[
                const SizedBox(height: ResqnetSpacing.sm),
                const Wrap(
                  spacing: ResqnetSpacing.md,
                  runSpacing: ResqnetSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.fire_truck,
                            size: 15, color: ResqnetColors.navy),
                        SizedBox(width: 4),
                        Text(
                          'Rescue Team',
                          style: TextStyle(
                              fontSize: 12, color: ResqnetColors.muted),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.location_pin,
                            size: 16, color: ResqnetColors.red),
                        SizedBox(width: 2),
                        Text(
                          'Reported Emergency',
                          style: TextStyle(
                              fontSize: 12, color: ResqnetColors.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ),
      ],
    );
  }

  String _etaLabel(DateTime eta) {
    final now = DateTime.now();
    if (eta.isBefore(now)) {
      return '${formatDate(eta)} (time has passed)';
    }
    final mins = eta.difference(now).inMinutes;
    if (mins <= 1) return '${formatDate(eta)} (under 1 min)';
    return '${formatDate(eta)} (in $mins min)';
  }

  Widget _mapControl(IconData icon, String tip, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Tooltip(
          message: tip,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: ResqnetColors.navy),
          ),
        ),
      ),
    );
  }

  Widget _mapWidget(LatLng teamPoint, LatLng? reportPoint) {
    if (_mapReady &&
        (_lastTeamPoint == null ||
            _lastTeamPoint!.latitude != teamPoint.latitude ||
            _lastTeamPoint!.longitude != teamPoint.longitude)) {
      _lastTeamPoint = teamPoint;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _mapReady) {
          _map.move(teamPoint, _map.camera.zoom);
        }
      });
    }
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: teamPoint,
        initialZoom: 14,
        onMapReady: () {
          _mapReady = true;
          _lastTeamPoint = teamPoint;
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.resqnet_app',
        ),
        MarkerLayer(markers: [
          if (reportPoint != null)
            Marker(
              point: reportPoint,
              width: 40,
              height: 40,
              alignment: Alignment.topCenter,
              child: const Icon(
                Icons.location_pin,
                color: ResqnetColors.red,
                size: 40,
              ),
            ),
          Marker(
            point: teamPoint,
            width: 44,
            height: 44,
            child: Container(
              decoration: BoxDecoration(
                color: ResqnetColors.navy,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.fire_truck,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ]),
        SimpleAttributionLayer.singleLink(
          text: 'OpenStreetMap contributors',
        ),
      ],
    );
  }

  // Lists only the statuses actually recorded on the report
  List<Widget> _timeline(Emergency report) {
    final entries = <(String, DateTime?)>[('Submitted', report.createdAt)];
    final history = report.data['statusHistory'];

    if (history is List) {
      for (final item in history.whereType<Map>()) {
        final status = item['status']?.toString() ?? '';
        if (status.isNotEmpty && status.toLowerCase() != 'submitted') {
          entries.add((status, toDate(item['at'])));
        }
      }
    }
    if (entries.last.$1.toLowerCase() != report.status.toLowerCase()) {
      entries.add((report.status, toDate(report.data['updatedAt'])));
    }

    return [
      for (var i = 0; i < entries.length; i++)
        _TrackingTimelineItem(
          status: entries[i].$1,
          time: formatDate(entries[i].$2),
          isLatest: i == entries.length - 1,
          isLast: i == entries.length - 1,
        ),
    ];
  }
}

class _TrackingTimelineItem extends StatelessWidget {
  const _TrackingTimelineItem({
    required this.status,
    required this.time,
    required this.isLatest,
    required this.isLast,
  });

  final String status;
  final String time;
  final bool isLatest;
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
                  Icons.check_circle,
                  size: 22,
                  color: isLatest ? ResqnetColors.navy : ResqnetColors.muted,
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
              padding: EdgeInsets.only(bottom: isLast ? 0 : ResqnetSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    status,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: isLatest ? FontWeight.w800 : FontWeight.w600,
                      color: isLatest
                          ? ResqnetColors.navy
                          : ResqnetColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    time,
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
