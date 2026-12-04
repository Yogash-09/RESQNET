// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/status_badge.dart';
import '../reports/report_details_screen.dart';

class _MapSelection {
  const _MapSelection({
    required this.title,
    required this.subtitle,
    required this.statusLine,
    required this.lines,
    this.severity,
    this.reportId,
  });

  final String title;
  final String subtitle;
  final String statusLine;
  final List<String> lines;
  final String? severity;
  final String? reportId;
}

class DisasterMapScreen extends StatefulWidget {
  const DisasterMapScreen({super.key});

  @override
  State<DisasterMapScreen> createState() => _DisasterMapScreenState();
}

class _DisasterMapScreenState extends State<DisasterMapScreen> {
  final _map = MapController();
  final _subscriptions = <StreamSubscription>[];
  // Results are kept separately for each data source
  final _data = <String, List<Emergency>>{};
  final _failed = <String>{};

  LatLng? _me;
  String _filter = 'All Emergencies';
  String _query = '';
  bool _showReports = true;
  bool _showZones = true;
  bool _showPlaces = true;
  bool _mapReady = false;
  bool _tileError = false;
  _MapSelection? _selected;

  @override
  void initState() {
    super.initState();
    _listen();
    _locate();
  }

  void _listen() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    _failed.clear();

    final db = FirebaseFirestore.instance;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final sources = <String, Query<Map<String, dynamic>>>{
      if (uid != null)
        'mine': db
            .collection('emergency_reports')
            .where('userId', isEqualTo: uid),
      // Public copies of verified incidents, with no personal details
      'public': db.collection('public_incidents'),
      'zones':
          db.collection('disaster_alerts').where('isActive', isEqualTo: true),
      'places': db.collection('places'),
    };

