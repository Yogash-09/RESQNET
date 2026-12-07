import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../models/notification_types.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import 'notification_details_screen.dart';

typedef _Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _filters = <(String, String)>[
    ('All', 'All'),
    ('Unread', 'Unread'),
    ('emergency', 'Emergency'),
    ('disaster', 'Disaster'),
    ('rescue', 'Rescue'),
    ('report', 'Report'),
    ('evacuation', 'Evacuation'),
  ];

  final _uid = FirebaseAuth.instance.currentUser?.uid;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _stream;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (_uid == null) return;
    _stream = FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('notifications')
        .snapshots();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _markRead(_Doc doc) async {
    try {
      await doc.reference
          .update({'read': true}).timeout(const Duration(seconds: 10));
    } catch (_) {
      _snack('Could not update. Check your connection.');
    }
  }

  Future<void> _markAllRead(List<_Doc> unread) async {
    try {
      // A batch holds at most 500 writes
      for (var i = 0; i < unread.length; i += 400) {
        final batch = FirebaseFirestore.instance.batch();
        for (final doc in unread.skip(i).take(400)) {
          batch.update(doc.reference, {'read': true});
        }
        await batch.commit().timeout(const Duration(seconds: 15));
      }
      _snack('All notifications marked as read.');
    } catch (_) {
      _snack('Could not update. Check your connection.');
    }
  }

  Future<void> _delete(_Doc doc) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete notification?'),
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
    if (sure != true) return;
    try {
      await doc.reference.delete().timeout(const Duration(seconds: 10));
    } catch (_) {
      _snack('Could not delete. Check your connection.');
    }
  }

  void _open(_Doc doc) {
    if (doc.data()['read'] != true) _markRead(doc);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationDetailsScreen(notificationId: doc.id),
      ),
    );
  }

  String _dayHeading(DateTime? date) {
    if (date == null) return 'Earlier';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(title: 'Notifications'),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (_stream == null) {
              return const ResqnetEmptyState(
                icon: Icons.lock_outline,
                message: 'Please log in again.',
              );
            }
            if (snapshot.hasError) {
              return ResqnetEmptyState(
                icon: Icons.error_outline,
                message: 'Could not load notifications.',
                actionLabel: 'Retry',
                onAction: () => setState(_load),
              );
            }
            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: ResqnetColors.navy),
              );
            }

            final docs = [...snapshot.data!.docs]..sort((a, b) =>
                (toDate(b.data()['createdAt']) ?? DateTime(0))
                    .compareTo(toDate(a.data()['createdAt']) ?? DateTime(0)));
            final unread =
                docs.where((d) => d.data()['read'] != true).toList();
            final shown = docs.where((d) {
              if (_filter == 'All') return true;
              if (_filter == 'Unread') return d.data()['read'] != true;
              return d.data()['type']?.toString().toLowerCase() == _filter;
            }).toList();

            // Group notifications by day heading
            final grouped = <String, List<_Doc>>{};
            for (final doc in shown) {
              final heading = _dayHeading(toDate(doc.data()['createdAt']));
              grouped.putIfAbsent(heading, () => []).add(doc);
            }

            return ListView(
              padding: const EdgeInsets.all(ResqnetSpacing.lg),
              children: [
                if (snapshot.data!.metadata.isFromCache)
                  const ResqnetCacheBanner(),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (key, label) in _filters)
                        Padding(
                          padding:
                              const EdgeInsets.only(right: ResqnetSpacing.sm),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: _filter == key,
                            showCheckmark: false,
                            selectedColor: ResqnetColors.navy,
                            backgroundColor: Colors.white,
                            side: BorderSide(
                              color: _filter == key
                                  ? ResqnetColors.navy
                                  : ResqnetColors.border,
                            ),
                            labelStyle: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _filter == key
                                  ? Colors.white
                                  : ResqnetColors.navy,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(ResqnetRadius.pill),
                            ),
                            onSelected: (_) => setState(() => _filter = key),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: ResqnetSpacing.xs),
                Row(
                  children: [
                    Text(
                      '${unread.length} unread',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ResqnetColors.muted,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed:
                          unread.isEmpty ? null : () => _markAllRead(unread),
                      icon: const Icon(Icons.done_all, size: 18),
                      label: Text('Mark all as read (${unread.length})'),
                    ),
                  ],
                ),
                if (docs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: ResqnetSpacing.xl),
                    child: ResqnetEmptyState(
                      icon: Icons.notifications_none,
                      message: 'No notifications yet.',
                      subtitle:
                          'Disaster alerts and emergency report updates will appear here.',
                    ),
                  )
                else if (shown.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: ResqnetSpacing.md),
                    child: ResqnetMessageCard(
                      icon: Icons.filter_list_off,
                      message: 'No notifications match this filter.',
                    ),
                  )
                else
                  for (final entry in grouped.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(
                        top: ResqnetSpacing.sm,
                        bottom: ResqnetSpacing.sm,
                      ),
                      child: Text(
                        entry.key,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: ResqnetColors.muted,
                        ),
                      ),
                    ),
                    for (final doc in entry.value) _tile(doc),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tile(_Doc doc) {
    final data = doc.data();
    final n = Emergency(doc.id, data);
    final isRead = data['read'] == true;
    final rawType = data['type']?.toString();
    final (label, icon) = typeInfo(rawType);
    final isDanger = rawType?.toLowerCase() == 'emergency' ||
        rawType?.toLowerCase() == 'evacuation';
    final accent = isDanger ? ResqnetColors.red : ResqnetColors.navy;
    final area = n.text('area', '');

    return ResqnetCard(
      color: isRead ? Colors.white : const Color(0xFFF0F5FC),
      borderColor: isRead
          ? ResqnetColors.border
          : ResqnetColors.navy.withValues(alpha: 0.25),
      onTap: () => _open(doc),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 58,
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: (isRead ? ResqnetColors.muted : accent)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    color: isRead ? ResqnetColors.muted : accent,
                    size: 20,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isRead ? ResqnetColors.muted : accent,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: ResqnetSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (!isRead)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: const BoxDecoration(
                          color: ResqnetColors.navy,
                          shape: BoxShape.circle,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        n.text('title', 'Notification'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight:
                              isRead ? FontWeight.w600 : FontWeight.w800,
                          color: ResqnetColors.navy,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  n.text('message', ''),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: ResqnetColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: ResqnetSpacing.sm,
                  runSpacing: 2,
                  children: [
                    if (area.isNotEmpty)
                      Text(
                        area,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ResqnetColors.muted,
                        ),
                      ),
                    Text(
                      formatDate(toDate(data['createdAt'])),
                      style: const TextStyle(
                        fontSize: 12,
                        color: ResqnetColors.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (action) =>
                action == 'read' ? _markRead(doc) : _delete(doc),
            itemBuilder: (context) => [
              if (!isRead)
                const PopupMenuItem(value: 'read', child: Text('Mark as read')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}
