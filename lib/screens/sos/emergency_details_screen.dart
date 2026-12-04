import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/sos_draft.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import 'review_sos_screen.dart';

class EmergencyDetailsScreen extends StatefulWidget {
  const EmergencyDetailsScreen({super.key, required this.draft});

  final SosDraft draft;

  @override
  State<EmergencyDetailsScreen> createState() =>
      _EmergencyDetailsScreenState();
}

class _EmergencyDetailsScreenState extends State<EmergencyDetailsScreen> {
  static const _help = [
    'Ambulance',
    'Rescue Team',
    'Fire Service',
    'Police',
    'Food and Water',
    'Shelter',
  ];

  SosDraft get d => widget.draft;
  late final _description = TextEditingController(text: d.description);

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Widget _counter(
          String label, int value, int min, ValueChanged<int> change) =>
      ResqnetCard(
        margin: const EdgeInsets.only(bottom: ResqnetSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: ResqnetSpacing.lg,
          vertical: ResqnetSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: ResqnetColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: ResqnetSpacing.sm),
            IconButton(
              tooltip: 'Decrease $label',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.remove_circle_outline),
              color: value > min ? ResqnetColors.navy : ResqnetColors.border,
              onPressed:
                  value > min ? () => setState(() => change(value - 1)) : null,
            ),
            SizedBox(
              width: 32,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: ResqnetColors.navy,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Increase $label',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.add_circle_outline),
              color: value < 999 ? ResqnetColors.navy : ResqnetColors.border,
              onPressed:
                  value < 999 ? () => setState(() => change(value + 1)) : null,
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'Details',
          isDanger: true,
          actions: [Call112Button()],
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            const Text(
              'Step 2 of 3',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ResqnetColors.muted,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.xs),
            const Text(
              'Describe it (optional)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.navy,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.sm),
            TextField(
              controller: _description,
              onChanged: (value) => d.description = value,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'Short description',
              ),
            ),
            const SizedBox(height: ResqnetSpacing.md),
            const Text(
              'People',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.navy,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.sm),
            _counter('People affected', d.affected, 1, (v) => d.affected = v),
            _counter('Injured', d.injured, 0, (v) => d.injured = v),
            _counter(
                'Trapped / need rescue', d.trapped, 0, (v) => d.trapped = v),
            const SizedBox(height: ResqnetSpacing.md),
            const Text(
              'Required assistance',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.navy,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.sm),
            Wrap(
              spacing: ResqnetSpacing.sm,
              runSpacing: ResqnetSpacing.sm,
              children: [
                for (final item in _help) _assistanceChip(item),
              ],
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ResqnetSpacing.lg),
            child: ResqnetPrimaryButton(
              label: 'Continue',
              isDanger: true,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ReviewSosScreen(draft: d)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _assistanceChip(String item) {
    final selected = d.assistance.contains(item);
    return Material(
      color: selected ? ResqnetColors.navy : Colors.white,
      borderRadius: BorderRadius.circular(ResqnetRadius.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(ResqnetRadius.pill),
        onTap: () => setState(
          () => selected ? d.assistance.remove(item) : d.assistance.add(item),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(
            horizontal: ResqnetSpacing.lg,
            vertical: ResqnetSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ResqnetRadius.pill),
            border: Border.all(
              color: selected ? ResqnetColors.navy : ResqnetColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check, size: 16, color: Colors.white),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  item,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : ResqnetColors.navy,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
