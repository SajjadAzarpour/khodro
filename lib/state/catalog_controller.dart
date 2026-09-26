import 'package:flutter/foundation.dart';

import '../models/brand_fa.dart';
import '../models/car.dart';
import '../models/origin.dart';
import '../services/user_prefs.dart';

/// The chip filters shown under the header, in display order.
///
/// The saved shortcut leads — a user returning to their shortlist should not
/// scroll for it — followed by body categories, fuel categories and the
/// recency shortcut.
enum CatalogFilter {
  favorites('ذخیره‌شده‌ها'),
  sedan('سدان'),
  crossover('کراس‌اوور'),
  suv('شاسی‌بلند'),
  hatchback('هاچ‌بک'),
  pickup('پیکاپ'),
  van('وانت و ون'),
  other('سایر بدنه‌ها'),
  electric('برقی'),
  hybrid('هیبریدی'),
  petrol('بنزینی'),
  newest('جدیدترین‌ها');

  const CatalogFilter(this.label);

  final String label;
}

/// How the visible list is sorted.
enum CatalogSort {
  /// Orders models by the market-usage signals available in the catalog.
  ///
  /// The source data does not currently contain a numeric fuel-consumption
  /// field. It does contain market language such as «پرتعدادترین» and
  /// «بسیار رایج», so the default uses those signals to surface the cars users
  /// are most likely to be looking for first.
  popularity('پرکاربردتر'),
  name('نام'),
  brand('برند');

  const CatalogSort(this.label);

  final String label;
}

/// Holds the catalog plus the currently active filter / search / sort.
///
/// Kept as a [ChangeNotifier] rather than pulling in a state-management
/// package: there is exactly one screen of state and the derivations are
/// cheap (197 records), so the extra dependency would not earn its keep.
class CatalogController extends ChangeNotifier {
  CatalogController(this.repository) {
    prefs.addListener(_onPrefsChanged);
    _apply();
  }

  final CarRepository repository;

  CatalogFilter? _filter;
  CatalogSort _sort = CatalogSort.popularity;
  String _query = '';
  String? _brand;
  CarOrigin? _origin;

  /// Per-user state (favorites). The controller never writes to it; it only
  /// reads so the saved chip and the saved view reflect the hearts.
  UserPrefs get prefs => UserPrefs.instance;

  void _onPrefsChanged() => _apply();

  @override
  void dispose() {
    prefs.removeListener(_onPrefsChanged);
    super.dispose();
  }

  /// Visible cars after filter + search + sort.
  List<Car> get visible => _visible;
  List<Car> _visible = const [];

  CatalogFilter? get filter => _filter;
  CatalogSort get sort => _sort;
  String get query => _query;

  /// Selected brand, or null for all brands.
  String? get brand => _brand;

  /// Iranian / foreign restriction, or null for both.
  CarOrigin? get origin => _origin;

  /// Origin tally across the whole catalog, for the tab badges.
  Map<CarOrigin, int> get originCounts => _originCounts;
  late final Map<CarOrigin, int> _originCounts = _countOrigins();

  Map<CarOrigin, int> _countOrigins() {
    final counts = <CarOrigin, int>{};
    for (final car in repository.cars) {
      final origin = CarOrigin.of(car);
      counts[origin] = (counts[origin] ?? 0) + 1;
    }
    return counts;
  }

  /// Total models in the catalog, regardless of filtering.
  int get totalCount => repository.cars.length;

  /// True when a filter, brand, origin, query or the saved-only view is
  /// narrowing the list.
  bool get isFiltered =>
      _filter != null ||
      _brand != null ||
      _origin != null ||
      _query.trim().isNotEmpty;

  /// True while the catalog is narrowed to the user's saved cars.
  bool get showingFavorites => _filter == CatalogFilter.favorites;

  /// The headline shown above the grid — mirrors "همه خودروها" in the design,
  /// but reflects the active filter so the user always knows what they see.
  String get headline {
    if (_query.trim().isNotEmpty) return 'نتایج جست‌وجو';
    if (_brand != null) return brandFa(_brand!);
    if (_filter != null) return _filter!.label;
    return _origin?.label ?? 'همه خودروها';
  }

  void selectBrand(String? brand) {
    _brand = brand;
    _apply();
  }

  /// Sets the Iranian/foreign restriction. Passing the active value clears it,
  /// matching the chip behaviour; passing null always returns to "all".
  void selectOrigin(CarOrigin? next) {
    _origin = (_origin == next) ? null : next;
    _apply();
  }

  void selectFilter(CatalogFilter? next) {
    // Tapping the active chip clears it, which is the behaviour users expect
    // from a single-select chip row.
    _filter = (_filter == next) ? null : next;
    _apply();
  }

  void setSort(CatalogSort next) {
    _sort = next;
    _apply();
  }

  void search(String value) {
    _query = value;
    _apply();
  }

