import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tracking_widgets.dart';
import 'add_edit_contact_screen.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;

  Future<void> _deleteContact(
    DocumentReference<Map<String, dynamic>> ref,
    String name,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove contact?'),
        content: Text('Remove $name from your emergency contacts?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: ResqnetColors.red),
            child: const Text('Remove'),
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
        const SnackBar(content: Text('Could not remove contact.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(title: 'Emergency Contacts'),
        body: _uid == null
            ? const ResqnetEmptyState(
                icon: Icons.lock_outline,
                message: 'Please log in again.',
              )
            : ListView(
                padding: const EdgeInsets.all(ResqnetSpacing.lg),
                children: [
                  LiveDocument(
                    path: 'users/$_uid',
                    builder: (data) {
                      final map = data ?? <String, dynamic>{};
                      final name =
                          (map['emergencyContactName'] ?? '').toString().trim();
                      final phone =
                          (map['emergencyContactPhone'] ?? '').toString().trim();

                      return InfoCard(
                        'Primary Contact',
                        [
                          if (name.isEmpty && phone.isEmpty)
                            const Text(
                              'No primary contact set yet.',
                              style: TextStyle(color: ResqnetColors.muted),
                            )
                          else ...[
                            InfoRow('Name', name.isEmpty ? 'Not set' : name),
                            InfoRow('Phone', phone.isEmpty ? 'Not set' : phone),
                            if (phone.isNotEmpty) ...[
                              const SizedBox(height: ResqnetSpacing.xs),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 18),
                                      label: const Text('Edit'),
                                      onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AddEditContactScreen(
                                            initialName: name,
                                            initialPhone: phone,
                                            initialRelation: 'Primary',
                                            isPrimaryOnly: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: ResqnetSpacing.sm),
                                  Expanded(
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: ResqnetColors.success,
                                      ),
                                      icon: const Icon(Icons.call, size: 18),
                                      label: const Text('Call'),
                                      onPressed: () =>
                                          callNumber(context, phone),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ],
                        trailing: StatusBadge(
                          label: 'Primary',
                          foreground: ResqnetColors.navy,
                          background: ResqnetColors.navyTint,
                          icon: Icons.star_outline,
                        ),
                      );
                    },
                  ),
                  const ResqnetSectionTitle('Additional Trusted Contacts'),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(_uid)
                        .collection('emergency_contacts')
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const ResqnetMessageCard(
                          icon: Icons.error_outline,
                          iconColor: ResqnetColors.red,
                          message: 'Could not load contacts.',
                        );
                      }
                      if (!snapshot.hasData) {
                        return const ResqnetLoadingCard(
                          message: 'Loading contacts...',
                        );
                      }
                      final docs = snapshot.data!.docs;
                      if (docs.isEmpty) {
                        return const ResqnetMessageCard(
                          icon: Icons.person_add_alt_1_outlined,
                          message:
                              'No additional trusted contacts added yet.',
                        );
                      }
                      return Column(
                        children: [
                          for (final doc in docs) _contactCard(doc),
                        ],
                      );
                    },
                  ),
                ],
              ),
        bottomNavigationBar: _uid == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(ResqnetSpacing.lg),
                  child: ResqnetPrimaryButton(
                    label: 'Add Trusted Contact',
                    icon: Icons.person_add_outlined,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddEditContactScreen(),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _contactCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final name = (data['name'] ?? 'Contact').toString();
    final phone = (data['phone'] ?? '').toString();
    final relation = (data['relationship'] ?? '').toString();

    return ResqnetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: ResqnetColors.navy,
                      ),
                    ),
                    if (relation.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        relation,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: ResqnetColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit contact',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.edit_outlined, color: ResqnetColors.navy),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddEditContactScreen(
                      contactId: doc.id,
                      initialName: name,
                      initialPhone: phone,
                      initialRelation: relation,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete contact',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.delete_outline, color: ResqnetColors.red),
                onPressed: () => _deleteContact(doc.reference, name),
              ),
            ],
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(height: ResqnetSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    phone,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ResqnetColors.textSecondary,
                    ),
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ResqnetColors.success,
                  ),
                  icon: const Icon(Icons.call, size: 18),
                  label: const Text('Call'),
                  onPressed: () => callNumber(context, phone),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
