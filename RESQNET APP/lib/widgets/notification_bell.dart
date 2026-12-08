import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/theme/resqnet_theme.dart';
import '../screens/notifications/notifications_screen.dart';

// App bar bell with an unread count
class NotificationBell extends StatefulWidget {
  const NotificationBell({
    super.key,
    this.iconColor = ResqnetColors.navy,
  });

  final Color iconColor;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>>? _stream = () {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('read', isEqualTo: false)
        .snapshots();
  }();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final unread = snapshot.data?.docs
                .where((d) => d.data()['read'] != true)
                .length ??
            0;
        return IconButton(
          tooltip:
              unread > 0 ? 'Notifications, $unread unread' : 'Notifications',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: ResqnetColors.red,
            textColor: Colors.white,
            label: Text(unread > 99 ? '99+' : '$unread'),
            child: Icon(
              Icons.notifications_outlined,
              color: widget.iconColor,
            ),
          ),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
        );
      },
    );
  }
}
