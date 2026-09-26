import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/car.dart';
import '../models/origin.dart';
import '../models/price.dart';
import '../models/price_repository.dart';
import '../services/article_crawler.dart';
import '../services/price_crawler.dart';
import '../services/price_feed_service.dart';
import '../services/user_prefs.dart';
import '../theme/app_theme.dart';
import 'car_deals_section.dart';
import 'car_gallery_section.dart';
import 'car_grid.dart';
import 'car_price_section.dart';
import 'car_rivals_section.dart';
import 'car_score_section.dart';
import 'car_verdict_section.dart';
import 'car_video_section.dart';
import 'favorite_button.dart';
import 'inspection_checklist_section.dart';
import 'motion.dart';
import 'premium_gate.dart';

/// Detail view shown when a card is tapped.
///
/// Presented as a draggable sheet over the grid so the browsing context is
/// preserved — the user can flick it away and keep scrolling the same list.
class CarDetailSheet extends StatelessWidget {
  const CarDetailSheet({
    super.key,
    required this.car,
    this.crawler,
    this.allCars,
  });

  final Car car;

  /// The full catalog, for the rivals section. Resolved from the repository
  /// singleton when null (the usual path).
  final List<Car>? allCars;

  /// Price crawler used by the price section. Injectable for tests.
  final PriceCrawler? crawler;

  static Future<void> show(
    BuildContext context,
    Car car, {
    PriceCrawler? crawler,
    List<Car>? allCars,
  }) {
    // Every entry path goes through here, so this — not the callers — is
    // where a view is recorded for the recents strip.
    unawaited(UserPrefs.instance.recordView(car.id));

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
      builder: (_) =>
          CarDetailSheet(car: car, crawler: crawler, allCars: allCars),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: AppColors.divider, width: 1)),
          ),
          clipBehavior: Clip.antiAlias,
          child: CustomScrollView(
            controller: scrollController,
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _Hero(car: car, scrollController: scrollController),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 15, 18, 40),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _MetaRow(car: car),
                    const SizedBox(height: 22),
                    // The page opens with its conclusion — buy summary,
                    // suitable-for, pros/cons — and the facts follow below,
                    // per the product direction.
                    CarVerdictSection(car: car),
                    const SizedBox(height: 22),
                    CarPriceSection(car: car, crawler: crawler),
                    const SizedBox(height: 22),
                    // Below-market deals: user-triggered crawl of the
                    // classifieds, scored against the used market band.
                    // Subscriber-only — the gate renders the section for
                    // buyers and otherwise a teaser that opens the paywall.
                    PremiumGate(
                      title: 'فرصت‌های زیر بازار',
                      description:
                          'آگهی‌های کارکرده که به‌طور معنادار ارزان‌تر از '
                          'بازارند — با بررسی اصالت هر مورد.',
                      child: CarDealsSection(car: car, crawler: crawler),
                    ),
                    const SizedBox(height: 22),
                    CarScoreSection(car: car),
                    const SizedBox(height: 22),
                    const _SectionLabel('مشخصات'),
                    const SizedBox(height: 8),
                    _SpecTable(car: car),
                    CarVideoSection(car: car),
                    CarGallerySection(car: car),
                    const SizedBox(height: 22),
                    CarIntroSection(car: car),
                    const SizedBox(height: 22),
                    // Checklist + rivals both rank/trigger off the bundled
                    // snapshot; one resolver, two sections.
                    _SheetExtras(car: car, allCars: allCars),
                    const SizedBox(height: 22),
                    if (car.sources.isNotEmpty) ...[
                      const _SectionLabel('منابع'),
                      const SizedBox(height: 9),
                      ...car.sources.map((s) => _SourceLine(url: s)),
                    ],
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Compact, editorial hero: the model identity sits directly over its photo.
class _Hero extends StatelessWidget {
  const _Hero({required this.car, required this.scrollController});

  final Car car;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    // Keep the photo cinematic without letting it dominate the first screen.
    // The height cap also keeps landscape details compact.
    final media = MediaQuery.of(context);
    final heroHeight = [
      media.size.width * 0.64,
      media.size.height *
          (media.orientation == Orientation.landscape ? 0.58 : 0.38),
    ].reduce((a, b) => a < b ? a : b);

