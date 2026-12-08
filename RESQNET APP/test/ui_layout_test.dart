import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:resqnet_app/core/theme/resqnet_theme.dart';
import 'package:resqnet_app/models/sos_draft.dart';
import 'package:resqnet_app/screens/emergency_help/emergency_help_screen.dart';
import 'package:resqnet_app/screens/profile/about_resqnet_screen.dart';
import 'package:resqnet_app/screens/sos/emergency_details_screen.dart';
import 'package:resqnet_app/screens/sos/emergency_type_screen.dart';
import 'package:resqnet_app/screens/splash_screen.dart';
import 'package:resqnet_app/widgets/resqnet_app_bar.dart';
import 'package:resqnet_app/widgets/resqnet_card.dart';
import 'package:resqnet_app/widgets/resqnet_states.dart';
import 'package:resqnet_app/widgets/status_badge.dart';
import 'package:resqnet_app/widgets/tracking_widgets.dart';

Widget _wrap(Widget child, Size size, double textScale) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      theme: ResqnetTheme.light,
      home: child,
    ),
  );
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    for (final scale in const [1.0, 1.8]) {
      testWidgets(
        'EmergencyTypeScreen & EmergencyDetailsScreen fit at ${size.width}x${size.height} scale $scale',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrap(const EmergencyTypeScreen(), size, scale),
          );
          await tester.pumpAndSettle();

          expect(find.text('Step 1 of 3'), findsOneWidget);
          expect(find.text('What is happening?'), findsOneWidget);
          expect(find.text('Medical'), findsOneWidget);

          await tester.tap(find.text('Medical'));
          await tester.pump();
          await tester.scrollUntilVisible(
            find.text('High'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(find.text('High'));
          await tester.tap(find.text('High'));
          await tester.pump();

          final draft = SosDraft()
            ..type = 'Medical'
            ..severity = 'High';
          await tester.pumpWidget(
            _wrap(EmergencyDetailsScreen(draft: draft), size, scale),
          );
          await tester.pumpAndSettle();

          expect(find.text('Step 2 of 3'), findsOneWidget);
          expect(find.text('People affected'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Ambulance'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(find.text('Ambulance'));
          await tester.tap(find.text('Ambulance'));
          await tester.pump();
          expect(draft.assistance.contains('Ambulance'), isTrue);
        },
      );

      testWidgets(
        'Shared RESQNET cards and tracking widgets fit at ${size.width}x${size.height} scale $scale',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrap(
              Scaffold(
                appBar: const ResqnetAppBar(title: 'Rescue Team Details'),
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const ResqnetCacheBanner(),
                    InfoCard(
                      'Submitted Report',
                      [
                        Wrap(
                          spacing: 8,
                          children: [
                            StatusBadge.status('In Progress', 'In Progress'),
                            StatusBadge.severity('Critical'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const InfoRow(
                          'Report ID',
                          'SAMPLE-LONG-ID-1234567890',
                        ),
                        const InfoRow(
                          'Location',
                          'Main Road, Near Central Station, District Center',
                        ),
                      ],
                    ),
                    const ResqnetCard(
                      child: ResqnetEmptyState(
                        icon: Icons.groups_outlined,
                        message: 'No rescue team is assigned yet.',
                        actionLabel: 'Track Emergency',
                        onAction: null,
                      ),
                    ),
                    ResqnetPrimaryButton(
                      label: 'Track Emergency',
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
              size,
              scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Rescue Team Details'), findsOneWidget);
          expect(find.text('In Progress'), findsOneWidget);
        },
      );
    }
  }

  testWidgets('SplashScreen renders at 360x640 scale 1.8 and navigates',
      (tester) async {
    const size = Size(360, 640);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(1.8),
        ),
        child: MaterialApp(
          theme: ResqnetTheme.light,
          initialRoute: '/splash',
          routes: {
            '/splash': (_) => const SplashScreen(
                  duration: Duration(milliseconds: 200),
                  nextRoute: '/next',
                ),
            '/next': (_) => const Scaffold(body: Text('NextScreen')),
          },
        ),
      ),
    );

    expect(find.text('RESQNET'), findsOneWidget);
    expect(find.text('Emergency Response Network'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    expect(find.text('NextScreen'), findsOneWidget);
  });

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    testWidgets(
      'EmergencyHelpScreen & AboutResqnetScreen fit at ${size.width}x${size.height} scale 1.8',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrap(const EmergencyHelpScreen(), size, 1.8),
        );
        await tester.pumpAndSettle();
        expect(find.text('Emergency Help'), findsOneWidget);
        expect(find.text('Emergency Helplines'), findsOneWidget);

        await tester.pumpWidget(
          _wrap(const AboutResqnetScreen(), size, 1.8),
        );
        await tester.pumpAndSettle();
        expect(find.text('About RESQNET'), findsOneWidget);
      },
    );
  }
}
