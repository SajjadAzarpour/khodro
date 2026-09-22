import 'package:flutter/material.dart';

import '../models/car.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// Brand browser: a sheet listing every brand with its model count.
///
/// With 58 brands in the catalog, the five body/fuel chips cannot cover
/// browsing by manufacturer, so this is a separate entry point from the
/// header rather than another chip.
class BrandPickerSheet extends StatelessWidget {
  const BrandPickerSheet({
    super.key,
    required this.repository,
    required this.onSelect,
    this.selected,
  });

  final CarRepository repository;
  final ValueChanged<String?> onSelect;
  final String? selected;

  static Future<void> show(
    BuildContext context, {
    required CarRepository repository,
    required ValueChanged<String?> onSelect,
    String? selected,
  }) {
    final routeDuration = motionDuration(context, MotionDurations.standard);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      sheetAnimationStyle: AnimationStyle(
        duration: routeDuration,
        reverseDuration: routeDuration,
      ),
      builder: (_) => BrandPickerSheet(
        repository: repository,
        onSelect: onSelect,
        selected: selected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brands = repository.brandsFa();

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'برندها',
                        style: AppText.h2.copyWith(fontSize: 18),
                      ),
                    ),
                    Text('${brands.length} برند', style: AppText.meta),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.divider),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  physics: const BouncingScrollPhysics(),
                  itemCount: brands.length + 1,
                  itemBuilder: (context, index) {
                    // Index 0 clears the selection.
                    if (index == 0) {
                      return _BrandRow(
                        label: 'همه برندها',
                        count: repository.cars.length,
                        active: selected == null,
                        onTap: () {
                          onSelect(null);
                          Navigator.of(context).maybePop();
                        },
                      );
                    }

                    final brand = brands[index - 1];
                    return _BrandRow(
                      label: brand.label,
                      count: brand.count,
                      active: brand.name == selected,
                      onTap: () {
                        onSelect(brand.name);
                        Navigator.of(context).maybePop();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BrandRow extends StatelessWidget {
  const _BrandRow({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      pressedScale: 0.985,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: motionDuration(context, MotionDurations.quick),
          curve: MotionCurves.standard,
          decoration: BoxDecoration(
            color: active
                ? AppColors.accent.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: AppText.chip.copyWith(
                      fontSize: 14.5,
                      color: active ? AppColors.accentBorder : AppColors.text,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.accent
                        : Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$count',
                    style: AppText.label.copyWith(
                      color: active ? Colors.white : AppColors.textFaint,
                      fontSize: 11,
                    ),
                  ),
                ),
                if (active) ...[
                  const SizedBox(width: 10),
                  const Icon(
                    Icons.check_rounded,
                    size: 17,
                    color: AppColors.accentBorder,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
