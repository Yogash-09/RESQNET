import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../models/sos_draft.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_states.dart';
import 'emergency_details_screen.dart';

class EmergencyTypeScreen extends StatefulWidget {
  const EmergencyTypeScreen({super.key});

  @override
  State<EmergencyTypeScreen> createState() => _EmergencyTypeScreenState();
}

class _EmergencyTypeScreenState extends State<EmergencyTypeScreen> {
  final _draft = SosDraft();

  @override
  Widget build(BuildContext context) {
    final ready = _draft.type.isNotEmpty && _draft.severity.isNotEmpty;

    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'Emergency Type',
          isDanger: true,
          actions: [Call112Button()],
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            const Text(
              'Step 1 of 3',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ResqnetColors.muted,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.xs),
            const Text(
              'What is happening?',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.navy,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.md),
            LayoutBuilder(
              builder: (context, box) => Wrap(
                spacing: ResqnetSpacing.md,
                runSpacing: ResqnetSpacing.md,
                children: [
                  for (final type in emergencyTypes)
                    _tile(type, (box.maxWidth - ResqnetSpacing.md) / 2),
                ],
              ),
            ),
            const SizedBox(height: ResqnetSpacing.xl),
            const Text(
              'How severe is it?',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.navy,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.sm),
            Wrap(
              spacing: ResqnetSpacing.sm,
              runSpacing: ResqnetSpacing.sm,
              children: [
                for (final level in ['Low', 'Medium', 'High', 'Critical'])
                  _severityChip(level),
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
              onPressed: ready
                  ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EmergencyDetailsScreen(draft: _draft),
                        ),
                      )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _severityChip(String level) {
    final selected = _draft.severity == level;
    return Material(
      color: selected ? ResqnetColors.navy : Colors.white,
      borderRadius: BorderRadius.circular(ResqnetRadius.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(ResqnetRadius.pill),
        onTap: () => setState(() => _draft.severity = level),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 68),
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
                  level,
                  style: TextStyle(
                    fontSize: 14,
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

  Widget _tile(String type, double width) {
    final selected = _draft.type == type;
    final radius = BorderRadius.circular(ResqnetRadius.card);
    return SizedBox(
      width: width,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? ResqnetColors.red : Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: selected ? ResqnetColors.red : ResqnetColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => setState(() => _draft.type = type),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 96),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: ResqnetSpacing.lg,
                  horizontal: ResqnetSpacing.sm,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      typeIcon(type),
                      size: 32,
                      color: selected ? Colors.white : ResqnetColors.navy,
                    ),
                    const SizedBox(height: ResqnetSpacing.sm),
                    Text(
                      type,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : ResqnetColors.navy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