    return SizedBox(
      height: heroHeight,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: Hero(
              // Flies in from the tapped card; see carHeroTag in car_grid.
              // Keep the crop aligned throughout the transition.
              tag: carHeroTag(car),
              child: AnimatedBuilder(
                animation: scrollController,
                child: car.image != null
                    ? Image.asset(
                        car.image!,
                        fit: BoxFit.contain,
                        alignment: Alignment.center,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, __, ___) =>
                            const ColoredBox(color: AppColors.card),
                      )
                    : const ColoredBox(color: AppColors.card),
                builder: (context, child) {
                  final reduced = motionDisabled(context);
                  final offset = scrollController.hasClients
                      ? scrollController.offset
                      : 0.0;
                  final shift = reduced
                      ? 0.0
                      : (offset * 0.16).clamp(-12.0, 20.0).toDouble();
                  final scale = reduced || heroHeight <= 0
                      ? 1.0
                      : 1.0 + (shift.abs() / heroHeight).clamp(0.0, 0.06);

                  return Transform.scale(
                    scale: scale,
                    child: Transform.translate(
                      offset: Offset(0, shift),
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.12, 0.58, 1.0],
                  colors: [
                    Color(0x26000000),
                    Color(0xA60B0B0D),
                    AppColors.background,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 10,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
          Positioned(top: 12, right: 16, child: _CloseButton()),
          // Heart sits mirrored from the close button, on the far side of
          // the hero, so both controls are thumb-reachable in RTL.
          Positioned(top: 12, left: 16, child: FavoriteButton(carId: car.id)),
          Positioned(
            left: 20,
            right: 20,
            bottom: 15,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.directions_car_filled_rounded,
                      size: 13,
                      color: AppColors.accentBorder,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        car.brandRawFaName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.meta.copyWith(
                          color: const Color(0xFFE4C4C7),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  car.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.h1.copyWith(
                    fontSize: 25,
                    height: 1.18,
                    shadows: const [
                      Shadow(color: Color(0x66000000), blurRadius: 14),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).maybePop(),
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xA61A1A1E),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: const Icon(Icons.close_rounded, size: 19, color: Colors.white),
      ),
    );
  }
}

/// Fact pills: body class, market status, fuel.
class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.car});

  final Car car;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (car.bodyRaw.isNotEmpty)
          _Fact(text: car.bodyRaw, icon: Icons.category_outlined),
        _Fact(text: car.market.label, icon: Icons.storefront_outlined),
        _Fact(
          text: car.fuel.label,
          icon: car.fuel == Fuel.electric
              ? Icons.bolt_rounded
              : Icons.local_gas_station_outlined,
        ),
      ],
    );
  }
}

/// Spec rows: the structured facts the catalog holds about one model, shown
/// as a compact label/value table. Rows whose value is missing are dropped,
/// so the section never shows half-empty lines.
class _SpecTable extends StatelessWidget {
  const _SpecTable({required this.car});

  final Car car;

