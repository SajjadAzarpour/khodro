import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'brand_fa.dart';

/// How a model reaches the Iranian market.
enum Market {
  domestic('داخلی', 'ساخت یا مونتاژ داخل'),
  imported('وارداتی', 'ورود از طریق واردات'),
  both('داخلی و وارداتی', 'هم ساخت داخل و هم واردات'),
  discontinued('تولید متوقف', 'دیگر تولید نمی‌شود'),
  other('فهرست بازار', 'حضور در فهرست بازار ایران');

  const Market(this.label, this.description);

  final String label;
  final String description;

  static Market fromKey(String key) => Market.values.firstWhere(
    (m) => m.name == key,
    orElse: () => Market.other,
  );
}

/// Coarse body shape used for filtering.
enum BodyType {
  sedan('سدان'),
  crossover('کراس‌اوور'),
  suv('شاسی‌بلند'),
  hatchback('هاچ‌بک'),
  pickup('پیکاپ'),
  van('وانت و ون'),
  other('سایر');

  const BodyType(this.label);

  final String label;

  static BodyType fromKey(String key) => BodyType.values.firstWhere(
    (b) => b.name == key,
    orElse: () => BodyType.other,
  );
}

/// Primary energy source.
enum Fuel {
  petrol('بنزینی'),
  hybrid('هیبریدی'),
  electric('برقی');

  const Fuel(this.label);

  final String label;

  static Fuel fromKey(String key) =>
      Fuel.values.firstWhere((f) => f.name == key, orElse: () => Fuel.petrol);
}

/// A single car model parsed from `assets/data/cars.json`.
class Car {
  const Car({
    required this.id,
    required this.name,
    required this.brand,
    required this.brandRaw,
    required this.body,
    required this.bodyRaw,
    required this.market,
    required this.statusRaw,
    required this.fuel,
    required this.description,
    required this.note,
    required this.sources,
    required this.image,
  });

  final String id;

  /// Display name, e.g. "ایران‌خودرو تارا".
  final String name;

  /// Canonical brand used for grouping, e.g. "Iran Khodro".
  final String brand;

  /// Brand for display, in Persian ("Iran Khodro" -> "ایران‌خودرو"). The
  /// grouping key [brand] stays Latin; see models/brand_fa.dart.
  String get brandFaName => brandFa(brand);

  /// Brand provenance text for display, in Persian: the raw source string
  /// with any Latin brand tokens translated ("KMC؛ کرمان‌موتور" ->
  /// "کی‌ام‌سی؛ کرمان‌موتور").
  String get brandRawFaName {
    final raw = brandRaw.isNotEmpty ? brandRaw : brand;
    return brandFaRaw(raw);
  }

  /// Original brand text from the source file.
  final String brandRaw;

  final BodyType body;

  /// Original body-class text, e.g. "سدان خانوادگی کلاس C".
  final String bodyRaw;

  final Market market;

  /// Original market-status sentence.
  final String statusRaw;

  final Fuel fuel;

  final String description;
  final String note;
  final List<String> sources;

  /// Asset path of the card image, or null when the catalog has no photo.
  final String? image;

