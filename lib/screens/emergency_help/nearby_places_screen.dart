import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../widgets/place_actions.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_asset_icon.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tracking_widgets.dart';

// Shared by the hospitals and shelters screens. Shows only places saved in
// the Firestore "places" collection.
class NearbyPlacesScreen extends StatefulWidget {
  const NearbyPlacesScreen({
    super.key,
    required this.title,
    required this.kinds,
    required this.isShelter,
  });

  final String title;
  final List<String> kinds;
  final bool isShelter;

  @override
  State<NearbyPlacesScreen> createState() => _NearbyPlacesScreenState();
}

class _NearbyPlacesScreenState extends State<NearbyPlacesScreen> {
  late Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  Position? _me;
  String _locationNote = 'Getting your location...';
  bool _locating = false;
  String _query = '';
  bool _mapView = false;

  @override
  void initState() {
    super.initState();
    _load();
    _locate();
  }

  void _load() {
    _stream = FirebaseFirestore.instance
        .collection('places')
        .snapshots(includeMetadataChanges: true);
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationNote = 'Getting your location...';
    });

    Position? position;
    var note = '';
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        note = 'GPS is off. Distances are not shown.';
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          note = 'Location is not allowed. Distances are not shown.';
        } else {
          position = await Geolocator.getCurrentPosition(
            locationSettings:
                const LocationSettings(timeLimit: Duration(seconds: 15)),
          );
          note = 'Distances are straight-line from your location.';
        }
      }
    } catch (_) {
      note = 'Could not get your location. Distances are not shown.';
    }

    if (!mounted) return;
    setState(() {
      _me = position;
      _locationNote = note;
      _locating = false;
    });
  }

  String _distance(double meters) => meters < 1000
      ? '${meters.round()} m'
      : '${(meters / 1000).toStringAsFixed(1)} km';

  List<String> _list(dynamic value) => value is List
      ? value
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList()
      : <String>[];

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: ResqnetAppBar(
          title: widget.title,
          actions: [
            IconButton(
              tooltip: _mapView ? 'List view' : 'Map view',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(_mapView ? Icons.view_list_outlined : Icons.map_outlined),
              onPressed: () => setState(() => _mapView = !_mapView),
            ),
          ],
        ),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ResqnetEmptyState(
                icon: Icons.error_outline,
                message: 'Could not load places.',
                actionLabel: 'Retry',
                onAction: () => setState(_load),
              );
            }
            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: ResqnetColors.navy),
              );
            }

            final cached = snapshot.data!.metadata.isFromCache;
            final rows = <(Emergency, double?)>[];
            for (final doc in snapshot.data!.docs) {
              final place = Emergency(doc.id, doc.data());
              final type = place.text('type', '').toLowerCase();
              if (!widget.kinds.any(type.contains)) continue;

              if (_query.isNotEmpty) {
                final text =
                    '${place.text('name', '')} ${place.address}'.toLowerCase();
                if (!text.contains(_query.toLowerCase())) continue;
              }

              final lat = place.latitude;
              final lng = place.longitude;
              final meters = (_me != null && lat != null && lng != null)
                  ? Geolocator.distanceBetween(
                      _me!.latitude, _me!.longitude, lat, lng)
                  : null;
              rows.add((place, meters));
            }
            rows.sort((a, b) {
              if (a.$2 == null && b.$2 == null) {
                return a.$1.text('name').compareTo(b.$1.text('name'));
              }
              if (a.$2 == null) return 1;
              if (b.$2 == null) return -1;
              return a.$2!.compareTo(b.$2!);
            });

            if (_mapView) {
              return _buildMapView(rows, cached);
            }

            return ListView(
              padding: const EdgeInsets.all(ResqnetSpacing.lg),
              children: [
                if (cached) const ResqnetCacheBanner(),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search ${widget.title.toLowerCase()}...',
                    prefixIcon:
                        const Icon(Icons.search, color: ResqnetColors.muted),
                  ),
                ),
                const SizedBox(height: ResqnetSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _locationNote,
                        style: const TextStyle(
                          color: ResqnetColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _locating ? null : _locate,
                      icon: const Icon(Icons.my_location, size: 18),
                      label: const Text('Locate'),
                    ),
                  ],
                ),
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: ResqnetSpacing.xl),
                    child: ResqnetEmptyState(
                      icon: widget.isShelter
                          ? Icons.night_shelter_outlined
                          : Icons.local_hospital_outlined,
                      message: cached
                          ? 'No saved data. Check your internet connection.'
                          : 'No ${widget.title.toLowerCase()} are listed in RESQNET yet.',
                      subtitle: 'In an emergency, call 112.',
                    ),
                  ),
                for (final (place, meters) in rows) _card(place, meters),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMapView(List<(Emergency, double?)> rows, bool cached) {
    final mapped = rows
        .where((r) =>
            r.$1.latitude != null &&
            r.$1.longitude != null &&
            r.$1.latitude!.abs() <= 90 &&
            r.$1.longitude!.abs() <= 180)
        .toList();

    final center = _me != null
        ? LatLng(_me!.latitude, _me!.longitude)
        : (mapped.isNotEmpty
            ? LatLng(mapped.first.$1.latitude!, mapped.first.$1.longitude!)
            : const LatLng(20.5937, 78.9629));

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom: _me != null || mapped.isNotEmpty ? 13 : 4,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.resqnet_app',
            ),
            MarkerLayer(
              markers: [
                if (_me != null)
                  Marker(
                    point: LatLng(_me!.latitude, _me!.longitude),
                    width: 32,
                    height: 32,
                    child: const Icon(
                      Icons.my_location,
                      color: ResqnetColors.info,
                      size: 28,
                    ),
                  ),
                for (final (place, _) in mapped)
                  Marker(
                    point: LatLng(place.latitude!, place.longitude!),
                    width: 44,
                    height: 44,
                    child: Container(
                      decoration: BoxDecoration(
                        color: ResqnetColors.navy,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: Icon(
                        widget.isShelter
                            ? Icons.night_shelter
                            : Icons.local_hospital,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
              ],
            ),
            SimpleAttributionLayer.singleLink(
              text: 'OpenStreetMap contributors',
            ),
          ],
        ),
        Positioned(
          top: ResqnetSpacing.md,
          left: ResqnetSpacing.md,
          right: ResqnetSpacing.md,
          child: Column(
            children: [
              if (cached) const ResqnetCacheBanner(),
              Material(
                color: Colors.white,
                elevation: 3,
                borderRadius: BorderRadius.circular(14),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search ${widget.title.toLowerCase()}...',
                    prefixIcon:
                        const Icon(Icons.search, color: ResqnetColors.muted),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (rows.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: ResqnetSpacing.md,
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 175,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: ResqnetSpacing.md,
                  ),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: ResqnetSpacing.md),
                  itemBuilder: (context, index) {
                    final (place, meters) = rows[index];
                    final phone = place.text('phone', '');
                    return SizedBox(
                      width: 280,
                      child: ResqnetCard(
                        margin: EdgeInsets.zero,
                        padding: const EdgeInsets.all(ResqnetSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              place.text('name', 'Unnamed place'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: ResqnetColors.navy,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              place.address,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: ResqnetColors.muted,
                              ),
                            ),
                            if (meters != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                '${_distance(meters)} away',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: ResqnetColors.navy,
                                ),
                              ),
                            ],
                            const Spacer(),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    icon: const Icon(Icons.directions, size: 16),
                                    label: const Text('Directions'),
                                    onPressed: () => openDirections(
                                      context,
                                      lat: place.latitude,
                                      lng: place.longitude,
                                      address: place.address == 'Not available'
                                          ? ''
                                          : place.address,
                                    ),
                                  ),
                                ),
                                if (phone.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  IconButton.filled(
                                    tooltip: 'Call',
                                    style: IconButton.styleFrom(
                                      backgroundColor: ResqnetColors.success,
                                      minimumSize: const Size(48, 48),
                                    ),
                                    icon: const Icon(Icons.call),
                                    onPressed: () => callNumber(context, phone),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _card(Emergency place, double? meters) {
    final data = place.data;
    final phone = place.text('phone', '');
    final verified = data['verified'] == true;
    final updated = toDate(data['updatedAt']);
    final stale =
        updated == null || DateTime.now().difference(updated).inHours > 24;

    final chips = _list(data[widget.isShelter ? 'facilities' : 'services']);
    num? number(String key) => data[key] is num ? data[key] as num : null;
    final capacity = number('capacity');
    final available = number('available');

    return ResqnetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: ResqnetColors.navyTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ResqnetAssetIcon(
                  assetPath: widget.isShelter
                      ? 'assets/images/Shelters.png'
                      : 'assets/images/Hospital.png',
                  fallbackIcon: widget.isShelter
                      ? Icons.night_shelter_outlined
                      : Icons.local_hospital_outlined,
                  fallbackColor: ResqnetColors.navy,
                  size: 28,
                ),
              ),
              const SizedBox(width: ResqnetSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.text('name', 'Unnamed place'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: ResqnetColors.navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      place.address,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: ResqnetColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (meters != null) ...[
                const SizedBox(width: ResqnetSpacing.sm),
                StatusBadge(
                  label: _distance(meters),
                  foreground: ResqnetColors.navy,
                  background: ResqnetColors.navyTint,
                  icon: Icons.near_me_outlined,
                ),
              ],
            ],
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(height: ResqnetSpacing.xs),
            Text(
              'Phone: $phone',
              style: const TextStyle(
                fontSize: 13,
                color: ResqnetColors.info,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const Divider(height: 20, color: ResqnetColors.divider),
          if (widget.isShelter) ...[
            Wrap(
              spacing: ResqnetSpacing.md,
              runSpacing: ResqnetSpacing.xs,
              children: [
                Text(
                  'Capacity: ${capacity ?? 'Not reported'}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Available: ${available ?? 'Not reported'}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: ResqnetColors.navy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              stale
                  ? 'Availability may be outdated (updated: ${formatDate(updated)}).'
                  : 'Updated: ${formatDate(updated)}',
              style: TextStyle(
                fontSize: 12,
                color: stale ? ResqnetColors.red : ResqnetColors.muted,
                fontWeight: stale ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.sm),
            if (chips.isEmpty)
              const Text(
                'Facilities not listed.',
                style: TextStyle(color: ResqnetColors.muted, fontSize: 13),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in chips)
                    StatusBadge(
                      label: c,
                      foreground: ResqnetColors.navy,
                      background: ResqnetColors.navyTint,
                    ),
                ],
              ),
          ] else ...[
            // Services are shown only when someone has verified them
            if (verified && chips.isNotEmpty) ...[
              const Text(
                'Verified services',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ResqnetColors.navy,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in chips)
                    StatusBadge(
                      label: c,
                      foreground: ResqnetColors.success,
                      background: ResqnetColors.successSoft,
                      icon: Icons.verified_outlined,
                    ),
                ],
              ),
            ] else
              const Text(
                'Services have not been verified.',
                style: TextStyle(color: ResqnetColors.muted, fontSize: 13),
              ),
          ],
          const SizedBox(height: ResqnetSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.directions, size: 18),
                  label: const Text('Directions'),
                  onPressed: () => openDirections(
                    context,
                    lat: place.latitude,
                    lng: place.longitude,
                    address:
                        place.address == 'Not available' ? '' : place.address,
                  ),
                ),
              ),
              if (phone.isNotEmpty) ...[
                const SizedBox(width: ResqnetSpacing.sm),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ResqnetColors.success,
                    ),
                    icon: const Icon(Icons.call, size: 18),
                    label: const Text('Call'),
                    onPressed: () => callNumber(context, phone),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
