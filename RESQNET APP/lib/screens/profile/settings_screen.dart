import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  bool _loading = true;
  bool _disasterAlerts = true;
  bool _rescueUpdates = true;
  bool _useMetric = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_uid == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .get()
          .timeout(const Duration(seconds: 10));
      final prefs = doc.data()?['preferences'];
      if (prefs is Map) {
        _disasterAlerts = prefs['disasterAlerts'] != false;
        _rescueUpdates = prefs['rescueUpdates'] != false;
        _useMetric = prefs['useMetric'] != false;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _savePref(
    String key,
    bool value,
    VoidCallback rollback,
  ) async {
    if (_uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(_uid).set({
        'preferences': {key: value},
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      if (!mounted) return;
      setState(rollback);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save preference.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(title: 'Settings'),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: ResqnetColors.navy),
              )
            : ListView(
                padding: const EdgeInsets.all(ResqnetSpacing.lg),
                children: [
                  const ResqnetSectionTitle('Notifications', topPadding: 0),
                  ResqnetCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ResqnetSpacing.lg,
                      vertical: ResqnetSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeThumbColor: ResqnetColors.navy,
                          title: const Text('Disaster Alerts'),
                          subtitle: const Text(
                            'Receive severe weather and hazard notices',
                          ),
                          value: _disasterAlerts,
                          onChanged: (v) {
                            final prev = _disasterAlerts;
                            setState(() => _disasterAlerts = v);
                            _savePref(
                              'disasterAlerts',
                              v,
                              () => _disasterAlerts = prev,
                            );
                          },
                        ),
                        const Divider(height: 1, color: ResqnetColors.divider),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeThumbColor: ResqnetColors.navy,
                          title: const Text('Rescue Status Updates'),
                          subtitle: const Text(
                            'Updates when your emergency report progresses',
                          ),
                          value: _rescueUpdates,
                          onChanged: (v) {
                            final prev = _rescueUpdates;
                            setState(() => _rescueUpdates = v);
                            _savePref(
                              'rescueUpdates',
                              v,
                              () => _rescueUpdates = prev,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const ResqnetSectionTitle('Display'),
                  ResqnetCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ResqnetSpacing.lg,
                      vertical: ResqnetSpacing.xs,
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: ResqnetColors.navy,
                      title: const Text('Metric Distance (m / km)'),
                      subtitle: const Text(
                        'Show distances in meters and kilometers',
                      ),
                      value: _useMetric,
                      onChanged: (v) {
                        final prev = _useMetric;
                        setState(() => _useMetric = v);
                        _savePref('useMetric', v, () => _useMetric = prev);
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