  void clearAll() {
    _filter = null;
    _brand = null;
    _origin = null;
    _query = '';
    _apply();
  }

  void _apply() {
    var result = repository.cars;

    final activeOrigin = _origin;
    if (activeOrigin != null) {
      result = result
          .where((c) => CarOrigin.of(c) == activeOrigin)
          .toList(growable: false);
    }

    final activeBrand = _brand;
    if (activeBrand != null) {
      result = result
          .where((c) => c.brand == activeBrand)
          .toList(growable: false);
    }

    final active = _filter;
    if (active != null) {
      result = switch (active) {
        // The catalog has no release-date field, so "newest" is approximated by
        // the models whose market status marks them as recent listings. This is
        // the only recency signal the source data carries.
        CatalogFilter.newest =>
          result.where((c) => _isRecent(c)).toList(growable: false),
        CatalogFilter.favorites => result
            .where((c) => prefs.isFavoriteCar(c.id))
            .toList(growable: false),
        CatalogFilter.electric =>
          result.where((c) => c.fuel == Fuel.electric).toList(growable: false),
        CatalogFilter.hybrid =>
          result.where((c) => c.fuel == Fuel.hybrid).toList(growable: false),
        CatalogFilter.petrol =>
          result.where((c) => c.fuel == Fuel.petrol).toList(growable: false),
        CatalogFilter.suv =>
          result.where((c) => c.body == BodyType.suv).toList(growable: false),
        CatalogFilter.sedan =>
          result.where((c) => c.body == BodyType.sedan).toList(growable: false),
        CatalogFilter.crossover =>
          result
              .where((c) => c.body == BodyType.crossover)
              .toList(growable: false),
        CatalogFilter.hatchback =>
          result
              .where((c) => c.body == BodyType.hatchback)
              .toList(growable: false),
        CatalogFilter.pickup =>
          result
              .where((c) => c.body == BodyType.pickup)
              .toList(growable: false),
        CatalogFilter.van =>
          result.where((c) => c.body == BodyType.van).toList(growable: false),
        CatalogFilter.other =>
          result.where((c) => c.body == BodyType.other).toList(growable: false),
      };
    }

    result = CarRepository.search(result, _query);

    final sorted = [...result];
    switch (_sort) {
      case CatalogSort.popularity:
        sorted.sort((a, b) {
          final byPopularity = _popularityScore(
            b,
          ).compareTo(_popularityScore(a));
          return byPopularity != 0 ? byPopularity : a.name.compareTo(b.name);
        });
      case CatalogSort.name:
        sorted.sort((a, b) => a.name.compareTo(b.name));
      case CatalogSort.brand:
        sorted.sort((a, b) {
          final byBrand = a.brand.compareTo(b.brand);
          return byBrand != 0 ? byBrand : a.name.compareTo(b.name);
        });
    }

    _visible = List.unmodifiable(sorted);
    notifyListeners();
  }

  /// Re-runs filtering after the favorites set changed underneath the
  /// controller. Cheap when the saved view is not shown.
  void refreshFavorites() => _apply();

  /// Heuristic: the source marks newly-listed models with phrases mentioning
  /// "جدید" (new) or "در حال عرضه" (currently being offered).
  static bool _isRecent(Car car) {
    final s = car.statusRaw;
    return s.contains('جدید') || s.contains('در حال عرضه');
  }

  /// Estimates how common a model is in the Iranian market from the
  /// descriptive signals already present in the catalog.
  ///
  /// This intentionally ranks market presence, not fuel economy: the catalog
  /// has no reliable litres-per-100-km value to sort by yet. The strongest
  /// phrase wins so a description containing several weaker phrases does not
  /// accidentally outrank an explicitly high-volume model.
  static int _popularityScore(Car car) {
    final text = '${car.statusRaw} ${car.description}';
    const signals = <String, int>{
      'پرتعدادترین': 100,
      'پرتیراژ': 95,
      'پرفروش': 90,
      'پرشمارترین': 90,
      'حضور بسیار زیاد': 88,
      'بسیار رایج': 85,
      'بسیار شناخته‌شده': 82,
      'بسیار شناخته شده': 82,
      'حضور گسترده': 80,
      'رایج': 70,
      'فراوان': 68,
      'حضور پررنگ': 66,
      'شناخته‌شده': 64,
      'شناخته شده': 64,
      'محبوب': 62,
      'بازار کارکرده فعال': 58,
    };

    var score = 0;
    for (final entry in signals.entries) {
      if (text.contains(entry.key) && entry.value > score) {
        score = entry.value;
      }
    }

    // Keep the familiar Pride family together near the top. This is useful
    // for the Iranian tab because the variants often have different status
    // wording even though they represent the same high-volume family.
    if (car.id.startsWith('Saipa_Pride_')) score += 40;
    return score;
  }
}
