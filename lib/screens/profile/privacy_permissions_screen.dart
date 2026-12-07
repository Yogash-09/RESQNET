import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tracking_widgets.dart';

class PrivacyPermissionsScreen extends StatefulWidget {
  const PrivacyPermissionsScreen({super.key});

  @override
  State<PrivacyPermissionsScreen> createState() =>
      _PrivacyPermissionsScreenState();
}

class _PrivacyPermissionsScreenState extends State<PrivacyPermissionsScreen> {
  bool _loading = true;
  bool _gpsEnabled = false;
  LocationPermission _permission = LocationPermission.denied;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() => _loading = true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      final perm = await Geolocator.checkPermission();
      if (!mounted) return;
      setState(() {
        _gpsEnabled = enabled;
        _permission = perm;
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  String _permLabel(LocationPermission p) => switch (p) {
        LocationPermission.always => 'Always Allowed',
        LocationPermission.whileInUse => 'Allowed While In Use',
        LocationPermission.deniedForever => 'Denied Permanently',
        LocationPermission.denied => 'Denied',
        LocationPermission.unableToDetermine => 'Unknown',
      };

  @override
  Widget build(BuildContext context) {
    final granted = _permission == LocationPermission.always ||
        _permission == LocationPermission.whileInUse;

    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(title: 'Privacy & Permissions'),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            InfoCard(
              'Location & GPS',
              [
                if (_loading)
                  const LinearProgressIndicator(color: ResqnetColors.navy)
                else ...[
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Device GPS Service',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      StatusBadge(
                        label: _gpsEnabled ? 'On' : 'Off',
                        foreground: _gpsEnabled
                            ? ResqnetColors.success
                            : ResqnetColors.red,
                        background: _gpsEnabled
                            ? ResqnetColors.successSoft
                            : ResqnetColors.redSoft,
                        icon: _gpsEnabled
                            ? Icons.gps_fixed
                            : Icons.gps_off,
                      ),
                    ],
                  ),
                  const SizedBox(height: ResqnetSpacing.sm),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Location Permission',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      StatusBadge(
                        label: _permLabel(_permission),
                        foreground: granted
                            ? ResqnetColors.success
                            : ResqnetColors.warning,
                        background: granted
                            ? ResqnetColors.successSoft
                            : ResqnetColors.warningSoft,
                        icon: granted
                            ? Icons.check_circle_outline
                            : Icons.warning_amber_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: ResqnetSpacing.md),
                  if (_permission == LocationPermission.deniedForever)
                    const Padding(
                      padding: EdgeInsets.only(bottom: ResqnetSpacing.sm),
                      child: Text(
                        'Permission is permanently denied. Open App Settings to enable location.',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: ResqnetColors.red,
                        ),
                      ),
                    ),
                  Wrap(
                    spacing: ResqnetSpacing.sm,
                    runSpacing: ResqnetSpacing.sm,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.my_location, size: 18),
                        label: const Text('Request Permission'),
                        onPressed: () async {
                          await Geolocator.requestPermission();
                          _check();
                        },
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.settings_outlined, size: 18),
                        label: const Text('App Settings'),
                        onPressed: () => Geolocator.openAppSettings(),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.location_searching, size: 18),
                        label: const Text('GPS Settings'),
                        onPressed: () => Geolocator.openLocationSettings(),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            const InfoCard('How RESQNET Uses Your Data', [
              Text(
                '• Location: Used to attach coordinates to SOS reports and compute straight-line distance to hospitals and shelters.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ResqnetColors.textSecondary,
                ),
              ),
              SizedBox(height: ResqnetSpacing.sm),
              Text(
                '• Public Map Privacy: Verified public incidents shown on the map do not expose your personal name, phone number, or account details.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ResqnetColors.textSecondary,
                ),
              ),
              SizedBox(height: ResqnetSpacing.sm),
              Text(
                '• Notifications: Stored under your account to deliver disaster alerts and report status updates.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ResqnetColors.textSecondary,
                ),
              ),
            ]),
            ResqnetCard(
              color: ResqnetColors.navyTint,
              child: const Text(
                'You can review or update your profile and emergency contacts anytime from your Profile tab.',
                style: TextStyle(
                  fontSize: 13,
                  color: ResqnetColors.navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
