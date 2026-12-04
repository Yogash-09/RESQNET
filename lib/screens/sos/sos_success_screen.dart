import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../models/sos_draft.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tracking_widgets.dart';
import '../reports/rescue_tracking_screen.dart';

class SosSuccessScreen extends StatelessWidget {
  const SosSuccessScreen({super.key, required this.reportId});

  final String reportId;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'SOS Confirmation',
          actions: [Call112Button()],
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            const SizedBox(height: ResqnetSpacing.sm),
            Center(
              child: Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: ResqnetColors.successSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  size: 44,
                  color: ResqnetColors.success,
                ),
              ),
            ),
            const SizedBox(height: ResqnetSpacing.md),
            const Text(
              'Your report has been saved to RESQNET',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: ResqnetColors.navy,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.xs),
            const Text(
              'Your SOS entry is recorded in the database. Track status below.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: ResqnetColors.muted,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.lg),
            LiveDocument(
              path: 'emergency_reports/$reportId',
              builder: (data) {
                if (data == null) {
                  return _fallbackCard(context);
                }
                final report = Emergency(reportId, data);
                final lat = report.latitude;
                final lng = report.longitude;
                final hasCoords = lat != null &&
                    lng != null &&
                    lat.abs() <= 90 &&
                    lng.abs() <= 180;
                final rawAddress = report.text('address', '');
                final locationText = rawAddress.isNotEmpty
                    ? (hasCoords
                        ? '$rawAddress (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})'
                        : rawAddress)
                    : (hasCoords
                        ? '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}'
                        : 'Not available');
                final team = report.text(
                  'assignedTeamName',
                  report.text('assignedTeamId', ''),
                );

                return InfoCard(
                  'Submitted Report',
                  [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: ResqnetColors.redSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            typeIcon(report.category),
                            color: ResqnetColors.red,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: ResqnetSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                report.type,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: ResqnetColors.navy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: ResqnetSpacing.xs,
                                runSpacing: ResqnetSpacing.xs,
                                children: [
                                  StatusBadge.status(
                                    report.status,
                                    report.statusGroup,
                                  ),
                                  StatusBadge.severity(report.severity),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: ResqnetColors.divider),
                    InfoRow(
                      'Report ID',
                      reportId,
                      trailing: IconButton(
                        tooltip: 'Copy Report ID',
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
                          reportId,
                          label: 'Report ID copied',
                        ),
                      ),
                    ),
                    InfoRow('Location', locationText),
                    InfoRow('Time submitted', formatDate(report.createdAt)),
                    InfoRow('Current status', report.status),
                    if (team.isNotEmpty)
                      InfoRow('Assigned team', team)
                    else
                      const Padding(
                        padding: EdgeInsets.only(top: ResqnetSpacing.xs),
                        child: Text(
                          'No rescue team is assigned yet.',
                          style: TextStyle(
                            fontSize: 13,
                            color: ResqnetColors.muted,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            ResqnetCard(
              color: ResqnetColors.redSoft,
              borderColor: ResqnetColors.red.withValues(alpha: 0.25),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: ResqnetColors.red,
                    size: 20,
                  ),
                  SizedBox(width: ResqnetSpacing.sm),
                  Expanded(
                    child: Text(
                      'This does not confirm that anyone has seen it. If life is in danger, call 112 now.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: ResqnetColors.redDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              ResqnetSpacing.lg,
              ResqnetSpacing.sm,
              ResqnetSpacing.lg,
              ResqnetSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ResqnetPrimaryButton(
                  label: 'Track Emergency',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RescueTrackingScreen(reportId: reportId),
                    ),
                  ),
                ),
                const SizedBox(height: ResqnetSpacing.sm),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Return Home'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fallbackCard(BuildContext context) {
    return InfoCard(
      'Submitted Report',
      [
        InfoRow(
          'Report ID',
          reportId,
          trailing: IconButton(
            tooltip: 'Copy Report ID',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.copy_outlined,
              size: 18,
              color: ResqnetColors.navy,
            ),
            onPressed: () => copyText(
              context,
              reportId,
              label: 'Report ID copied',
            ),
          ),
        ),
        const InfoRow('Current status', 'Pending'),
        const Text(
          'No rescue team is assigned yet.',
          style: TextStyle(fontSize: 13, color: ResqnetColors.muted),
        ),
      ],
      trailing: StatusBadge.status('Pending', 'Pending'),
    );
  }
}
