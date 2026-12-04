import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../models/sos_draft.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tracking_widgets.dart';

class RescueTeamScreen extends StatelessWidget {
  const RescueTeamScreen({super.key, required this.reportId});

  final String reportId;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'Rescue Team Details',
          actions: [Call112Button()],
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            LiveDocument(
              path: 'emergency_reports/$reportId/assignment/current',
              builder: (data) => data == null
                  ? const ResqnetCard(
                      child: ResqnetEmptyState(
                        icon: Icons.groups_outlined,
                        message: 'No rescue team is assigned yet.',
                        subtitle:
                            'Team details will appear here once an assignment is recorded.',
                      ),
                    )
                  : _details(context, data),
            ),
          ],
        ),
      ),
    );
  }

  Widget _details(BuildContext context, Map<String, dynamic> data) {
    final team = Emergency('current', data);
    final teamName = team.text('teamName');
    final teamId = team.text('teamId');
    final availability = team.text('availability');
    final assignmentStatus = team.text('assignmentStatus');
    final leaderName = team.text('leaderName');
    final phone = team.text('contactPhone', '');

    List<Widget> chips(String key, IconData icon) {
      final value = data[key];
      if (value is! List || value.isEmpty) {
        return const [
          Text(
            'Not available',
            style: TextStyle(color: ResqnetColors.muted, fontSize: 13.5),
          ),
        ];
      }
      return [
        Wrap(
          spacing: ResqnetSpacing.sm,
          runSpacing: ResqnetSpacing.sm,
          children: [
            for (final item in value)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: ResqnetSpacing.md,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: ResqnetColors.navyTint,
                  borderRadius: BorderRadius.circular(ResqnetRadius.pill),
                  border: Border.all(
                    color: ResqnetColors.navy.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 15, color: ResqnetColors.navy),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '$item',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ResqnetColors.navy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoCard(
          'Rescue Team',
          [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: ResqnetColors.navyTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.groups,
                    color: ResqnetColors.navy,
                    size: 26,
                  ),
                ),
                const SizedBox(width: ResqnetSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        teamName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: ResqnetColors.navy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: ResqnetSpacing.xs,
                        runSpacing: ResqnetSpacing.xs,
                        children: [
                          StatusBadge(
                            label: assignmentStatus,
                            foreground: ResqnetColors.navy,
                            background: ResqnetColors.navyTint,
                            icon: Icons.assignment_turned_in_outlined,
                          ),
                          _availabilityBadge(availability),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24, color: ResqnetColors.divider),
            InfoRow(
              'Team ID',
              teamId,
              trailing: teamId == 'Not available'
                  ? null
                  : IconButton(
                      tooltip: 'Copy Team ID',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 40,
                      ),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.copy_outlined,
                        size: 18,
                        color: ResqnetColors.navy,
                      ),
                      onPressed: () => copyText(
                        context,
                        teamId,
                        label: 'Team ID copied',
                      ),
                    ),
            ),
            InfoRow('Availability', availability),
            InfoRow('Assignment status', assignmentStatus),
            InfoRow('Last updated', formatDate(toDate(data['updatedAt']))),
          ],
        ),
        InfoCard(
          'Team Leader',
          [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: ResqnetColors.bg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_outline,
                    color: ResqnetColors.navy,
                  ),
                ),
                const SizedBox(width: ResqnetSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        leaderName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: ResqnetColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        phone.isEmpty ? 'Phone not available' : phone,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: ResqnetColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (phone.isNotEmpty)
                  IconButton(
                    tooltip: 'Copy Phone Number',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: const Icon(
                      Icons.copy_outlined,
                      size: 18,
                      color: ResqnetColors.navy,
                    ),
                    onPressed: () => copyText(
                      context,
                      phone,
                      label: 'Phone copied',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: ResqnetSpacing.md),
            if (phone.isNotEmpty)
              ResqnetPrimaryButton(
                label: 'Call Team',
                icon: Icons.call,
                height: 48,
                onPressed: () => callNumber(context, phone),
              )
            else
              const Text(
                'No team phone number recorded. Call 112 in an emergency.',
                style: TextStyle(fontSize: 13, color: ResqnetColors.muted),
              ),
          ],
        ),
        InfoCard(
          'Capabilities',
          chips('capabilities', Icons.verified_outlined),
        ),
        InfoCard(
          'Assigned Equipment',
          chips('equipment', Icons.build_outlined),
        ),
      ],
    );
  }

  StatusBadge _availabilityBadge(String availability) {
    final lower = availability.toLowerCase();
    if (lower.contains('available') || lower.contains('ready')) {
      return StatusBadge(
        label: availability,
        foreground: ResqnetColors.success,
        background: ResqnetColors.successSoft,
        icon: Icons.check_circle_outline,
      );
    }
    if (lower.contains('busy') ||
        lower.contains('deployed') ||
        lower.contains('unavailable')) {
      return StatusBadge(
        label: availability,
        foreground: ResqnetColors.warning,
        background: ResqnetColors.warningSoft,
        icon: Icons.schedule,
      );
    }
    return StatusBadge(
      label: availability,
      foreground: ResqnetColors.muted,
      background: ResqnetColors.bg,
      icon: Icons.info_outline,
    );
  }
}
