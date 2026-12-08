import 'package:flutter/material.dart';

// Label and icon for each notification type stored in Firestore
const notificationTypes = <String, (String, IconData)>{
  'emergency': ('Emergency', Icons.emergency),
  'disaster': ('Disaster', Icons.warning_amber_rounded),
  'rescue': ('Rescue', Icons.fire_truck),
  'report': ('Report', Icons.assignment_outlined),
  'evacuation': ('Evacuation', Icons.directions_run),
};

(String, IconData) typeInfo(String? type) =>
    notificationTypes[type?.toLowerCase()] ??
    ('Notice', Icons.notifications_outlined);
