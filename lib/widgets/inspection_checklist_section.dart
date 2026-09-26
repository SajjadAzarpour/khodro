import 'package:flutter/material.dart';

import '../models/inspection_checklist.dart';
import '../theme/app_theme.dart';

/// The «بررسی قبل از خرید خودرو کارکرده» block in the detail sheet.
///
/// Static curated content shown when the car carries کارکرده quotes — the
/// buyer of this model will most likely be buying one used, and this is the
/// kind of section buyers screenshot and take to the inspection.
class InspectionChecklistSection extends StatelessWidget {
  const InspectionChecklistSection({super.key});

  @override
  Widget build(BuildContext context) {
    final checks = InspectionChecklist.checks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 14,
              decoration: BoxDecoration(
                color: AppColors.accentBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'بررسی قبل از خرید (کارکرده)',
              style: AppText.h2.copyWith(fontSize: 15),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'اگر نسخه کارکرده می‌خرید، پیش از معامله این‌ها را بررسی کنید:',
          style: AppText.label.copyWith(fontSize: 11, height: 1.6),
        ),
        const SizedBox(height: 9),
        Container(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            children: [
              for (var i = 0; i < checks.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.divider),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        margin: const EdgeInsets.only(top: 2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.accent.withValues(alpha: 0.35),
                          border: Border.all(
                            color: AppColors.accentBorder.withValues(
                              alpha: 0.5,
                            ),
                          ),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              checks[i].title,
                              style: AppText.meta.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.text,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              checks[i].detail,
                              style: AppText.label.copyWith(
                                fontSize: 11,
                                height: 1.7,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
