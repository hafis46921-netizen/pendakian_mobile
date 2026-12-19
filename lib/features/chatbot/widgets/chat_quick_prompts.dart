import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

class ChatQuickPrompts extends StatelessWidget {
  final void Function(String prompt) onSelected;

  const ChatQuickPrompts({super.key, required this.onSelected});

  static const _prompts = [
    (
      icon: Icons.hiking_rounded,
      text: 'Persiapan naik gunung',
      prompt: 'Apa saja persiapan naik gunung untuk pemula?',
    ),
    (
      icon: Icons.confirmation_number_outlined,
      text: 'Cek status booking',
      prompt: 'Bagaimana cara cek status booking saya?',
    ),
    (
      icon: Icons.health_and_safety_outlined,
      text: 'Tips keselamatan',
      prompt: 'Tips keselamatan saat pendakian apa saja?',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textMuted = isDark ? AppColors.darkTextMuted : AppColors.textMuted;

    return Column(
      children: _prompts.map((p) {
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Material(
            color: surface,
            borderRadius: AppRadius.lgRadius,
            child: InkWell(
              borderRadius: AppRadius.lgRadius,
              onTap: () => onSelected(p.prompt),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  borderRadius: AppRadius.lgRadius,
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 
                          isDark ? 0.2 : 0.08,
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        p.icon,
                        size: 20,
                        color: isDark
                            ? const Color(0xFF93C5FD)
                            : AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        p.text,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
