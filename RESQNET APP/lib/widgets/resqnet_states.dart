import 'package:flutter/material.dart';

import '../core/theme/resqnet_theme.dart';
import 'resqnet_card.dart';

class ResqnetLoadingCard extends StatelessWidget {
  const ResqnetLoadingCard({super.key, this.message = 'Loading...'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ResqnetCard(
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: ResqnetColors.navy,
            ),
          ),
          const SizedBox(width: ResqnetSpacing.md),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: ResqnetColors.muted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class ResqnetMessageCard extends StatelessWidget {
  const ResqnetMessageCard({
    super.key,
    required this.icon,
    required this.message,
    this.iconColor = ResqnetColors.muted,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final Color iconColor;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return ResqnetCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: ResqnetSpacing.md),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: ResqnetColors.textSecondary,
                fontSize: 13.5,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: ResqnetSpacing.sm),
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class ResqnetCacheBanner extends StatelessWidget {
  const ResqnetCacheBanner({
    super.key,
    this.text = 'Showing saved data. It may be out of date.',
  });

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: ResqnetSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: ResqnetSpacing.md,
        vertical: ResqnetSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: ResqnetColors.redSoft,
        borderRadius: BorderRadius.circular(ResqnetRadius.input),
        border: Border.all(color: ResqnetColors.red.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, size: 16, color: ResqnetColors.red),
          const SizedBox(width: ResqnetSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ResqnetColors.redDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ResqnetEmptyState extends StatelessWidget {
  const ResqnetEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.actionIsDanger = false,
  });

  final IconData icon;
  final String message;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool actionIsDanger;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ResqnetSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                color: ResqnetColors.navyTint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: ResqnetColors.navy),
            ),
            const SizedBox(height: ResqnetSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.textPrimary,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: ResqnetSpacing.xs),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: ResqnetColors.muted,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: ResqnetSpacing.lg),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      actionIsDanger ? ResqnetColors.red : ResqnetColors.navy,
                  minimumSize: const Size(180, 48),
                ),
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ResqnetPrimaryButton extends StatelessWidget {
  const ResqnetPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isDanger = false,
    this.icon,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isDanger;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      backgroundColor: isDanger ? ResqnetColors.red : ResqnetColors.navy,
      disabledBackgroundColor:
          (isDanger ? ResqnetColors.red : ResqnetColors.navy)
              .withValues(alpha: 0.4),
      foregroundColor: Colors.white,
      disabledForegroundColor: Colors.white.withValues(alpha: 0.9),
      minimumSize: Size.fromHeight(height),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ResqnetRadius.input),
      ),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    );

    if (icon != null) {
      return FilledButton.icon(
        style: style,
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(label),
      );
    }
    return FilledButton(
      style: style,
      onPressed: onPressed,
      child: Text(label),
    );
  }
}
