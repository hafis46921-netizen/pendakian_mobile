import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum BadgeTone { success, warning, danger, info, neutral, primary }

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
    this.compact = false,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (bg, fg) = _colors(isDark);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: fg.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 14, color: fg),
            SizedBox(width: compact ? 4 : 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: fg,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  (Color, Color) _colors(bool isDark) {
    switch (tone) {
      case BadgeTone.success:
        return isDark
            ? (const Color(0xFF163B2A), const Color(0xFF4ADE80))
            : (AppColors.successSoft, AppColors.success);
      case BadgeTone.warning:
        return isDark
            ? (const Color(0xFF3D3014), const Color(0xFFFBBF24))
            : (AppColors.warningSoft, const Color(0xFFB45309));
      case BadgeTone.danger:
        return isDark
            ? (const Color(0xFF402020), const Color(0xFFF87171))
            : (AppColors.dangerSoft, AppColors.danger);
      case BadgeTone.info:
        return isDark
            ? (const Color(0xFF163046), const Color(0xFF7DD3FC))
            : (AppColors.infoSoft, AppColors.info);
      case BadgeTone.primary:
        return isDark
            ? (const Color(0xFF183554), const Color(0xFF93C5FD))
            : (AppColors.primaryContainer, AppColors.primary);
      case BadgeTone.neutral:
        return isDark
            ? (AppColors.darkFieldFill, AppColors.darkTextSecondary)
            : (AppColors.fieldFill, AppColors.textSecondary);
    }
  }
}