  factory Car.fromJson(Map<String, dynamic> json) {
    return Car(
      id: json['id'] as String,
      name: json['name'] as String,
      brand: json['brand'] as String,
      brandRaw: (json['brandRaw'] as String?) ?? '',
      body: BodyType.fromKey(json['body'] as String),
      bodyRaw: (json['bodyRaw'] as String?) ?? '',
      market: Market.fromKey(json['market'] as String),
      statusRaw: (json['statusRaw'] as String?) ?? '',
      fuel: Fuel.fromKey(json['fuel'] as String),
      description: (json['description'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      sources: ((json['sources'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      image: json['image'] as String?,
    );
  }
}

/// Loads the bundled catalog once and exposes derived groupings.
///
/// The dataset is small (197 records) and fully static, so everything is held
/// in memory after the first read; no pagination or lazy loading is needed.
class CarRepository {
  CarRepository._(this.cars);

  final List<Car> cars;

  static CarRepository? _instance;

  static Future<CarRepository> load({AssetBundle? bundle}) async {
    if (_instance != null) return _instance!;

    final raw = await (bundle ?? rootBundle).loadString(
      'assets/data/cars.json',
    );
    final decoded = jsonDecode(raw) as List<dynamic>;
    final cars = decoded
        .map((e) => Car.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);

    return _instance = CarRepository._(cars);
  }

  /// Builds a repository directly from an in-memory list. Used by tests so
  /// they can exercise filters and search without loading the bundled asset.
  CarRepository.forTesting(List<Car> cars) : this._(cars);

  /// Test seam — lets widget tests inject a fixed catalog.
  static void overrideInstance(List<Car> cars) =>
      _instance = CarRepository._(cars);

  /// Brands ordered by how many models they have, then alphabetically.
  List<BrandGroup> brands() {
    final counts = <String, int>{};
    for (final car in cars) {
      counts[car.brand] = (counts[car.brand] ?? 0) + 1;
    }
    final groups =
        counts.entries
            .map((e) => BrandGroup(name: e.key, count: e.value))
            .toList()
          ..sort((a, b) {
            final byCount = b.count.compareTo(a.count);
            return byCount != 0 ? byCount : a.name.compareTo(b.name);
          });
    return groups;
  }

  /// Brands ordered by model count, for display in Persian. [name] stays the
  /// canonical Latin key for selection; [label] is the translated form.
  List<BrandGroup> brandsFa() {
    return [
      for (final g in brands())
        BrandGroup(name: g.name, count: g.count, label: brandFa(g.name)),
    ];
  }

  /// All models of one brand.
  List<Car> byBrand(String brand) =>
      cars.where((c) => c.brand == brand).toList(growable: false);

  /// Case-, digit- and Persian-spelling-insensitive search across name, brand
  /// and body class.
  ///
  /// Catalog text often contains ZWNJ characters (for example
  /// `ایران‌خودرو`) while a user types a normal space. Arabic/Persian digit
  /// variants and Arabic spellings of ی/ک are similarly common, so comparing
  /// the raw strings makes valid searches look like misses.
  static List<Car> search(List<Car> source, String query) {
    final q = _foldSearch(query);
    if (q.isEmpty) return source;

    bool hit(String? value) => value != null && _foldSearch(value).contains(q);

    return source
        .where(
          (c) =>
              hit(c.name) ||
              hit(c.brand) ||
              hit(c.brandRaw) ||
              hit(c.brandFaName) ||
              hit(c.brandRawFaName) ||
              hit(c.bodyRaw) ||
              hit(c.description),
        )
        .toList(growable: false);
  }

  static String _foldSearch(String value) {
    final buffer = StringBuffer();
    for (final rune in value.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      final faDigit = '۰۱۲۳۴۵۶۷۸۹'.indexOf(ch);
      final arabicDigit = '٠١٢٣٤٥٦٧٨٩'.indexOf(ch);
      if (faDigit >= 0) {
        buffer.write(faDigit);
      } else if (arabicDigit >= 0) {
        buffer.write(arabicDigit);
      } else {
        buffer.write(ch);
      }
    }

    return buffer
        .toString()
        .replaceAll('ي', 'ی')
        .replaceAll('ى', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('ۀ', 'ه')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
        // Treat ZWNJ and all whitespace alike, while preserving word
        // boundaries so a search for two words remains readable and precise.
        .replaceAll('\u200c', ' ')
        .replaceAll('\u200e', '')
        .replaceAll('\u200f', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

/// A brand plus how many models it covers.
///
/// [name] is the canonical Latin key used for selection/filtering; [label] is
/// what the UI shows. They are identical unless the picker asked for the
/// Persian variant — see [CarRepository.brandsFa].
class BrandGroup {
  const BrandGroup({required this.name, required this.count, String? label})
    : label = label ?? name;

  final String name;
  final String label;
  final int count;
}
