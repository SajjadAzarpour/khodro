import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/car.dart';
import '../models/price_format.dart';
import '../models/price_repository.dart';
import '../models/rivals.dart';
import '../theme/app_theme.dart';
import 'car_detail_sheet.dart';
import 'motion.dart';

/// The «رقبای این مدل» block at the end of the detail sheet.
///
/// Suggests same-body-class models whose market price sits nearest to this
/// car's, using the bundled price snapshot — the same data the price section
/// falls back to — so the block works offline and never stalls the sheet on
/// the live crawl. Tapping a rival opens its detail sheet, which turns the
/// detail view from a dead end into the comparison path the product
/// direction asks for.
class CarRivalsSection extends StatefulWidget {
  const CarRivalsSection({
    super.key,
    required this.car,
    required this.allCars,
    this.prices,
    this.finder = const RivalFinder(),
  });

  final Car car;

  /// The full catalog, for candidate selection.
  final List<Car> allCars;

  /// Injectable price source for tests; defaults to the bundled repository.
  final PriceRepository? prices;

  /// Injectable ranker for tests.
  final RivalFinder finder;

  @override
  State<CarRivalsSection> createState() => _CarRivalsSectionState();
}

class _CarRivalsSectionState extends State<CarRivalsSection> {
  PriceRepository? _prices;
  List<Car>? _candidates;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    final prices =
        widget.prices ??
        PriceRepository.instanceOrNull ??
        await PriceRepository.load();
    // The caller usually passes the catalog; the singleton load is a no-op
    // once the app has booted, so this only matters for stray entry paths.
    var candidates = widget.allCars;
    if (candidates.isEmpty) {
      try {
        candidates = (await CarRepository.load()).cars;
      } catch (_) {
        candidates = const [];
      }
    }
    if (!mounted) return;
    setState(() {
      _prices = prices;
      _candidates = candidates;
    });
  }

  @override
  Widget build(BuildContext context) {
    final prices = _prices;
    final candidates = _candidates;
    if (prices == null || candidates == null) {
      return const SizedBox.shrink();
    }

    final rivals = widget.finder.find(widget.car, candidates, prices);
    if (rivals.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _RivalsLabel('رقبای این مدل'),
        const SizedBox(height: 4),
        Text(
          'برای مقایسه، این مدل‌های هم‌کلاس را با قیمت‌های نزدیک ببینید:',
          style: AppText.label.copyWith(fontSize: 11, height: 1.6),
        ),
        const SizedBox(height: 9),
        for (final rival in rivals) ...[
          _RivalTile(
            rival: rival,
            allCars: candidates,
          ),
          const SizedBox(height: 7),
        ],
      ],
    );
  }
}

class _RivalTile extends StatelessWidget {
  const _RivalTile({required this.rival, required this.allCars});

  final RivalCar rival;

  /// Carried through so the opened rival sheet can suggest its own rivals.
  final List<Car> allCars;

  @override
  Widget build(BuildContext context) {
    final car = rival.car;

    return PressableScale(
      pressedScale: 0.97,
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            CarDetailSheet.show(context, car, allCars: allCars);
          },
          borderRadius: BorderRadius.circular(13),
          child: Container(
            padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  height: 38,
                  child: car.image != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset(
                            car.image!,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.low,
                            errorBuilder: (_, __, ___) =>
                                const _RivalPlaceholder(),
                          ),
                        )
                      : const _RivalPlaceholder(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        car.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.meta.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${PriceFormat.compact(rival.basis)} · ${rival.kind.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label.copyWith(fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_left_rounded,
                  size: 18,
                  color: AppColors.accentBorder,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RivalPlaceholder extends StatelessWidget {
  const _RivalPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.chip,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        Icons.directions_car_outlined,
        size: 18,
        color: Colors.white.withValues(alpha: 0.3),
      ),
    );
  }
}

class _RivalsLabel extends StatelessWidget {
  const _RivalsLabel(this.text);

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
