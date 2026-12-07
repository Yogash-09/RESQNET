import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/sos_draft.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_asset_icon.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/tracking_widgets.dart';
import 'hospitals_screen.dart';
import 'shelters_screen.dart';

// Helplines, first aid and safety tips are built in, so they work offline
class EmergencyHelpScreen extends StatefulWidget {
  const EmergencyHelpScreen({super.key});

  @override
  State<EmergencyHelpScreen> createState() => _EmergencyHelpScreenState();
}

class _EmergencyHelpScreenState extends State<EmergencyHelpScreen> {
  String _query = '';

  static const _helplines = <(String, String, IconData, Color, String?)>[
    ('Emergency (All)', '112', Icons.sos, ResqnetColors.red, 'assets/images/SOS.png'),
    ('Police', '100', Icons.local_police_outlined, ResqnetColors.navy, null),
    ('Fire', '101', Icons.local_fire_department_outlined, ResqnetColors.warning, 'assets/images/Fire.png'),
    ('Ambulance', '108', Icons.medical_services_outlined, ResqnetColors.success, 'assets/images/Ambulance.png'),
    ('Women Helpline', '1091', Icons.support_agent, ResqnetColors.purple, 'assets/images/women_helpline.png'),
    ('Childline', '1098', Icons.child_care_outlined, ResqnetColors.info, 'assets/images/child_helpline.png'),
  ];

  static const _firstAid = <(String, List<String>)>[
    ('Severe bleeding', [
      'Call 112 or 108.',
      'Press firmly on the wound with a clean cloth.',
      'Do not remove a soaked cloth. Add more on top and keep pressing.',
      'Keep the person lying down and warm.',
    ]),
    ('Not breathing or unresponsive', [
      'Call 112 now.',
      'Push hard and fast in the centre of the chest, about 100 to 120 '
          'times a minute.',
      'Continue until help arrives or the person recovers.',
      'Use an AED if one is available and follow its voice prompts.',
    ]),
    ('Burns', [
      'Cool the burn with cool running water for 20 minutes.',
      'Remove rings or tight items near the burn unless stuck to the skin.',
      'Cover loosely with a clean, non-fluffy cloth.',
      'Do not use ice, butter or toothpaste. Do not burst blisters.',
    ]),
    ('Choking (adult or child over 1 year)', [
      'If the person cannot cough, speak or breathe, call 112.',
      'Give up to 5 firm back blows between the shoulder blades.',
      'Then give up to 5 abdominal thrusts. Repeat until the object comes '
          'out or the person becomes unresponsive.',
    ]),
    ('Broken bone or spine injury', [
      'Do not move the person unless there is immediate danger.',
      'Keep the injured area still. Do not try to straighten it.',
      'Call 108 or 112.',
    ]),
  ];

  static const _safety = <(String, List<String>)>[
    ('Flood', [
      'Move to higher ground early. Follow evacuation orders.',
      'Do not walk or drive through floodwater.',
      'Stay away from electric poles and fallen wires.',
      'Switch off electricity only if it is safe to reach the switch.',
    ]),
    ('Fire', [
      'Leave at once. Do not collect belongings.',
      'Stay low under smoke. Do not use lifts.',
      'Feel a door before opening it. If it is hot, do not open it.',
      'Call 101 or 112 from a safe place. Never go back inside.',
    ]),
    ('Earthquake or building collapse', [
      'Drop, cover your head and hold on. Stay away from windows.',
      'After shaking stops, leave carefully. Expect aftershocks.',
      'If trapped, cover your mouth, and tap on a pipe or use a whistle '
          'instead of shouting.',
    ]),
    ('Landslide', [
      'Move away from the slope, not down its path.',
      'Rumbling sounds or sudden muddy water are warnings. Leave quickly.',
      'Do not cross debris. Stay away from the area until authorities say '
          'it is safe.',
    ]),
  ];

  Widget _guide(String title, List<(String, List<String>)> items) {
    final filtered = items.where((item) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return item.$1.toLowerCase().contains(q) ||
          item.$2.any((s) => s.toLowerCase().contains(q));
    }).toList();

    if (filtered.isEmpty) return const SizedBox.shrink();

