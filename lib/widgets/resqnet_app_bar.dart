import 'package:flutter/material.dart';

import '../core/theme/resqnet_theme.dart';

class ResqnetAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ResqnetAppBar({
    super.key,
    required this.title,
    this.isDanger = false,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
  });

  final String title;
  final bool isDanger;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      backgroundColor: isDanger ? ResqnetColors.red : ResqnetColors.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      actions: actions,
    );
  }
}
