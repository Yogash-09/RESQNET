import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/sos_draft.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/tracking_widgets.dart';

class AboutResqnetScreen extends StatelessWidget {
  const AboutResqnetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'About RESQNET',
          actions: [Call112Button()],
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            ResqnetCard(
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: const BoxDecoration(
                      color: ResqnetColors.navy,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.sos,
                      size: 36,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: ResqnetSpacing.md),
                  const Text(
                    'RESQNET',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: ResqnetColors.navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Emergency Response Network • v1.0.0+1',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: ResqnetColors.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const InfoCard('Emergency Disclaimer', [
              Text(
                'RESQNET helps citizens record emergency reports, view published disaster alerts, and locate nearby hospitals and shelters. Submitting a report does not guarantee immediate response. In life-threatening emergencies, always call 112.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ResqnetColors.textSecondary,
                ),
              ),
            ]),
            const InfoCard('Map Data', [
              Text(
                'Map tiles and geographic attribution are provided by OpenStreetMap contributors.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ResqnetColors.textSecondary,
                ),
              ),
            ]),
            const InfoCard('Upcoming Modules', [
              Text(
                'Role-based modules (Rescue Team Dashboard, Volunteer, Hospital, and Coordinator Web Dashboard) are separate modules and are not part of the citizen app yet.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ResqnetColors.textSecondary,
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
