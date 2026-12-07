import 'package:flutter/material.dart';

class ResqnetAssetIcon extends StatelessWidget {
  const ResqnetAssetIcon({
    super.key,
    required this.assetPath,
    required this.fallbackIcon,
    this.size = 28,
    this.fallbackColor,
  });

  final String assetPath;
  final IconData fallbackIcon;
  final double size;
  final Color? fallbackColor;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        fallbackIcon,
        size: size * 0.85,
        color: fallbackColor,
      ),
    );
  }
}
