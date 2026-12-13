import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum AppButtonType { primary, secondary, accent, danger }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.type = AppButtonType.primary,
    this.expanded = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonType type;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (type) {
      AppButtonType.primary => (
        AppColors.emerald,
        Colors.white,
        BorderSide.none,
      ),
      AppButtonType.secondary => (
        Colors.white,
        AppColors.emerald,
        const BorderSide(color: AppColors.emerald),
      ),
      AppButtonType.accent => (
        AppColors.emas,
        AppColors.emeraldTua,
        BorderSide.none,
      ),
      AppButtonType.danger => (
        AppColors.terakota,
        Colors.white,
        BorderSide.none,
      ),
    };
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
        Text(label),
      ],
    );
    return SizedBox(
      width: expanded ? double.infinity : null,
      height: 46,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          side: border,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        child: child,
      ),
    );
  }
}
