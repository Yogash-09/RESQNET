import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../widgets/place_actions.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';

class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({super.key});

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;

  Future<void> _openAddressForm({
    String? docId,
    String initialLabel = 'Home',
    String initialAddress = '',
    String initialLandmark = '',
    double? initialLat,
    double? initialLng,
  }) async {
    final uid = _uid;
    if (uid == null) return;

    final labelCtrl = TextEditingController(text: initialLabel);
    final addrCtrl = TextEditingController(text: initialAddress);
    final landmarkCtrl = TextEditingController(text: initialLandmark);
    double? lat = initialLat;
    double? lng = initialLng;
    var locating = false;
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (context, refresh) => Padding(
          padding: EdgeInsets.fromLTRB(
            ResqnetSpacing.lg,
            ResqnetSpacing.lg,
            ResqnetSpacing.lg,
            MediaQuery.of(context).viewInsets.bottom + ResqnetSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  docId == null ? 'Add Saved Address' : 'Edit Saved Address',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: ResqnetColors.navy,
                  ),
                ),
                const SizedBox(height: ResqnetSpacing.md),
                Wrap(
                  spacing: ResqnetSpacing.sm,
                  children: [
                    for (final preset in ['Home', 'Work', 'Other'])
                      ChoiceChip(
                        label: Text(preset),
                        selected: labelCtrl.text == preset,
                        onSelected: (_) =>
                            refresh(() => labelCtrl.text = preset),
                      ),
                  ],
                ),
                const SizedBox(height: ResqnetSpacing.md),
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(labelText: 'Label'),
                ),
                const SizedBox(height: ResqnetSpacing.md),
                TextField(
                  controller: addrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Full Address *',
                  ),
                ),
                const SizedBox(height: ResqnetSpacing.md),
                TextField(
                  controller: landmarkCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nearby Landmark (optional)',
                  ),
                ),
                const SizedBox(height: ResqnetSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (lat != null && lng != null)
                            ? 'GPS: ${lat!.toStringAsFixed(4)}, ${lng!.toStringAsFixed(4)}'
                            : 'No GPS coordinates attached',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: ResqnetColors.muted,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: locating
                          ? null
                          : () async {
                              refresh(() => locating = true);
                              try {
                                final pos = await Geolocator.getCurrentPosition(
                                  locationSettings: const LocationSettings(
                                    timeLimit: Duration(seconds: 12),
                                  ),
                                );
                                lat = pos.latitude;
                                lng = pos.longitude;
                              } catch (_) {}
                              refresh(() => locating = false);
                            },
                      icon: const Icon(Icons.my_location, size: 18),
                      label: Text(locating ? 'Locating...' : 'Use GPS'),
                    ),
                  ],
                ),
                const SizedBox(height: ResqnetSpacing.md),
                ResqnetPrimaryButton(
                  label: saving ? 'Saving...' : 'Save Address',
                  onPressed: saving
                      ? null
                      : () async {
                          final addr = addrCtrl.text.trim();
                          if (addr.isEmpty) return;
                          refresh(() => saving = true);
                          try {
                            final col = FirebaseFirestore.instance
                                .collection('users')
                                .doc(uid)
                                .collection('saved_addresses');
                            final data = {
                              'label': labelCtrl.text.trim().isEmpty
                                  ? 'Other'
                                  : labelCtrl.text.trim(),
                              'address': addr,
                              'landmark': landmarkCtrl.text.trim(),
                              'latitude': lat,
                              'longitude': lng,
                              'updatedAt': FieldValue.serverTimestamp(),
                            };
                            if (docId == null) {
                              await col.add({
                                ...data,
                                'createdAt': FieldValue.serverTimestamp(),
                              });
                            } else {
                              await col
                                  .doc(docId)
                                  .set(data, SetOptions(merge: true));
                            }
                            if (sheet.mounted) Navigator.pop(sheet);
                          } catch (_) {
                            if (sheet.mounted) {
                              refresh(() => saving = false);
                            }
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    labelCtrl.dispose();
    addrCtrl.dispose();
    landmarkCtrl.dispose();
  }

  Future<void> _delete(DocumentReference<Map<String, dynamic>> ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete saved address?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: ResqnetColors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref.delete().timeout(const Duration(seconds: 10));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete address.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(title: 'Saved Addresses'),
        body: _uid == null
            ? const ResqnetEmptyState(
                icon: Icons.lock_outline,
                message: 'Please log in again.',
              )
            : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(_uid)
                    .collection('saved_addresses')
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const ResqnetEmptyState(
                      icon: Icons.error_outline,
                      message: 'Could not load saved addresses.',
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(
                      child:
                          CircularProgressIndicator(color: ResqnetColors.navy),
                    );
                  }
                  final docs = snapshot.data!.docs;
                  if (docs.isEmpty) {
                    return ResqnetEmptyState(
                      icon: Icons.location_on_outlined,
                      message: 'No saved addresses yet.',
                      subtitle:
                          'Save your Home or Work address for quick reference.',
                      actionLabel: 'Add Address',
                      onAction: () => _openAddressForm(),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.all(ResqnetSpacing.lg),
                    children: [
                      for (final doc in docs) _addressCard(doc),
                    ],
                  );
                },
              ),
        bottomNavigationBar: _uid == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(ResqnetSpacing.lg),
                  child: ResqnetPrimaryButton(
                    label: 'Add Saved Address',
                    icon: Icons.add_location_alt_outlined,
                    onPressed: () => _openAddressForm(),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _addressCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final label = (d['label'] ?? 'Other').toString();
    final addr = (d['address'] ?? '').toString();
    final landmark = (d['landmark'] ?? '').toString();
    final lat = d['latitude'] is num ? (d['latitude'] as num).toDouble() : null;
    final lng =
        d['longitude'] is num ? (d['longitude'] as num).toDouble() : null;

    return ResqnetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusBadge(
                label: label,
                foreground: ResqnetColors.navy,
                background: ResqnetColors.navyTint,
                icon: label.toLowerCase() == 'home'
                    ? Icons.home_outlined
                    : (label.toLowerCase() == 'work'
                        ? Icons.work_outline
                        : Icons.place_outlined),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Edit address',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.edit_outlined, color: ResqnetColors.navy),
                onPressed: () => _openAddressForm(
                  docId: doc.id,
                  initialLabel: label,
                  initialAddress: addr,
                  initialLandmark: landmark,
                  initialLat: lat,
                  initialLng: lng,
                ),
              ),
              IconButton(
                tooltip: 'Delete address',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.delete_outline, color: ResqnetColors.red),
                onPressed: () => _delete(doc.reference),
              ),
            ],
          ),
          const SizedBox(height: ResqnetSpacing.sm),
          Text(
            addr,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: ResqnetColors.textPrimary,
            ),
          ),
          if (landmark.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Landmark: $landmark',
              style: const TextStyle(fontSize: 13, color: ResqnetColors.muted),
            ),
          ],
          if (lat != null && lng != null) ...[
            const SizedBox(height: ResqnetSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.directions, size: 18),
              label: const Text('Open in Maps'),
              onPressed: () => openDirections(
                context,
                lat: lat,
                lng: lng,
                address: addr,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
