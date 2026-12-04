import 'package:flutter/material.dart';

import '../core/theme/resqnet_theme.dart';
import '../models/emergency_model.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
    this.icon,
    this.compact = false,
  });

  factory StatusBadge.status(String rawStatus, String statusGroup,
      {bool compact = false}) {
    final (fg, bg, icon) = switch (statusGroup) {
      'Resolved' => (
          ResqnetColors.success,
          ResqnetColors.successSoft,
          Icons.check_circle_outline,
        ),
      'Rejected' => (
          ResqnetColors.red,
          ResqnetColors.redSoft,
          Icons.cancel_outlined,
        ),
      'In Progress' => (
          ResqnetColors.warning,
          ResqnetColors.warningSoft,
          Icons.autorenew,
        ),
      'Assigned' => (
          ResqnetColors.purple,
          ResqnetColors.purpleSoft,
          Icons.groups_outlined,
        ),
      'Verified' => (
          ResqnetColors.info,
          ResqnetColors.infoSoft,
          Icons.verified_outlined,
        ),
      _ => (
          ResqnetColors.warning,
          ResqnetColors.warningSoft,
          Icons.schedule,
        ),
    };
    return StatusBadge(
      label: rawStatus,
      foreground: fg,
      background: bg,
      icon: icon,
      compact: compact,
    );
  }

  factory StatusBadge.severity(String severity, {bool compact = true}) {
    final lower = severity.toLowerCase();
    final (fg, bg, icon) = switch (lower) {
      'critical' => (
          ResqnetColors.redDark,
          ResqnetColors.redSoft,
          Icons.priority_high,
        ),
      'high' => (
          ResqnetColors.red,
          ResqnetColors.redSoft,
          Icons.warning_amber_rounded,
        ),
      'medium' => (
          ResqnetColors.warning,
          ResqnetColors.warningSoft,
          Icons.report_problem_outlined,
        ),
      'low' => (
          ResqnetColors.info,
          ResqnetColors.infoSoft,
          Icons.info_outline,
        ),
      _ => (
          muted,
          const Color(0xFFE2E8F0),
          Icons.help_outline,
        ),
    };
    return StatusBadge(
      label: severity,
      foreground: fg,
      background: bg,
      icon: icon,
      compact: compact,
    );
  }

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(ResqnetRadius.pill),
        border: Border.all(color: foreground.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
