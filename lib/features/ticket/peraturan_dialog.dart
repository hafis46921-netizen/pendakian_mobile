import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/app_theme.dart';
import '../../widgets/custom_button.dart';
import 'isi_data_diri_page.dart';

class PeraturanDialog extends StatefulWidget {
  final String namaGunung;
  final Map<String, dynamic> dataTiketAwal;

  const PeraturanDialog({
    super.key,
    required this.namaGunung,
    required this.dataTiketAwal,
  });

  @override
  State<PeraturanDialog> createState() => _PeraturanDialogState();
}

class _PeraturanDialogState extends State<PeraturanDialog> {
  bool isChecked = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.xlRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.primary.withValues(alpha: 0.18)
                          : AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      LucideIcons.shieldCheck,
                      color: isDark
                          ? const Color(0xFF5EA2E0)
                          : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Peraturan pendakian',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.namaGunung,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceMuted
                        : AppColors.surfaceMuted,
                    borderRadius: AppRadius.mdRadius,
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Peraturan & kebijakan basecamp',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _RuleItem(
                          isDark: isDark,
                          text:
                              'Setiap pendaki wajib membawa kartu identitas asli (KTP/SIM/Paspor).',
                        ),
                        _RuleItem(
                          isDark: isDark,
                          text:
                              'Dilarang keras membawa senjata tajam, obat-obatan terlarang, serta minuman keras.',
                        ),
                        _RuleItem(
                          isDark: isDark,
                          text:
                              'Wajib membawa perlengkapan mendaki yang standar dan logistik yang cukup.',
                        ),
                        _RuleItem(
                          isDark: isDark,
                          text:
                              'Dilarang melakukan vandalisme, memotong pohon, atau memetik bunga Edelweiss.',
                        ),
                        _RuleItem(
                          isDark: isDark,
                          text:
                              'Sampah logistik wajib dibawa turun kembali ke basecamp. Jika melanggar akan dikenakan denda.',
                        ),
                        _RuleItem(
                          isDark: isDark,
                          text:
                              'Mematuhi segala instruksi dan arahan dari petugas registrasi basecamp.',
                          isLast: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: () => setState(() => isChecked = !isChecked),
                borderRadius: AppRadius.mdRadius,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isChecked
                        ? AppColors.success.withValues(alpha: isDark ? 0.14 : 0.08)
                        : (isDark
                              ? AppColors.darkSurfaceMuted
                              : AppColors.surfaceMuted),
                    borderRadius: AppRadius.mdRadius,
                    border: Border.all(
                      color: isChecked
                          ? AppColors.success.withValues(alpha: 0.35)
                          : (isDark ? AppColors.darkBorder : AppColors.border),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: isChecked,
                          onChanged: (value) {
                            setState(() => isChecked = value ?? false);
                          },
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Saya menerima dan menyetujui seluruh peraturan pendakian yang berlaku.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              fontWeight: FontWeight.w500,
                              color: isChecked
                                  ? (isDark
                                        ? const Color(0xFF4ADE80)
                                        : AppColors.success)
                                  : (isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Lanjutkan',
                icon: LucideIcons.arrowRight,
                onPressed: isChecked
                    ? () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => IsiDataDiriPage(
                              dataTiket: widget.dataTiketAwal,
                            ),
                          ),
                        );
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleItem extends StatelessWidget {
  const _RuleItem({
    required this.isDark,
    required this.text,
    this.isLast = false,
  });

  final bool isDark;
  final String text;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6),
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF5EA2E0) : AppColors.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.55,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
