import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../models/notification_types.dart';
import '../../models/sos_draft.dart';
import '../../widgets/place_actions.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tracking_widgets.dart';

class NotificationDetailsScreen extends StatefulWidget {
  const NotificationDetailsScreen({super.key, required this.notificationId});

  final String notificationId;

  @override
  State<NotificationDetailsScreen> createState() =>
      _NotificationDetailsScreenState();
}

class _NotificationDetailsScreenState
    extends State<NotificationDetailsScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;

  String get _path => 'users/$_uid/notifications/${widget.notificationId}';

  @override
  void initState() {
    super.initState();
    if (_uid != null) {
      // Opening a notification marks it as read
      FirebaseFirestore.instance
          .doc(_path)
          .update({'read': true}).catchError((_) {});
    }
  }

  List<String> _lines(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? [] : [text];
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'Notification Details',
          actions: [Call112Button()],
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            if (_uid == null)
              const InfoCard('Signed out', [Text('Please log in again.')])
            else
              LiveDocument(
                path: _path,
                builder: (data) =>
                    data == null ? _missing() : _details(data),
              ),
          ],
        ),
      ),
    );
  }

  Widget _missing() => const InfoCard('Not found', [
        Text(
          'This notification no longer exists.',
          style: TextStyle(color: ResqnetColors.muted),
        ),
      ]);

  Widget _details(Map<String, dynamic> data) {
    final n = Emergency(widget.notificationId, data);
    final (label, icon) = typeInfo(data['type']?.toString());
    final severity = n.text('severity', '');
    final safety = _lines(data['safetyInstructions']);
    final lat = n.latitude;
    final lng = n.longitude;
    final hasPoint =
        lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoCard(
          n.text('title', 'Notification'),
          [
            Wrap(
              spacing: ResqnetSpacing.sm,
              runSpacing: ResqnetSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  label: label,
                  foreground: ResqnetColors.navy,
                  background: ResqnetColors.navyTint,
                  icon: icon,
                ),
                if (severity.isNotEmpty)
                  StatusBadge.severity(severity, compact: false),
              ],
            ),
            const Divider(height: 24, color: ResqnetColors.divider),
            InfoRow('Affected area', n.text('area')),
            InfoRow('Date and time', formatDate(toDate(data['createdAt']))),
            const SizedBox(height: ResqnetSpacing.xs),
            Text(
              n.text('message', 'No details provided.'),
              style: const TextStyle(
                fontSize: 14,
                height: 1.45,
                color: ResqnetColors.textPrimary,
              ),
            ),
          ],
        ),
        InfoCard('Safety Instructions', [
          if (safety.isEmpty)
            const Text(
              'No safety instructions were provided.',
              style: TextStyle(color: ResqnetColors.muted),
            )
          else
            for (var i = 0; i < safety.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i == safety.length - 1 ? 0 : ResqnetSpacing.md,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ResqnetColors.navyTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: ResqnetColors.navy,
                        ),
                      ),
                    ),
                    const SizedBox(width: ResqnetSpacing.md),
                    Expanded(
                      child: Text(
                        safety[i],
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: ResqnetColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ]),
        InfoCard('Recommended Action', [
          Text(
            n.text('recommendedAction', 'No action was specified.'),
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: ResqnetColors.textPrimary,
            ),
          ),
          const SizedBox(height: ResqnetSpacing.md),
          ResqnetCard(
            margin: EdgeInsets.zero,
            color: ResqnetColors.redSoft,
            borderColor: ResqnetColors.red.withValues(alpha: 0.25),
            padding: const EdgeInsets.all(ResqnetSpacing.md),
            child: const Row(
              children: [
                Icon(Icons.call, color: ResqnetColors.red, size: 18),
                SizedBox(width: ResqnetSpacing.sm),
                Expanded(
                  child: Text(
                    'If life is in danger, call 112 immediately.',
                    style: TextStyle(
                      color: ResqnetColors.redDark,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ]),
        InfoCard('Related Location', [
          if (!hasPoint)
            const Text(
              'No map location was provided.',
              style: TextStyle(color: ResqnetColors.muted),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(ResqnetRadius.input),
              child: SizedBox(
                height: 210,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(lat, lng),
                    initialZoom: 13,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.resqnet_app',
                    ),
                    MarkerLayer(markers: [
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
                    ]),
                    SimpleAttributionLayer.singleLink(
                      text: 'OpenStreetMap contributors',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: ResqnetSpacing.md),
            OutlinedButton.icon(
              icon: const Icon(Icons.directions),
              label: const Text('Open in Maps'),
              onPressed: () => openDirections(context, lat: lat, lng: lng),
            ),
          ],
        ]),
      ],
    );
  }
}
