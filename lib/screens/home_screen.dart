import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/car.dart';
import '../models/origin.dart';
import '../models/price_format.dart';
import '../services/user_prefs.dart';
import '../state/catalog_controller.dart';
import '../state/entitlements.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_picker_sheet.dart';
import '../widgets/car_detail_sheet.dart';
import '../widgets/car_grid.dart';
import '../widgets/filter_chip_bar.dart';
import '../widgets/motion.dart';

/// The catalog home screen: title, origin tabs, filter chips, staggered grid.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.repository});

  final CarRepository repository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final CatalogController _controller = CatalogController(
    widget.repository,
  );
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    // Load the persisted favorites/recency once the screen exists; the strip
    // and the saved chip light up when this resolves.
    UserPrefs.instance.load();
    UserPrefs.instance.addListener(_onPrefsChanged);
    // Same for the premium grant: cached value first, then a silent Bazaar
    // reconcile that can unlock the gated section without a restart.
    Entitlements.instance.load();
    // Keep the chip row in sync when the search field closes.
    _searchFocus.addListener(() {
      if (!_searchFocus.hasFocus &&
          _searchOpen &&
          _searchController.text.isEmpty) {
        setState(() => _searchOpen = false);
      }
    });
  }

  void _onPrefsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    UserPrefs.instance.removeListener(_onPrefsChanged);
    _controller.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() => _searchOpen = !_searchOpen);
    if (_searchOpen) {
      _searchFocus.requestFocus();
    } else {
      _searchController.clear();
      _controller.search('');
      _searchFocus.unfocus();
    }
  }

  void _openDetail(Car car) {
    HapticFeedback.selectionClick();
    CarDetailSheet.show(context, car, allCars: widget.repository.cars);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.background,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: GestureDetector(
        // Tap outside the search field closes the keyboard and collapses it —
        // the standard behavior users expect from this pattern.
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            bottom: false,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(
                      controller: _controller,
                      onOpenBrands: () => BrandPickerSheet.show(
                        context,
                        repository: widget.repository,
                        selected: _controller.brand,
                        onSelect: _controller.selectBrand,
                      ),
                      onClear: () {
                        HapticFeedback.selectionClick();
                        _searchController.clear();
                        _controller.clearAll();
                      },
                    ),
                    const SizedBox(height: 12),
                    _OriginTabs(controller: _controller),
                    const SizedBox(height: 12),
                    FilterChipBar(
                      controller: _controller,
                      searchOpen: _searchOpen,
                      searchController: _searchController,
                      focusNode: _searchFocus,
                      onToggleSearch: _toggleSearch,
                      onQueryChanged: _controller.search,
                    ),
                    // «بازدیدهای اخیر» — the user's own comparison trail.
                    // Sits between the chips and the grid so it is always
                    // one glance away, and collapses to nothing until the
                    // user has actually opened a few cars.
                    _RecentsStrip(
                      prefs: UserPrefs.instance,
                      repository: widget.repository,
                      onTap: _openDetail,
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: CarMasonryGrid(
                        cars: _controller.visible,
                        onTap: _openDetail,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented control splitting the catalog into Iranian and foreign cars.
///
/// This is the top-level browse axis and is mutually exclusive with itself but
/// composes with the chips below, so "خارجی + شاسی‌بلند" works as expected.
class _OriginTabs extends StatelessWidget {
  const _OriginTabs({required this.controller});

  final CatalogController controller;

  @override
  Widget build(BuildContext context) {
    final counts = controller.originCounts;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        height: 42,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            for (final origin in [null, ...CarOrigin.values])
              Expanded(
                child: _OriginTab(
                  label: origin?.label ?? 'همه',
                  count: origin == null
                      ? controller.totalCount
                      : (counts[origin] ?? 0),
                  selected: controller.origin == origin,
                  onTap: () => controller.selectOrigin(origin),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OriginTab extends StatelessWidget {
  const _OriginTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      pressedScale: 0.94,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: motionDuration(context, MotionDurations.quick),
          curve: MotionCurves.standard,
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.accentBorder : Colors.transparent,
              width: 1,
            ),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppText.chip.copyWith(
                    fontSize: 12.5,
                    color: selected ? Colors.white : AppColors.textMuted,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '$count',
                  style: AppText.label.copyWith(
                    fontSize: 10,
                    color: selected
                        ? Colors.white.withValues(alpha: 0.72)
                        : AppColors.textFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Title row: big headline on the right, actions on the left.
class _Header extends StatelessWidget {
  const _Header({
    required this.controller,
    required this.onOpenBrands,
    required this.onClear,
  });

  final CatalogController controller;
  final VoidCallback onOpenBrands;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final count = controller.visible.length;
    final showing = controller.isFiltered;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The headline swaps as a soft fade-up when the active tab or
                // filter changes, instead of snapping between titles.
                AnimatedSwitcher(
                  duration: motionDuration(context, MotionDurations.standard),
                  reverseDuration: motionDuration(
                    context,
                    MotionDurations.standard,
                  ),
                  switchInCurve: MotionCurves.standard,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: motionDisabled(context)
                            ? Offset.zero
                            : const Offset(0, 0.15),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: Text(
                    controller.headline,
                    key: ValueKey(controller.headline),
                    style: AppText.h1,
                  ),
                ),
                const SizedBox(height: 5),
                AnimatedSwitcher(
                  duration: motionDuration(context, MotionDurations.quick),
                  reverseDuration: motionDuration(
                    context,
                    MotionDurations.quick,
                  ),
                  transitionBuilder: (child, anim) =>
                      FadeTransition(opacity: anim, child: child),
                  // Keep the child stable while only the result count
                  // changes so AnimatedNumber can interpolate it. The key
                  // changes only when the sentence shape changes.
                  child: _CatalogCount(
                    key: ValueKey(showing),
                    count: count,
                    totalCount: controller.totalCount,
                    showing: showing,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                PressableScale(
                  pressedScale: 0.9,
                  child: _HeaderButton(
                    icon: Icons.tune_rounded,
                    onTap: onOpenBrands,
                  ),
                ),
                if (showing) ...[
                  const SizedBox(width: 8),
                  EntranceFadeSlide(
                    slide: 0.2,
                    duration: MotionDurations.quick,
                    child: TextButton(
                      onPressed: onClear,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        minimumSize: const Size(0, 36),
                        backgroundColor: AppColors.chip,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      child: Text(
                        'پاک کردن',
                        style: AppText.meta.copyWith(
                          color: AppColors.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The result subtitle keeps its Persian sentence intact while animating the
/// changing filtered count instead of replacing the whole string at once.
class _CatalogCount extends StatelessWidget {
  const _CatalogCount({
    super.key,
    required this.count,
    required this.totalCount,
    required this.showing,
  });

  final int count;
  final int totalCount;
  final bool showing;

  @override
  Widget build(BuildContext context) {
    final suffix = showing
        ? ' خودرو از ${PriceFormat.group(totalCount)} مدل'
        : ' مدل خودرو';

    return AnimatedNumber(
      value: count.toDouble(),
      builder: (context, animatedCount) => Text(
        '${PriceFormat.group(animatedCount.round())}$suffix',
        style: AppText.meta,
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      pressedScale: 0.88,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 42,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.chip,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 18, color: AppColors.textMuted),
        ),
      ),
    );
  }
}

/// «بازدیدهای اخیر» — the last few models this user opened, in view order.
///
/// When someone is comparing four cars they cannot remember which was which;
/// this strip quietly does half of what a compare feature would. Hidden
/// entirely until there is something to show, so first-run stays clean.
class _RecentsStrip extends StatelessWidget {
  const _RecentsStrip({
    required this.prefs,
    required this.repository,
    required this.onTap,
  });

  final UserPrefs prefs;
  final CarRepository repository;
  final ValueChanged<Car> onTap;

  @override
  Widget build(BuildContext context) {
    if (!prefs.loaded || prefs.recent.isEmpty) return const SizedBox.shrink();

    final byId = {for (final c in repository.cars) c.id: c};
    final cars = [
      for (final id in prefs.recent)
        if (byId[id] != null) byId[id]!,
    ];
    if (cars.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              const Icon(
                Icons.history_rounded,
                size: 13,
                color: AppColors.textFaint,
              ),
              const SizedBox(width: 6),
              Text(
                'بازدیدهای اخیر',
                style: AppText.label.copyWith(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 58,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: cars.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final car = cars[index];
              return PressableScale(
                pressedScale: 0.94,
                child: GestureDetector(
                  onTap: () => onTap(car),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 188,
                    height: 58,
                    padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                    decoration: BoxDecoration(
                      color: AppColors.chip,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 54,
                          child: car.image != null
                              ? Image.asset(
                                  car.image!,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.low,
                                  errorBuilder: (_, _, _) =>
                                      const Icon(
                                        Icons.directions_car_outlined,
                                        size: 20,
                                        color: AppColors.textFaint,
                                      ),
                                )
                              : const Icon(
                                  Icons.directions_car_outlined,
                                  size: 20,
                                  color: AppColors.textFaint,
                                ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                car.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.meta.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.text,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                car.brandFaName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.label.copyWith(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
