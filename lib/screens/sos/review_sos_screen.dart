import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../models/sos_draft.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';
import 'sos_success_screen.dart';

class ReviewSosScreen extends StatefulWidget {
  const ReviewSosScreen({super.key, required this.draft});

  final SosDraft draft;

  @override
  State<ReviewSosScreen> createState() => _ReviewSosScreenState();
}

class _ReviewSosScreenState extends State<ReviewSosScreen> {
  final _map = MapController();
  final _address = TextEditingController();
  // One ID per review, so retrying does not create a second report
  final _report =
      FirebaseFirestore.instance.collection('emergency_reports').doc();

  Future<void>? _write;
  LatLng? _point;
  double? _accuracy;
  bool _manual = false;
  bool _mapReady = false;
  bool _locating = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void dispose() {
    _address.dispose();
    _map.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _manual = false;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('GPS off');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(timeLimit: Duration(seconds: 15)),
      );
      // Do not overwrite a point the user picked while GPS was loading
      if (!mounted || _manual) return;
      setState(() {
        _point = LatLng(position.latitude, position.longitude);
        _accuracy = position.accuracy;
      });
      if (_mapReady) _map.move(_point!, 16);
    } catch (_) {
      if (mounted && !_manual) {
        _show('GPS unavailable. Tap the map to mark the location.');
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _show(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _submit() async {
    if (_sending) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final address = _address.text.trim();
    final point = _point;
    final d = widget.draft;

    if (uid == null) {
      return setState(() => _error = 'You are signed out. Call 112.');
    }
    if (point == null && address.isEmpty) {
      return setState(
          () => _error = 'Mark the map or type the address or a landmark.');
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      _write ??= _report.set({
        'userId': uid,
        'emergencyType': d.type,
        'severity': d.severity,
        'description': d.description.trim(),
        'peopleAffected': d.affected,
        'injuredCount': d.injured,
        'trappedCount': d.trapped,
        'requiredAssistance': d.assistance.toList(),
        'latitude': point?.latitude,
        'longitude': point?.longitude,
        'locationSource':
            point == null ? 'none' : (_manual ? 'manual' : 'gps'),
        'locationAccuracy': _manual ? null : _accuracy,
        'address': address,
        'status': 'Pending',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      // Completes only when the server has accepted the report
      await _write!.timeout(const Duration(seconds: 15));
    } on TimeoutException {
      _write = null;
      if (!mounted) return;
      return setState(() {
        _sending = false;
        _error = 'NOT CONFIRMED. The server has not received your report. '
            'Call 112 now. Tap Submit to check again.';
      });
    } catch (e) {
      _write = null;
      if (!mounted) return;
      return setState(() {
        _sending = false;
        _error = 'NOT SENT. Call 112 now. ($e)';
      });
    }

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => SosSuccessScreen(reportId: _report.id),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    // Details are fixed once a submission has started
    final locked = _sending || _write != null;

    return Theme(
      data: ResqnetTheme.light,
      child: PopScope(
        canPop: !_sending,
        child: Scaffold(
          backgroundColor: ResqnetColors.bg,
          appBar: const ResqnetAppBar(
            title: 'Confirm SOS',
            isDanger: true,
            actions: [Call112Button()],
          ),
          body: ListView(
            padding: const EdgeInsets.all(ResqnetSpacing.lg),
            children: [
              const Text(
                'Step 3 of 3. Tap the map to adjust.',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: ResqnetColors.muted,
                ),
              ),
              const SizedBox(height: ResqnetSpacing.sm),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(ResqnetRadius.card),
                  border: Border.all(color: ResqnetColors.border),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(ResqnetRadius.card),
                  child: SizedBox(
                    height: 210,
                    child: FlutterMap(
                      mapController: _map,
                      options: MapOptions(
                        initialCenter:
                            _point ?? const LatLng(20.5937, 78.9629),
                        initialZoom: _point == null ? 4 : 16,
                        onMapReady: () {
                          _mapReady = true;
                          if (_point != null) _map.move(_point!, 16);
                        },
                        onTap: (_, point) {
                          if (locked) return;
                          setState(() {
                            _point = point;
                            _manual = true;
                          });
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.resqnet_app',
                        ),
                        if (_point != null)
                          MarkerLayer(markers: [
                            Marker(
                              point: _point!,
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
              ),
              const SizedBox(height: ResqnetSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _point == null
                          ? (_locating
                              ? 'Getting GPS location...'
                              : 'No location marked')
                          : '${_point!.latitude.toStringAsFixed(5)}, '
                              '${_point!.longitude.toStringAsFixed(5)} '
                              '${_manual ? '(marked by you)' : '(GPS, ±${_accuracy?.round()} m)'}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: ResqnetColors.muted,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _locating || locked ? null : _locate,
                    icon: const Icon(Icons.my_location, size: 18),
                    label: const Text('Use GPS'),
                  ),
                ],
              ),
              const SizedBox(height: ResqnetSpacing.sm),
              TextField(
                controller: _address,
                enabled: !locked,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Address or nearby landmark',
                  labelText: 'Address or nearby landmark',
                ),
              ),
              const ResqnetSectionTitle('Review'),
              ResqnetCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: ResqnetColors.redSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        typeIcon(d.type),
                        color: ResqnetColors.red,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: ResqnetSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: ResqnetSpacing.sm,
                            runSpacing: ResqnetSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${d.type}, ${d.severity}',
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: ResqnetColors.navy,
                                ),
                              ),
                              StatusBadge.severity(d.severity),
                            ],
                          ),
                          const SizedBox(height: ResqnetSpacing.xs),
                          Text(
                            '${d.affected} affected, ${d.injured} injured, ${d.trapped} trapped',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: ResqnetColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Help: ${d.assistance.isEmpty ? 'Not specified' : d.assistance.join(', ')}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: ResqnetColors.muted,
                            ),
                          ),
                          if (d.description.trim().isNotEmpty) ...[
                            const SizedBox(height: ResqnetSpacing.xs),
                            Text(
                              d.description.trim(),
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: ResqnetColors.textPrimary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null)
                ResqnetCard(
                  color: ResqnetColors.redSoft,
                  borderColor: ResqnetColors.red.withValues(alpha: 0.35),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.error_outline,
                          color: ResqnetColors.red, size: 22),
                      const SizedBox(width: ResqnetSpacing.sm),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: ResqnetColors.redDark,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(ResqnetSpacing.lg),
              child: ResqnetPrimaryButton(
                label: _sending ? 'Sending...' : 'SUBMIT SOS',
                isDanger: true,
                height: 54,
                icon: Icons.sos,
                onPressed: _sending ? null : _submit,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
