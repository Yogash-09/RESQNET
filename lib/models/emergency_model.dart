import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

const navy = Color(0xFF0B1F3A);
const emergencyRed = Color(0xFFD31F26);
const pageBg = Color(0xFFF3F5F8);
const muted = Color(0xFF64748B);

const emergencyTypes = [
  'Flood', 'Fire', 'Medical', 'Accident', 'Building Collapse',
  'Landslide', 'Other',
];

class Emergency {
  Emergency(this.id, this.data);

  final String id;
  final Map<String, dynamic> data;

  String text(String key, [String fallback = 'Not available']) {
    final value = data[key]?.toString().trim() ?? '';
    return value.isEmpty ? fallback : value;
  }

  String get type => text('emergencyType', 'Other');
  String get severity => text('severity', 'Unknown');
  String get status => text('status', 'Pending');
  String get address => text('address', text('location'));
  DateTime? get createdAt => toDate(data['createdAt']);
  double? get latitude => (data['latitude'] as Object?).asDouble;
  double? get longitude => (data['longitude'] as Object?).asDouble;

  // Maps stored values such as "Medical Emergency" to a filter name
  String get category {
    final value = type.toLowerCase();
    for (final name in emergencyTypes) {
      if (value.contains(name.toLowerCase())) return name;
    }
    return 'Other';
  }

  // "in_progress", "In Progress" and "InProgress" are treated alike
  String get statusKey =>
      status.toLowerCase().replaceAll(RegExp('[^a-z]'), '');

  String get statusGroup {
    if (statusKey.contains('resolved')) return 'Resolved';
    if (statusKey.contains('reject')) return 'Rejected';
    if (statusKey.contains('progress')) return 'In Progress';
    if (statusKey.contains('assigned')) return 'Assigned';
    if (statusKey == 'verified') return 'Verified';
    return 'Pending';
  }
}

extension on Object? {
  double? get asDouble {
    final value = this;
    return value is num ? value.toDouble() : null;
  }
}

DateTime? toDate(dynamic value) => value is Timestamp ? value.toDate() : null;

String formatDate(DateTime? date) {
  if (date == null) return 'Time not available';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year} '
      '${two(date.hour)}:${two(date.minute)}';
}

Color severityColor(String severity) => switch (severity.toLowerCase()) {
      'critical' => const Color(0xFF8E0000),
      'high' => emergencyRed,
      'medium' => const Color(0xFFC2410C),
      'low' => const Color(0xFF2563EB),
      _ => muted,
    };

Color statusColor(String group) => switch (group) {
      'Resolved' => const Color(0xFF15803D),
      'Rejected' => emergencyRed,
      'In Progress' => const Color(0xFFC2410C),
      'Assigned' => const Color(0xFF7C3AED),
      'Verified' => const Color(0xFF2563EB),
      _ => muted,
    };

IconData typeIcon(String category) => switch (category) {
      'Flood' => Icons.flood,
      'Fire' => Icons.local_fire_department,
      'Medical' => Icons.medical_services,
      'Accident' => Icons.car_crash,
      'Building Collapse' => Icons.domain_disabled,
      'Landslide' => Icons.landslide,
      _ => Icons.warning,
    };