  @override
  Widget build(BuildContext context) {
    final origin = CarOrigin.of(car);

    final rows = <(String, String)>[
      ('برند / سازنده', car.brandRawFaName),
      ('کلاس بدنه', car.bodyRaw.isNotEmpty ? car.bodyRaw : car.body.label),
      ('خاستگاه', origin.label),
      ('نوع سوخت', car.fuel.label),
      ('وضعیت در بازار ایران', car.statusRaw),
    ].where((r) => r.$2.trim().isNotEmpty).toList();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 115,
                    child: Text(
                      rows[i].$1,
                      style: AppText.label.copyWith(
                        color: AppColors.textMuted,
                        height: 1.6,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      rows[i].$2,
                      style: AppText.body.copyWith(
                        fontSize: 13.5,
                        height: 1.6,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}/// Resolves the bundled price snapshot once for the two snapshot-driven
/// tail sections, so both appear together after it loads and neither depends
/// on the live price crawl.
class _SheetExtras extends StatefulWidget {
  const _SheetExtras({required this.car, this.allCars});

  final Car car;
  final List<Car>? allCars;

  @override
  State<_SheetExtras> createState() => _SheetExtrasState();
}

class _SheetExtrasState extends State<_SheetExtras> {
  PriceReport? _report;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    final prices =
        PriceRepository.instanceOrNull ?? await PriceRepository.load();
    if (!mounted) return;
    setState(() => _report = prices.reportFor(widget.car));
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final hasUsed = report != null && report.usedRange != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasUsed) ...[
          const InspectionChecklistSection(),
          const SizedBox(height: 22),
        ],
        CarRivalsSection(car: widget.car, allCars: widget.allCars ?? const []),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.chip,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: AppColors.accentBorder),
          const SizedBox(width: 6),
          Text(
            text,
            style: AppText.meta.copyWith(color: const Color(0xFFC8C8CF)),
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

/// Prose paragraphs that make up the intro/analysis block. The encyclopedic
/// article (when the crawl finds one) leads; catalog status and the note fold
/// in behind it so the section reads as one continuous analysis.
List<String> _introParagraphs(Car car, {List<String> article = const []}) {
  return [
    ...article,
    if (car.description.trim().isNotEmpty) car.description.trim(),
    if (car.statusRaw.trim().isNotEmpty) car.statusRaw.trim(),
    if (car.note.trim().isNotEmpty) car.note.trim(),
  ];
}

/// "معرفی و تحلیل" block: catalog text up front, then a richer Persian
/// Wikipedia article layered in as soon as it arrives. The whole thing is
/// clamped to a few lines behind a "مطالعه بیشتر" toggle.
class CarIntroSection extends StatefulWidget {
  const CarIntroSection({super.key, required this.car, this.crawler});

  final Car car;

  /// Injectable for tests; defaults to a shared instance.
  final ArticleCrawler? crawler;

  @override
  State<CarIntroSection> createState() => _CarIntroSectionState();
}

class _CarIntroSectionState extends State<CarIntroSection> {
  static final ArticleCrawler _defaultCrawler = ArticleCrawler();

  CarArticle? _article;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final crawler = widget.crawler ?? _defaultCrawler;
    try {
      final article = await crawler.fetch(widget.car);
      if (!mounted) return;
      setState(() => _article = article);
    } catch (_) {
      // Catalog text already on screen; nothing to add.
    }
  }

  @override
  Widget build(BuildContext context) {
    final article = _article;
    final paragraphs = _introParagraphs(
      widget.car,
      article: article?.paragraphs ?? const [],
    );
    if (paragraphs.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLabel('معرفی و تحلیل'),
        const SizedBox(height: 8),
        _IntroSection(paragraphs: paragraphs),
        if (article != null && !article.isEmpty) ...[
          const SizedBox(height: 6),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              'منبع متن: ${article.sourceLabel}',
              style: AppText.meta.copyWith(
                fontSize: 10.5,
                color: AppColors.textFaint,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Intro text clamped to a few lines, with the remainder behind a
/// "مطالعه بیشتر" toggle.
class _IntroSection extends StatefulWidget {
  const _IntroSection({required this.paragraphs});

  static const int collapsedMaxLines = 5;

  final List<String> paragraphs;

  @override
  State<_IntroSection> createState() => _IntroSectionState();
}

class _IntroSectionState extends State<_IntroSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: motionDuration(context, MotionDurations.quick),
          curve: MotionCurves.standard,
          alignment: Alignment.topCenter,
          child: Text(
            widget.paragraphs.join('\n\n'),
            maxLines: _expanded ? null : _IntroSection.collapsedMaxLines,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: AppText.body.copyWith(fontSize: 13.5, height: 1.85),
          ),
        ),
        const SizedBox(height: 4),
        _ReadMoreToggle(
          expanded: _expanded,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _expanded = !_expanded);
          },
        ),
      ],
    );
  }
}

class _ReadMoreToggle extends StatelessWidget {
  const _ReadMoreToggle({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              expanded ? 'بستن' : 'مطالعه بیشتر',
              style: AppText.label.copyWith(
                fontSize: 12.5,
                color: AppColors.accentBorder,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 17,
              color: AppColors.accentBorder,
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceLine extends StatelessWidget {
  const _SourceLine({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          HapticFeedback.selectionClick();
          PriceFeedService.openUrl(context, url);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 3),
                child: Icon(
                  Icons.link_rounded,
                  size: 14,
                  color: AppColors.textFaint,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    url,
                    style: AppText.meta.copyWith(fontSize: 12, height: 1.5),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Padding(
                padding: EdgeInsets.only(top: 3),
                child: Icon(
                  Icons.open_in_new_rounded,
                  size: 14,
                  color: AppColors.textFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