    return InfoCard(title, [
      for (final (name, steps) in filtered)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            name,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
              color: ResqnetColors.navy,
            ),
          ),
          childrenPadding: const EdgeInsets.only(bottom: ResqnetSpacing.sm),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${i + 1}. ${steps[i]}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: ResqnetColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final filteredHelplines = _helplines.where((h) {
      if (q.isEmpty) return true;
      return h.$1.toLowerCase().contains(q) || h.$2.contains(q);
    }).toList();

    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'Emergency Help',
          actions: [Call112Button()],
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: const InputDecoration(
                hintText: 'Search helplines, first aid or safety tips',
                prefixIcon: Icon(Icons.search, color: ResqnetColors.muted),
              ),
            ),
            const ResqnetSectionTitle('Emergency Helplines'),
            if (filteredHelplines.isNotEmpty)
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: ResqnetSpacing.md,
                  runSpacing: ResqnetSpacing.md,
                  children: [
                    for (final (name, number, icon, color, asset)
                        in filteredHelplines)
                      _helplineCard(
                        context,
                        width: (box.maxWidth - ResqnetSpacing.md) / 2,
                        name: name,
                        number: number,
                        icon: icon,
                        color: color,
                        assetPath: asset,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: ResqnetSpacing.sm),
            const Text(
              'Numbers can vary by state. Check them against official sources before release.',
              style: TextStyle(fontSize: 12, color: ResqnetColors.muted),
            ),
            const ResqnetSectionTitle('Nearby Help'),
            ResqnetCard(
              padding: const EdgeInsets.symmetric(
                horizontal: ResqnetSpacing.lg,
                vertical: ResqnetSpacing.xs,
              ),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    minVerticalPadding: 12,
                    leading: Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: ResqnetColors.navyTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const ResqnetAssetIcon(
                        assetPath: 'assets/images/Hospital.png',
                        fallbackIcon: Icons.local_hospital_outlined,
                        fallbackColor: ResqnetColors.navy,
                        size: 28,
                      ),
                    ),
                    title: const Text(
                      'Nearby Hospitals',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ResqnetColors.navy,
                      ),
                    ),
                    subtitle: const Text(
                      'Distances, verified services, and directions',
                      style: TextStyle(fontSize: 12.5, color: ResqnetColors.muted),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const HospitalsScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: ResqnetColors.divider),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    minVerticalPadding: 12,
                    leading: Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: ResqnetColors.navyTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const ResqnetAssetIcon(
                        assetPath: 'assets/images/Shelters.png',
                        fallbackIcon: Icons.night_shelter_outlined,
                        fallbackColor: ResqnetColors.navy,
                        size: 28,
                      ),
                    ),
                    title: const Text(
                      'Nearby Shelters',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ResqnetColors.navy,
                      ),
                    ),
                    subtitle: const Text(
                      'Capacity, availability, facilities, and directions',
                      style: TextStyle(fontSize: 12.5, color: ResqnetColors.muted),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SheltersScreen()),
                    ),
                  ),
                ],
              ),
            ),
            _guide('First Aid Guidance', _firstAid),
            const Padding(
              padding: EdgeInsets.only(bottom: ResqnetSpacing.md),
              child: Text(
                'Basic guidance only. It does not replace first-aid training or medical advice. In a real emergency, call 112.',
                style: TextStyle(fontSize: 12, color: ResqnetColors.muted),
              ),
            ),
            _guide('Disaster Safety Guidelines', _safety),
          ],
        ),
      ),
    );
  }

  Widget _helplineCard(
    BuildContext context, {
    required double width,
    required String name,
    required String number,
    required IconData icon,
    required Color color,
    String? assetPath,
  }) {
    return SizedBox(
      width: width,
      child: ResqnetCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(ResqnetSpacing.md),
        onTap: () => callNumber(context, number),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: assetPath != null
                      ? ResqnetAssetIcon(
                          assetPath: assetPath,
                          fallbackIcon: icon,
                          fallbackColor: color,
                          size: 28,
                        )
                      : Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: ResqnetColors.successSoft,
                          borderRadius:
                              BorderRadius.circular(ResqnetRadius.pill),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.call,
                                size: 12, color: ResqnetColors.success),
                            SizedBox(width: 4),
                            Text(
                              'Call',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: ResqnetColors.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: ResqnetSpacing.sm),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.navy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              number,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
