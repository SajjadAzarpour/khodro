import 'package:flutter/material.dart';

import '../models/car.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// Hero tag for one car's photo, shared by the card and the detail sheet so
/// tapping a card flies the image into the sheet instead of a hard cut.
String carHeroTag(Car car) => 'car-hero-${car.id}';

/// A single car card: full-bleed photo, dark scrim at the bottom, name over it.
///
/// Mirrors the reference design where the imagery carries the layout and the
/// text is a light overlay rather than a separate block below the image.
class CarCard extends StatelessWidget {
  const CarCard({super.key, required this.car, required this.onTap});

  final Car car;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _CardImage(car: car),

              // Bottom scrim so white text stays legible over bright bodywork.
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.35, 0.68, 1.0],
                      colors: [
                        Colors.transparent,
                        Color(0x66000000),
                        Color(0xD9000000),
                      ],
                    ),
                  ),
                ),
              ),

              // Fuel badge, top-start. Only shown for non-petrol models so it
              // stays a meaningful signal instead of decorating every card.
              if (car.fuel != Fuel.petrol)
                Positioned(
                  top: 10,
                  right: 10,
                  child: _FuelBadge(fuel: car.fuel),
                ),

              Positioned(
                left: 12,
                right: 12,
                bottom: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      car.name,
                      style: AppText.cardTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      car.bodyRaw,
                      style: AppText.meta.copyWith(
                        fontSize: 11.5,
                        color: const Color(0xFFB9B9C2),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders the car photo, or a branded placeholder when the catalog has none.
class _CardImage extends StatelessWidget {
  const _CardImage({required this.car});

  final Car car;

  @override
  Widget build(BuildContext context) {
    final path = car.image;
    final photo = path == null
        ? _Placeholder(name: car.name, brand: car.brandFaName)
        : Image.asset(
            path,
            fit: BoxFit.cover,
            // The photos are square; cover-cropping into tall cards can clip the
            // roofline, so bias the crop slightly upward toward the car body.
            alignment: const Alignment(0, -0.1),
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) =>
                _Placeholder(name: car.name, brand: car.brandFaName),
          );

    return Hero(
      tag: carHeroTag(car),
      // Keep the crop consistent mid-flight: without this the card's -0.1
      // alignment would jump to the sheet's default while the hero animates.
      flightShuttleBuilder: (_, __, ___, ____, _____) => photo,
      child: photo,
    );
  }
}

/// Shown for models whose photo is not yet in the catalog.
///
/// The catalog is still being filled in, so a meaningful fraction of cards
/// have no image. A flat dark box reads as a rendering bug, so this renders a
/// visible car glyph and the brand name instead.
class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.name, required this.brand});

  final String name;
  final String brand;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2C2C34), Color(0xFF191920)],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.directions_car_outlined,
              size: 34,
              color: Colors.white.withValues(alpha: 0.34),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                brand,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(
                  color: Colors.white.withValues(alpha: 0.42),
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FuelBadge extends StatelessWidget {
  const _FuelBadge({required this.fuel});

  final Fuel fuel;

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = switch (fuel) {
      Fuel.electric => ('برقی', Icons.bolt_rounded, const Color(0xFF34C759)),
      Fuel.hybrid => ('هیبرید', Icons.eco_rounded, const Color(0xFF30B0C7)),
      Fuel.petrol => ('', Icons.local_gas_station_rounded, Colors.white),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppText.label.copyWith(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Staggered two-column grid with incremental ("lazy") paging.
///
/// The catalog has 263 models and the grid is a staggered masonry, which rules
/// out `SliverGrid` (it forces uniform extents). Building the whole thing at
/// once was the source of the original jank: ~263 cards, each decoding a
/// 720px JPEG, all mounted on first paint.
///
/// Instead the layout runs in two stages:
///   1. A cheap pass computes every card's height from its column width and
///      the repeating aspect rhythm — pure arithmetic, no widgets.
///   2. Only the pages revealed so far are built, inside two `SliverList`s
///      whose cumulative heights are pinned with list padding so the
///      scroll extent stays correct as more pages are revealed.
///
/// Page size is deliberately larger than a screenful so a fling reveals a
/// whole page at a time and the user rarely sees the loader.
///
/// The columns are plain `Column`s, not nested scrollables: a shrink-wrapped
/// `ListView` inside a `SliverToBoxAdapter` asserts on negative min-height
/// constraints and breaks the sliver child-order invariant during overscroll.
class CarMasonryGrid extends StatefulWidget {
  const CarMasonryGrid({
    super.key,
    required this.cars,
    required this.onTap,
    this.padding = const EdgeInsets.fromLTRB(14, 0, 14, 100),
    this.spacing = 11,
    this.pageSize = 24,
  });

  final List<Car> cars;
  final void Function(Car car) onTap;
  final EdgeInsets padding;
  final double spacing;

  /// How many cards to add each time the end of the list approaches.
  final int pageSize;

  /// Responsive column count: 2 on a portrait phone, 3 in landscape, 4 on a
  /// tablet/desktop window. The app must render correctly at every rotation,
  /// so the grid never assumes a fixed phone-portrait width.
  static int columnCountFor(double width) => width < 560
      ? 2
      : width < 840
      ? 3
      : 4;

  @override
  State<CarMasonryGrid> createState() => _CarMasonryGridState();
}

class _CarMasonryGridState extends State<CarMasonryGrid> {
  final ScrollController _scroll = ScrollController();

  int _visibleCount = 0;

  /// Layout for the whole list, computed once per (cars, width) pair.
  _MasonryLayout? _layout;
  double _laidOutForWidth = -1;
  List<Car>? _laidOutForCars;

  @override
  void initState() {
    super.initState();
    _visibleCount = widget.pageSize;
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_visibleCount >= widget.cars.length) return;

    // Start the next page before the user actually hits the bottom, so the
    // reveal lands during momentum rather than after the list stops.
    final remaining =
        _scroll.position.maxScrollExtent - _scroll.position.pixels;
    if (remaining < _scroll.position.viewportDimension * 1.5) {
      setState(() {
        _visibleCount = (_visibleCount + widget.pageSize).clamp(
          0,
          widget.cars.length,
        );
      });
    }
  }

  void _ensureLayout(double width) {
    final cars = widget.cars;
    if (_layout != null &&
        _laidOutForWidth == width &&
        identical(_laidOutForCars, cars)) {
      return;
    }
    final columns = CarMasonryGrid.columnCountFor(width);
    final spacing = widget.spacing;
    _layout = _MasonryLayout.compute(
      cars: cars,
      columnWidth:
          (width - widget.padding.horizontal - spacing * (columns - 1)) /
          columns,
      spacing: spacing,
      columns: columns,
    );
    _laidOutForWidth = width;
    _laidOutForCars = cars;
  }

  @override
  void didUpdateWidget(CarMasonryGrid old) {
    super.didUpdateWidget(old);
    if (!identical(old.cars, widget.cars)) {
      // A filter/search change is a new list; restart paging from the top.
      _visibleCount = widget.pageSize;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cars.isEmpty) {
      return const _EmptyState();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        _ensureLayout(constraints.maxWidth);
        final layout = _layout!;
        final columnCount = layout.columnCount;

        final shown = _visibleCount.clamp(0, widget.cars.length);

        // The columns live inside one Row, and each column is a plain list
        // sized to the content built so far. Laziness comes from paging [shown]
        // cards, and the outer CustomScrollView stays the only scroller.
        return CustomScrollView(
          controller: _scroll,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: widget.padding,
              sliver: SliverToBoxAdapter(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var c = 0; c < columnCount; c++) ...[
                      if (c > 0) SizedBox(width: widget.spacing),
                      Expanded(
                        child: _MasonryColumn(
                          layout: layout,
                          cars: widget.cars,
                          column: c,
                          shown: shown,
                          spacing: widget.spacing,
                          onTap: widget.onTap,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (shown < widget.cars.length)
              SliverToBoxAdapter(
                child: _PageLoader(remaining: widget.cars.length - shown),
              ),
          ],
        );
      },
    );
  }
}

/// One column of the staggered grid.
///
/// Plain `Column`, not a `ListView`: a shrink-wrapped viewport nested inside a
/// `SliverToBoxAdapter` produces unstable height constraints (the negative
/// minimum-height and sliver child-order assertions), while the outer
/// `CustomScrollView` is the only scroller anyway. Laziness comes from paging
/// the [shown] cards in the parent, not from lazy child building.
class _MasonryColumn extends StatelessWidget {
  const _MasonryColumn({
    required this.layout,
    required this.cars,
    required this.column,
    required this.shown,
    required this.spacing,
    required this.onTap,
  });

  final _MasonryLayout layout;
  final List<Car> cars;
  final int column;
  final int shown;
  final double spacing;
  final void Function(Car car) onTap;

  @override
  Widget build(BuildContext context) {
    final indices = layout.indicesInColumn(column, shown);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var k = 0; k < indices.length; k++)
          Padding(
            padding: EdgeInsets.only(bottom: spacing),
            child: SizedBox(
              height: layout.heightFor(indices[k]),
              // Stagger the reveal within each column: a card animates only
              // on mount (keyed by car id, so re-filtered survivors don't
              // replay it). Cards already on screen are untouched.
              child: EntranceFadeSlide(
                key: ValueKey(cars[indices[k]].id),
                delay: Duration(milliseconds: 55 * k.clamp(0, 6)),
                child: CarCard(
                  car: cars[indices[k]],
                  onTap: () => onTap(cars[indices[k]]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Precomputed geometry for the staggered grid.
///
/// Holds, for every card index, its pixel height and which column it lands in.
/// Card heights follow a repeating rhythm so the grid looks composed rather
/// than noisy; the running column total decides placement.
class _MasonryLayout {
  _MasonryLayout._({
    required this.aspects,
    required this.columns,
    required this.columnWidth,
    required this.spacing,
    required this.columnCount,
  });

  final List<double> aspects;
  final List<int> columns;
  final double columnWidth;
  final double spacing;

  /// How many vertical columns the layout was computed for.
  final int columnCount;

  static const List<double> _pattern = [0.78, 1.05, 0.92, 0.74, 1.02, 0.86];

  factory _MasonryLayout.compute({
    required List<Car> cars,
    required double columnWidth,
    required double spacing,
    required int columns,
  }) {
    final aspects = List<double>.filled(cars.length, 0);
    final assigned = List<int>.filled(cars.length, 0);
    final heights = List<double>.filled(columns, 0);

    for (var i = 0; i < cars.length; i++) {
      final aspect = _pattern[i % _pattern.length];
      aspects[i] = aspect;
      // Tallest-shortest-column-first keeps the columns balanced at any count.
      var target = 0;
      for (var c = 1; c < columns; c++) {
        if (heights[c] < heights[target]) target = c;
      }
      assigned[i] = target;
      heights[target] += columnWidth / aspect + spacing;
    }

    return _MasonryLayout._(
      aspects: aspects,
      columns: assigned,
      columnWidth: columnWidth,
      spacing: spacing,
      columnCount: columns,
    );
  }

  double heightFor(int index) => columnWidth / aspects[index];

  /// Card indices assigned to [column], truncated to the first [limit] cards.
  List<int> indicesInColumn(int column, int limit) {
    final out = <int>[];
    final stop = limit < columns.length ? limit : columns.length;
    for (var i = 0; i < stop; i++) {
      if (columns[i] == column) out.add(i);
    }
    return out;
  }
}

/// Footer shown while more pages remain.
class _PageLoader extends StatelessWidget {
  const _PageLoader({required this.remaining});

  final int remaining;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 26),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: MotionProgressIndicator(
            size: 22,
            strokeWidth: 2,
            color: Colors.white.withValues(alpha: 0.28),
            semanticsLabel: 'در حال بارگذاری خودروها',
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    // Entrance: the icon pops in with a slight overshoot and the caption
    // fades up, so "no results" reads as a state, not a dead screen.
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: EntranceFadeSlide(
          duration: const Duration(milliseconds: 350),
          child: TweenAnimationBuilder(
            tween: Tween<double>(
              begin: motionDisabled(context) ? 1 : 0.6,
              end: 1,
            ),
            duration: motionDuration(context, MotionDurations.emphasis),
            curve: MotionCurves.pop,
            builder: (context, scale, _) {
              return Transform.scale(
                scale: scale,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.search_off_rounded,
                      size: 46,
                      color: Colors.white24,
                    ),
                    SizedBox(height: 14),
                    Text('خودرویی با این مشخصات پیدا نشد', style: AppText.meta),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
