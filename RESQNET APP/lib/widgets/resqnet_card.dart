import 'package:flutter/material.dart';

import '../core/theme/resqnet_theme.dart';

class ResqnetCard extends StatelessWidget {
  const ResqnetCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ResqnetSpacing.lg),
    this.margin = const EdgeInsets.only(bottom: ResqnetSpacing.md),
    this.color = ResqnetColors.card,
    this.borderColor = ResqnetColors.border,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color color;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ResqnetRadius.card);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
  }
}

class ResqnetSectionTitle extends StatelessWidget {
  const ResqnetSectionTitle(
    this.text, {
    super.key,
    this.topPadding = ResqnetSpacing.md,
    this.bottomPadding = ResqnetSpacing.sm,
    this.trailing,
  });

  final String text;
  final double topPadding;
  final double bottomPadding;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.navy,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
