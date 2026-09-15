import 'package:flutter/material.dart';

import '../models/car.dart';
import '../models/car_verdict.dart';
import '../theme/app_theme.dart';

/// The purchase-decision block at the top of the detail sheet, in the order
/// the product direction lays out: جمع‌بندی خرید → مناسب چه کسی است؟ →
/// مزایا و معایب. All three read from [CarVerdict], which derives everything
/// from catalog data — no invented specs.
class CarVerdictSection extends StatelessWidget {
  const CarVerdictSection({super.key, required this.car});

  final Car car;

  @override
  Widget build(BuildContext context) {
    final verdict = CarVerdict.of(car);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BuySummary(verdict: verdict),
        const SizedBox(height: 18),
        _SuitsFor(tags: verdict.suits),
        const SizedBox(height: 18),
        _ProsCons(pros: verdict.pros, cons: verdict.cons),
      ],
    );
  }
}

/// The headline text of the page: the overall call, rendered as a bordered
/// card so it reads as the page's conclusion, not another spec row.
class _BuySummary extends StatelessWidget {
  const _BuySummary({required this.verdict});

  final CarVerdict verdict;

  @override
  Widget build(BuildContext context) {
    final caution = verdict.caution;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('جمع‌بندی خرید'),
        const SizedBox(height: 8),
        // A colored top edge on a rounded card can't be expressed with a
        // Border (borderRadius requires uniform colors), so the accent strip
        // is clipped into the card's own rounded rect instead.
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.card,
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 2, color: AppColors.accentBorder),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            verdict.summary,
                            style: AppText.body.copyWith(
                              fontSize: 13.5,
                              height: 1.85,
                              color: AppColors.text,
                            ),
                          ),
                          if (caution != null) ...[
                            const SizedBox(height: 9),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 3),
                                  child: Icon(
                                    Icons.info_outline_rounded,
                                    size: 13,
                                    color: AppColors.textFaint,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    caution,
                                    style: AppText.label.copyWith(
                                      fontSize: 11,
                                      height: 1.7,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "مناسب چه کسی است؟" as simple pill tags, plus the counterpart caution line
/// the product doc asks for: when priorities differ, look at the rivals.
class _SuitsFor extends StatelessWidget {
  const _SuitsFor({required this.tags});

  final List<SuitTag> tags;

  static IconData _icon(SuitTag tag) => switch (tag) {
        SuitTag.city => Icons.local_parking_rounded,
        SuitTag.family => Icons.family_restroom_rounded,
        SuitTag.trip => Icons.travel_explore_rounded,
        SuitTag.offroad => Icons.terrain_rounded,
        SuitTag.beginner => Icons.school_rounded,
        SuitTag.economy => Icons.savings_rounded,
        SuitTag.tech => Icons.speed_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('مناسب چه کسی است؟'),
        const SizedBox(height: 9),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tag in tags)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.chip,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_icon(tag), size: 13.5, color: AppColors.accentBorder),
                    const SizedBox(width: 6),
                    Text(
                      tag.label,
                      style: AppText.meta.copyWith(
                        fontSize: 12,
                        color: AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'اگر هزینه نگهداری پایین یا فروش سریع برایتان اولویت دارد، '
            'رقبای هم‌کلاس این مدل را هم بررسی کنید.',
            style: AppText.label.copyWith(fontSize: 10.5, height: 1.7),
          ),
        ],
      ],
    );
  }
}

/// Pros and cons side by side: green checks vs muted crosses, each line
/// short and traceable to catalog data (or an explicit "unknown").
class _ProsCons extends StatelessWidget {
  const _ProsCons({required this.pros, required this.cons});

  final List<String> pros;
  final List<String> cons;

  static const Color _pro = Color(0xFF8FBF6A);
  static const Color _con = Color(0xFFC96A6A);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('مزایا و معایب'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pros.isEmpty)
                // The catalog text names no strength for this model; say so
                // rather than leaving the card one-sided without explanation.
                _Line(
                  text: 'در معرفی این خودرو نقطه قوت برجسته‌ای ذکر نشده است.',
                  icon: Icons.horizontal_rule_rounded,
                  color: AppColors.textFaint,
                ),
              for (final p in pros)
                _Line(text: p, icon: Icons.add_rounded, color: _pro),
              if (pros.isNotEmpty && cons.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
                ),
              for (final c in cons)
                _Line(text: c, icon: Icons.remove_rounded, color: _con),
            ],
          ),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.text, required this.icon, required this.color});

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 12, color: color),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: AppText.body.copyWith(
                fontSize: 12.5,
                height: 1.75,
                color: const Color(0xFFCFCFD6),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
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
        Text(text, style: AppText.h2.copyWith(fontSize: 15)),
      ],
    );
  }
}