    sources.forEach((name, query) {
      _subscriptions.add(query.snapshots().listen(
        (snapshot) {
          if (!mounted) return;
          setState(() {
            _failed.remove(name);
            _data[name] = snapshot.docs
                .map((d) => Emergency(d.id, d.data()))
                .toList();
          });
        },
        onError: (_) {
          if (mounted) setState(() => _failed.add(name));
        },
      ));
    });
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _map.dispose();
    super.dispose();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return _message('Turn on GPS to see your location.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return _message('Location permission is not allowed.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(timeLimit: Duration(seconds: 15)),
      );
      if (!mounted) return;
      setState(() => _me = LatLng(position.latitude, position.longitude));
      if (_mapReady) _map.move(_me!, 14);
    } catch (_) {
      _message('Could not get your location. Try again.');
    }
  }

  LatLng? _point(Emergency e) {
    final lat = e.latitude;
    final lng = e.longitude;
    if (lat == null || lng == null || lat.abs() > 90 || lng.abs() > 180) {
      return null;
    }
    return LatLng(lat, lng);
  }

  // Own reports plus public incidents that match the filter
  List<(Emergency, bool)> get _incidents {
    if (!_showReports) return [];
    bool matches(Emergency e) =>
        _point(e) != null &&
        e.statusGroup != 'Resolved' &&
        e.statusGroup != 'Rejected' &&
        (_filter == 'All Emergencies' || e.category == _filter);

    final mine = (_data['mine'] ?? []).where(matches).toList();
    final ids = mine.map((e) => e.id).toSet();
    return [
      for (final e in mine) (e, true),
      for (final e in (_data['public'] ?? []).where(matches))
        if (!ids.contains(e.id)) (e, false),
    ];
  }

  void _search(String value) {
    _query = value.trim().toLowerCase();
    if (_query.isEmpty) return;

    final all = [for (final list in _data.values) ...list];
    for (final e in all) {
      final text = '${e.text('name', '')} ${e.address} ${e.type}';
      final point = _point(e);
      if (point != null && text.toLowerCase().contains(_query)) {
        if (_mapReady) _map.move(point, 15);
        return;
      }
    }
    _message('No loaded location matches "$value".');
  }

  void _sheet(String title, List<String> lines, {String? reportId}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(ResqnetSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: ResqnetColors.navy,
                ),
              ),
              const SizedBox(height: ResqnetSpacing.sm),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: ResqnetSpacing.xs),
                  child: Text(
                    line,
                    style: const TextStyle(
                      fontSize: 14,
                      color: ResqnetColors.textSecondary,
                    ),
                  ),
                ),
              if (reportId != null) ...[
                const SizedBox(height: ResqnetSpacing.md),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: ResqnetColors.navy,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () {
                    Navigator.pop(sheet);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ReportDetailsScreen(reportId: reportId),
                      ),
                    );
                  },
                  child: const Text('View Report Details'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _selectIncident(Emergency e, bool mine) {
    final lines = [
      'ID: ${e.id}',
      'Severity: ${e.severity}',
      'Location: ${e.address}',
      'Status: ${e.status}',
      'Reported: ${formatDate(e.createdAt)}',
      if (!mine) 'Public incident. Private details are hidden.',
    ];
    setState(() {
      _selected = _MapSelection(
        title: e.type,
        subtitle: e.address,
        statusLine: 'Status: ${e.status}',
        severity: e.severity,
        lines: lines,
        reportId: mine ? e.id : null,
      );
    });
  }

  Marker _marker(
          LatLng point, IconData icon, Color color, VoidCallback onTap) =>
      Marker(
        point: point,
        width: 48,
        height: 48,
        child: GestureDetector(
          onTap: onTap,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(icon, size: 20, color: Colors.white),
            ),
          ),
        ),
      );

  List<Marker> _markers() {
    return [
      for (final (e, mine) in _incidents)
        _marker(
          _point(e)!,
          typeIcon(e.category),
          severityColor(e.severity),
          () => _selectIncident(e, mine),
        ),
      if (_showPlaces)
        for (final place in _data['places'] ?? <Emergency>[])
          if (_point(place) != null)
            _marker(
              _point(place)!,
              switch (place.text('type', '').toLowerCase()) {
                'hospital' => Icons.local_hospital,
                'shelter' => Icons.night_shelter,
                _ => Icons.shield,
              },
              ResqnetColors.success,
              () => setState(() {
                _selected = _MapSelection(
                  title: place.text('name', 'Place'),
                  subtitle: place.address,
                  statusLine: 'Type: ${place.text('type')}',
                  lines: [
                    'Type: ${place.text('type')}',
                    'Address: ${place.address}',
                    'Phone: ${place.text('phone')}',
                  ],
                );
              }),
            ),
      if (_showZones)
        for (final zone in _data['zones'] ?? <Emergency>[])
          if (_point(zone) != null)
            _marker(
              _point(zone)!,
              Icons.campaign,
              ResqnetColors.navy,
              () => setState(() {
                _selected = _MapSelection(
                  title: zone.text('disasterType', 'Alert'),
                  subtitle: zone.address,
                  statusLine: 'Published: ${formatDate(zone.createdAt)}',
                  severity: zone.severity,
                  lines: [
                    'Severity: ${zone.severity}',
                    'Location: ${zone.address}',
                    zone.text('description', ''),
                    formatDate(zone.createdAt),
                  ],
                );
              }),
            ),
      if (_me != null)
        Marker(
          point: _me!,
          width: 34,
          height: 34,
          child: Container(
            decoration: BoxDecoration(
              color: ResqnetColors.info.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.my_location,
              color: ResqnetColors.info,
              size: 24,
            ),
          ),
        ),
    ];
  }

  // A zone circle is drawn only if the alert records a radius
  List<CircleMarker> _circles() => [
        if (_showZones)
          for (final zone in _data['zones'] ?? <Emergency>[])
            if (_point(zone) != null && zone.data['radiusKm'] is num)
              CircleMarker(
                point: _point(zone)!,
                radius: (zone.data['radiusKm'] as num) * 1000.0,
                useRadiusInMeter: true,
                color: severityColor(zone.severity).withValues(alpha: 0.18),
                borderColor: severityColor(zone.severity),
                borderStrokeWidth: 2,
              ),
      ];

  void _layers() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) {
          Widget toggle(String label, bool value, ValueChanged<bool> change) =>
              SwitchListTile(
                activeThumbColor: ResqnetColors.navy,
                title: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                value: value,
                onChanged: (v) {
                  setState(() => change(v));
                  refresh(() {});
                },
              );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: ResqnetSpacing.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: ResqnetSpacing.lg,
                      vertical: ResqnetSpacing.sm,
                    ),
                    child: Text(
                      'Map Layers',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ResqnetColors.navy,
                      ),
                    ),
                  ),
                  toggle('Emergencies', _showReports, (v) => _showReports = v),
                  toggle('Disaster zones', _showZones, (v) => _showZones = v),
                  toggle('Hospitals, shelters, safe zones', _showPlaces,
                      (v) => _showPlaces = v),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _zoom(double change) {
    if (!_mapReady) return;
    _map.move(_map.camera.center, (_map.camera.zoom + change).clamp(3, 18));
  }

  Widget _button(String tag, IconData icon, String tip, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(top: ResqnetSpacing.sm),
        child: Material(
          color: Colors.white,
          elevation: 3,
          shadowColor: Colors.black.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Tooltip(
              message: tip,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(icon, color: ResqnetColors.navy, size: 22),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: ResqnetAppBar(
          title: 'Live Disaster Map',
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              tooltip: 'Layers',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.layers),
              onPressed: _layers,
            ),
          ],
        ),
        body: Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                // Centre of India until GPS is available
                initialCenter: _me ?? const LatLng(20.5937, 78.9629),
                initialZoom: _me == null ? 4 : 14,
                onMapReady: () {
                  _mapReady = true;
                  if (_me != null) _map.move(_me!, 14);
                },
                onTap: (_, _) {
                  if (_selected != null) setState(() => _selected = null);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.resqnet_app',
                  errorTileCallback: (_, _, _) {
                    if (_tileError) return;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) setState(() => _tileError = true);
                    });
                  },
                ),
                CircleLayer(circles: _circles()),
                MarkerLayer(markers: _markers()),
                SimpleAttributionLayer.singleLink(
                  text: 'OpenStreetMap contributors',
                ),
              ],
            ),

            // Top floating search bar, filter chips & status banners
            Positioned(
              top: ResqnetSpacing.md,
              left: ResqnetSpacing.md,
              right: ResqnetSpacing.md,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: Colors.white,
                    elevation: 3,
                    shadowColor: Colors.black.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    child: TextField(
                      textInputAction: TextInputAction.search,
                      onSubmitted: _search,
                      decoration: InputDecoration(
                        hintText: 'Search places on the map',
                        prefixIcon: const Icon(Icons.search,
                            color: ResqnetColors.muted),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                              color: ResqnetColors.navy, width: 1.4),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: ResqnetSpacing.md,
                          vertical: ResqnetSpacing.md,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: ResqnetSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final name in [
                          'All Emergencies',
                          ...emergencyTypes
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _MapFilterChip(
                              label: name == 'All Emergencies' ? 'All' : name,
                              selected: _filter == name,
                              onTap: () => setState(() => _filter = name),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_failed.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: ResqnetSpacing.sm),
                      child: ResqnetCard(
                        margin: EdgeInsets.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: ResqnetSpacing.md,
                          vertical: ResqnetSpacing.xs,
                        ),
                        color: ResqnetColors.redSoft,
                        borderColor: ResqnetColors.red.withValues(alpha: 0.3),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline,
                                size: 18, color: ResqnetColors.red),
                            const SizedBox(width: ResqnetSpacing.sm),
                            Expanded(
                              child: Text(
                                'Some data could not load: ${_failed.join(', ')}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: ResqnetColors.redDark,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => setState(_listen),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_tileError)
                    Padding(
                      padding: const EdgeInsets.only(top: ResqnetSpacing.xs),
                      child: ResqnetCard(
                        margin: EdgeInsets.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: ResqnetSpacing.md,
                          vertical: ResqnetSpacing.sm,
                        ),
                        color: ResqnetColors.redSoft,
                        borderColor: ResqnetColors.red.withValues(alpha: 0.3),
                        child: const Text(
                          'Map images are not loading. Check your connection.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: ResqnetColors.redDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  if (_incidents.isEmpty && _failed.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: ResqnetSpacing.xs),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ResqnetSpacing.md,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius:
                                BorderRadius.circular(ResqnetRadius.pill),
                            border: Border.all(color: ResqnetColors.border),
                          ),
                          child: const Text(
                            'No emergencies to show for this filter.',
                            style: TextStyle(
                              fontSize: 12,
                              color: ResqnetColors.muted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Right floating zoom and GPS controls
            Positioned(
              right: ResqnetSpacing.md,
              bottom: _selected != null ? 185 : 32,
              child: Column(
                children: [
                  _button('me', Icons.my_location, 'My location', _locate),
                  _button('in', Icons.add, 'Zoom in', () => _zoom(1)),
                  _button('out', Icons.remove, 'Zoom out', () => _zoom(-1)),
                ],
              ),
            ),

            // Bottom selected incident/place preview card
            if (_selected != null)
              Positioned(
                left: ResqnetSpacing.md,
                right: ResqnetSpacing.md,
                bottom: ResqnetSpacing.lg,
                child: SafeArea(
                  top: false,
                  child: ResqnetCard(
                    margin: EdgeInsets.zero,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      _selected!.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: ResqnetColors.navy,
                                      ),
                                    ),
                                  ),
                                  if (_selected!.severity != null) ...[
                                    const SizedBox(width: ResqnetSpacing.sm),
                                    StatusBadge.severity(_selected!.severity!),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Close',
                              constraints: const BoxConstraints(
                                  minWidth: 40, minHeight: 40),
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.close,
                                  size: 20, color: ResqnetColors.muted),
                              onPressed: () => setState(() => _selected = null),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selected!.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: ResqnetColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selected!.statusLine,
                          style: const TextStyle(
                            fontSize: 13,
                            color: ResqnetColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: ResqnetSpacing.md),
                        OutlinedButton(
                          onPressed: () {
                            final sel = _selected!;
                            if (sel.reportId != null) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ReportDetailsScreen(
                                    reportId: sel.reportId!,
                                  ),
                                ),
                              );
                            } else {
                              _sheet(sel.title, sel.lines);
                            }
                          },
                          child: const Text('View details'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapFilterChip extends StatelessWidget {
  const _MapFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? ResqnetColors.navy : Colors.white,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(ResqnetRadius.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(ResqnetRadius.pill),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ResqnetRadius.pill),
            border: Border.all(
              color: selected ? ResqnetColors.navy : ResqnetColors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : ResqnetColors.navy,
            ),
          ),
        ),
      ),
    );
  }
}
