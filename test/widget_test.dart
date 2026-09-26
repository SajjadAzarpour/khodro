import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/models/origin.dart';
import 'package:khodro/models/price.dart';
import 'package:khodro/models/price_format.dart';
import 'package:khodro/models/price_repository.dart';
import 'package:khodro/services/price_source_registry.dart';
import 'package:khodro/services/price_sources.dart';
import 'package:khodro/state/catalog_controller.dart';

/// Asserts a list is in ascending `toString()` order.
Matcher get isSorted => predicate<List<Object?>>((list) {
  for (var i = 1; i < list.length; i++) {
    if (list[i - 1].toString().compareTo(list[i].toString()) > 0) {
      return false;
    }
  }
  return true;
}, 'list is sorted ascending');

/// A small fixture covering every filter/sort path without depending on the
/// real 197-record asset, so the tests stay fast and stable if the catalog
/// content is regenerated.
const _fixture = '''
[
  {
    "id": "Toyota_Corolla",
    "name": "تویوتا کرولا",
    "brand": "Toyota",
    "brandRaw": "تویوتا",
    "body": "sedan",
    "bodyRaw": "سدان کامپکت",
    "market": "imported",
    "statusRaw": "وارداتی جدید و حاضر در بازار خودرو",
    "fuel": "petrol",
    "description": "سدان خانوادگی تویوتا.",
    "note": "موتور بر اساس مدل سال تغییر می‌کند.",
    "sources": ["https://example.com/corolla"],
    "image": null
  },
  {
    "id": "BYD_Song_Plus",
    "name": "بی‌وای‌دی سانگ پلاس",
    "brand": "BYD",
    "brandRaw": "BYD",
    "body": "crossover",
    "bodyRaw": "کراس‌اوور کامپکت تمام‌برقی",
    "market": "imported",
    "statusRaw": "در فهرست خودروهای وارداتی برقی بازار ایران قرار دارد.",
    "fuel": "electric",
    "description": "کراس‌اوور برقی.",
    "note": "",
    "sources": [],
    "image": null
  },
  {
    "id": "Iran_Khodro_Tara",
    "name": "ایران‌خودرو تارا",
    "brand": "Iran Khodro",
    "brandRaw": "ایران‌خودرو",
    "body": "sedan",
    "bodyRaw": "سدان خانوادگی کلاس C",
    "market": "domestic",
    "statusRaw": "تولید و عرضه داخلی",
    "fuel": "petrol",
    "description": "سدان داخلی.",
    "note": "",
    "sources": [],
    "image": null
  },
  {
    "id": "Tank_300",
    "name": "تانک ۳۰۰",
    "brand": "Tank",
    "brandRaw": "Tank؛ گروه Great Wall Motor",
    "body": "suv",
    "bodyRaw": "شاسی‌بلند متوسط آفرودی",
    "market": "imported",
    "statusRaw": "در فهرست مدل‌های جدید بازار ایران دیده می‌شود.",
    "fuel": "petrol",
    "description": "شاسی‌بلند آفرودی.",
    "note": "",
    "sources": [],
    "image": null
  },
  {
    "id": "Saipa_Pride",
    "name": "سایپا پراید",
    "brand": "Saipa",
    "brandRaw": "سایپا",
    "body": "sedan",
    "bodyRaw": "سدان شهری کوچک",
    "market": "discontinued",
    "statusRaw": "تولید متوقف‌شده، اما بسیار رایج در بازار کارکرده",
    "fuel": "petrol",
    "description": "سدان قدیمی سایپا.",
    "note": "",
    "sources": [],
    "image": null
  }
]
''';

List<Car> _parseFixture() {
  final decoded = jsonDecode(_fixture) as List<dynamic>;
  return decoded
      .map((e) => Car.fromJson(e as Map<String, dynamic>))
      .toList(growable: false);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Car.fromJson', () {
    test('maps enum keys and keeps raw text', () {
      final car = _parseFixture().firstWhere((c) => c.id == 'BYD_Song_Plus');

      expect(car.brand, 'BYD');
      expect(car.body, BodyType.crossover);
      expect(car.fuel, Fuel.electric);
      expect(car.market, Market.imported);
      expect(car.bodyRaw, 'کراس‌اوور کامپکت تمام‌برقی');
    });

    test('defaults gracefully when optional fields are missing', () {
      final car = Car.fromJson({
        'id': 'X',
        'name': 'تست',
        'brand': 'Test',
        'body': 'sedan',
        'market': 'other',
        'fuel': 'petrol',
      });

      expect(car.brandRaw, '');
      expect(car.description, '');
      expect(car.sources, isEmpty);
      expect(car.image, isNull);
      expect(car.body, BodyType.sedan);
    });

    test('unknown enum keys fall back instead of throwing', () {
      final car = Car.fromJson({
        'id': 'X',
        'name': 'تست',
        'brand': 'Test',
        'body': 'spaceship',
        'market': 'unknown',
        'fuel': 'diesel',
      });

      expect(car.body, BodyType.other);
      expect(car.market, Market.other);
      expect(car.fuel, Fuel.petrol);
    });
  });

  group('CarRepository', () {
    test('search matches name, brand and body class', () {
      final repo = CarRepository.forTesting(_parseFixture());

      expect(CarRepository.search(repo.cars, 'کرولا').length, 1);
      expect(CarRepository.search(repo.cars, 'Toyota').length, 1);
      expect(CarRepository.search(repo.cars, 'شاسی‌بلند').length, 1);
      // Empty query is a pass-through, not an empty result.
      expect(CarRepository.search(repo.cars, '   ').length, repo.cars.length);
    });

    test('search folds ZWNJ, Arabic letters and digit variants', () {
      final repo = CarRepository.forTesting(_parseFixture());

      expect(
        CarRepository.search(repo.cars, 'ایران خودرو تارا').single.id,
        'Iran_Khodro_Tara',
      );
      expect(
        CarRepository.search(repo.cars, 'بي واي دي').single.id,
        'BYD_Song_Plus',
      );

      final peugeot = Car.fromJson({
        'id': 'Peugeot_207',
        'name': 'پژو ۲۰۷',
        'brand': 'Peugeot',
        'body': 'hatchback',
        'market': 'domestic',
        'fuel': 'petrol',
      });
      expect(CarRepository.search([peugeot], 'پژو 207'), hasLength(1));
    });

    test('brands are grouped and ordered by model count', () {
      final repo = CarRepository.forTesting(_parseFixture());
      final brands = repo.brands();

      expect(brands.length, 5);
      // Every brand here has one model, so ordering is alphabetical.
      expect(brands.map((b) => b.name).toList(), isSorted);
    });

    test('brandsFa keeps the Latin key but exposes a Persian label', () {
      final repo = CarRepository.forTesting(_parseFixture());
      final byKey = {for (final b in repo.brandsFa()) b.name: b};

      expect(byKey['Toyota']!.label, 'تویوتا');
      expect(byKey['BYD']!.label, 'بی‌وای‌دی');
      expect(byKey['Tank']!.label, 'تانک');
      expect(byKey['Iran Khodro']!.label, 'ایران‌خودرو');
      // Raw brand strings keep their Persian prose, with Latin brand tokens
      // translated — "Tank؛ گروه Great Wall Motor" -> "تانک؛ گروه گریت‌وال".
      expect(
        repo.cars.firstWhere((c) => c.id == 'Tank_300').brandRawFaName,
        'تانک؛ گروه گریت‌وال',
      );
    });

    test('byBrand returns only that brand', () {
      final repo = CarRepository.forTesting(_parseFixture());
      expect(repo.byBrand('BYD').single.id, 'BYD_Song_Plus');
      expect(repo.byBrand('Missing'), isEmpty);
    });
  });

  group('CatalogController', () {
    CatalogController build() =>
        CatalogController(CarRepository.forTesting(_parseFixture()));

    test('shows everything by default', () {
      final c = build();
      expect(c.visible.length, 5);
      expect(c.headline, 'همه خودروها');
      expect(c.isFiltered, isFalse);
    });

    test('the saved shortcut leads the chips, sedan the body chips', () {
      // The saved-shortlist chip leads so a returning user never scrolls for
      // it; the sedan chip still leads the body categories.
      expect(CatalogFilter.values.first, CatalogFilter.favorites);
      expect(CatalogFilter.favorites.label, 'ذخیره‌شده‌ها');
      expect(CatalogFilter.values[1], CatalogFilter.sedan);
      expect(CatalogFilter.sedan.label, 'سدان');
    });

    test('defaults to market-popularity order', () {
      final c = build();

      expect(c.sort, CatalogSort.popularity);
      expect(c.visible.first.id, 'Saipa_Pride');
    });

    test('electric filter narrows to EVs only', () {
      final c = build()..selectFilter(CatalogFilter.electric);
      expect(c.visible.single.id, 'BYD_Song_Plus');
      expect(c.headline, 'برقی');
      expect(c.isFiltered, isTrue);
    });

    test('suv and sedan filters use the coarse body category', () {
      expect(
        (build()..selectFilter(CatalogFilter.suv)).visible.single.id,
        'Tank_300',
      );
      expect((build()..selectFilter(CatalogFilter.sedan)).visible.length, 3);
    });

    test('re-tapping the active chip clears the filter', () {
      final c = build()..selectFilter(CatalogFilter.suv);
      expect(c.visible.length, 1);

      c.selectFilter(CatalogFilter.suv);
      expect(c.filter, isNull);
      expect(c.visible.length, 5);
    });

    test('newest filter keeps only recently-listed models', () {
      final c = build()..selectFilter(CatalogFilter.newest);

      // Two fixture cars carry a recency marker: the Corolla ("وارداتی جدید")
      // and the Tank 300 ("مدل‌های جدید"). The two without one are excluded.
      final ids = c.visible.map((e) => e.id).toSet();
      expect(ids, {'Toyota_Corolla', 'Tank_300'});
    });

    test('search composes with an active filter', () {
      final c = build()
        ..selectFilter(CatalogFilter.sedan)
        ..search('تارا');

      expect(c.visible.single.id, 'Iran_Khodro_Tara');
      expect(c.headline, 'نتایج جست‌وجو');
    });

    test('query with no matches yields an empty list, not all cars', () {
      final c = build()..search('پورشه');
      expect(c.visible, isEmpty);
      expect(c.isFiltered, isTrue);
    });

    test('brand selection narrows the list and shows in the headline', () {
      final c = build()..selectBrand('Toyota');
      expect(c.visible.single.id, 'Toyota_Corolla');
      // The headline is the Persian display form, not the Latin key.
      expect(c.headline, 'تویوتا');
      expect(c.isFiltered, isTrue);
    });

    test('brand and body filter compose', () {
      final c = build()
        ..selectBrand('Toyota')
        ..selectFilter(CatalogFilter.sedan);
      expect(c.visible.single.id, 'Toyota_Corolla');

      // Switching to a body type Toyota has no model for empties the list
      // rather than silently dropping the brand filter.
      c.selectFilter(CatalogFilter.suv);
      expect(c.visible, isEmpty);
    });

    test('clearAll resets brand as well', () {
      final c = build()..selectBrand('BYD');
      expect(c.visible.length, 1);

      c.clearAll();
      expect(c.brand, isNull);
      expect(c.visible.length, 5);
    });

    test('clearAll restores the full list', () {
      final c = build()
        ..selectFilter(CatalogFilter.electric)
        ..search('سانگ');
      expect(c.visible.length, 1);

      c.clearAll();
      expect(c.filter, isNull);
      expect(c.query, isEmpty);
      expect(c.visible.length, 5);
    });

    test('sorting by brand groups same-brand models together', () {
      final c = build()..setSort(CatalogSort.brand);
      final brands = c.visible.map((e) => e.brand).toList();
      expect(brands, isSorted);
    });

    test('notifies listeners on every state change', () {
      final c = build();
      var notifications = 0;
      c.addListener(() => notifications++);

      c.selectFilter(CatalogFilter.suv);
      c.search('تویوتا');
      c.setSort(CatalogSort.brand);
      c.selectOrigin(CarOrigin.iranian);
      c.clearAll();

      expect(notifications, 5);
    });
  });

  // These two are plain `test`, not `testWidgets`: `testWidgets` drives a
  // widget tree and never settles when the body only awaits a Future, which
  // makes the runner hang after the last assertion instead of exiting.
  test('app boots and renders the real bundled catalog', () async {
    // Exercise the actual asset so a malformed cars.json fails the build,
    // not just the fixture-based tests.
    final repo = await CarRepository.load();
    expect(repo.cars, isNotEmpty);
    expect(repo.cars.length, greaterThan(150));
    expect(
      repo.cars.any((c) => c.image != null),
      isTrue,
      reason: 'at least some models should have a card image',
    );
  });

  test(
    'bundled Iranian catalog starts with the highest-volume family',
    () async {
      final repo = await CarRepository.load();
      final controller = CatalogController(repo)
        ..selectOrigin(CarOrigin.iranian);

      expect(controller.sort, CatalogSort.popularity);
      expect(controller.visible, isNotEmpty);
      expect(controller.visible.first.id, 'Saipa_Pride_131');
    },
  );

  test(
    'every category filter returns only matching real catalog records',
    () async {
      final repository = await CarRepository.load();

      for (final filter in CatalogFilter.values) {
        if (filter == CatalogFilter.favorites) {
          // Favorites is per-user state, not catalog data: with a fresh
          // session nothing is saved, so an empty view is the correct result.
          // Covered in user_features_test.dart.
          continue;
        }
        final controller = CatalogController(repository)..selectFilter(filter);
        expect(
          controller.visible,
          isNotEmpty,
          reason: '${filter.name} should have catalog entries',
        );

        for (final car in controller.visible) {
          final matches = switch (filter) {
            CatalogFilter.sedan => car.body == BodyType.sedan,
            CatalogFilter.crossover => car.body == BodyType.crossover,
            CatalogFilter.suv => car.body == BodyType.suv,
            CatalogFilter.hatchback => car.body == BodyType.hatchback,
            CatalogFilter.pickup => car.body == BodyType.pickup,
            CatalogFilter.van => car.body == BodyType.van,
            CatalogFilter.other => car.body == BodyType.other,
            CatalogFilter.electric => car.fuel == Fuel.electric,
            CatalogFilter.hybrid => car.fuel == Fuel.hybrid,
            CatalogFilter.petrol => car.fuel == Fuel.petrol,
            CatalogFilter.newest =>
              car.statusRaw.contains('جدید') ||
                  car.statusRaw.contains('در حال عرضه'),
            // Unreachable: favorites is skipped above (user state, not
            // catalog data) but the switch expression must still exhaust.
            CatalogFilter.favorites => true,
          };
          expect(matches, isTrue, reason: '${car.id} in ${filter.name}');
        }
      }
    },
  );

  test('rootBundle serves cars.json', () async {
    final raw = await rootBundle.loadString('assets/data/cars.json');
    final decoded = jsonDecode(raw) as List<dynamic>;
    expect(decoded, isNotEmpty);

    // Every entry must carry the fields the UI dereferences.
    for (final entry in decoded) {
      final map = entry as Map<String, dynamic>;
      expect(map['id'], isA<String>());
      expect(map['name'], isA<String>());
      expect(map['brand'], isA<String>());
      expect(map['body'], isA<String>());
      expect(map['fuel'], isA<String>());
      expect(map['market'], isA<String>());
    }
  });

  group('CarOrigin', () {
    test('locally produced and locally developed cars count as Iranian', () {
      final cars = _parseFixture();
      Car byId(String id) => cars.firstWhere((c) => c.id == id);

      expect(CarOrigin.of(byId('Iran_Khodro_Tara')), CarOrigin.iranian);
      expect(CarOrigin.of(byId('Toyota_Corolla')), CarOrigin.foreign);
    });

    test('a discontinued car built here stays Iranian', () {
      // The PriDE's status says "تولید متوقف‌شده" (production stopped), not
      // "imported", so it belongs on the Iranian side despite being retired.
      final pride = _parseFixture().firstWhere((c) => c.id == 'Saipa_Pride');
      expect(CarOrigin.of(pride), CarOrigin.iranian);
    });

    test('a discontinued import lands on the foreign side', () {
      final car = _parseFixture().firstWhere((c) => c.id == 'Toyota_Corolla');
      final retiredImport = Car.fromJson({
        'id': 'Retired_Import',
        'name': 'وارداتی قدیمی',
        'brand': 'OldBrand',
        'body': 'sedan',
        'market': 'discontinued',
        'fuel': 'petrol',
        'statusRaw': 'وارداتی قدیمی، دیگر عرضه نمی‌شود',
      });
      expect(CarOrigin.of(retiredImport), CarOrigin.foreign);
      // Guard against the fixture drifting away from what we asserted above.
      expect(CarOrigin.of(car), CarOrigin.foreign);
    });
  });

  group('origin filtering', () {
    CatalogController build() =>
        CatalogController(CarRepository.forTesting(_parseFixture()));

    test('iranian tab keeps only Iranian models', () {
      final c = build()..selectOrigin(CarOrigin.iranian);
      final ids = c.visible.map((e) => e.id).toSet();
      expect(ids, {'Iran_Khodro_Tara', 'Saipa_Pride'});
      expect(c.headline, 'ایرانی');
      expect(c.isFiltered, isTrue);
    });

    test('foreign tab keeps only foreign models', () {
      final c = build()..selectOrigin(CarOrigin.foreign);
      final ids = c.visible.map((e) => e.id).toSet();
      expect(ids, {'Toyota_Corolla', 'BYD_Song_Plus', 'Tank_300'});
      expect(c.headline, 'خارجی');
    });

    test('origin counts cover the whole catalog', () {
      final c = build();
      expect(c.originCounts[CarOrigin.iranian], 2);
      expect(c.originCounts[CarOrigin.foreign], 3);
    });

    test('re-selecting the active origin clears it', () {
      final c = build()..selectOrigin(CarOrigin.iranian);
      expect(c.visible.length, 2);

      c.selectOrigin(CarOrigin.iranian);
      expect(c.origin, isNull);
      expect(c.visible.length, 5);
    });

    test('origin composes with a body filter', () {
      final c = build()
        ..selectOrigin(CarOrigin.foreign)
        ..selectFilter(CatalogFilter.suv);
      expect(c.visible.single.id, 'Tank_300');
    });

    test('clearAll resets the origin tab too', () {
      final c = build()..selectOrigin(CarOrigin.iranian);
      c.clearAll();
      expect(c.origin, isNull);
      expect(c.visible.length, 5);
    });
  });

  group('PriceFormat', () {
    test('compacts تومان into میلیارد and میلیون', () {
      expect(PriceFormat.compact(2_500_000_000), '۲٫۵ میلیارد تومان');
      expect(PriceFormat.compact(1_000_000_000), '۱ میلیارد تومان');
      expect(PriceFormat.compact(450_000_000), '۴۵۰ میلیون تومان');
      expect(PriceFormat.compact(2_000_000), '۲ میلیون تومان');
    });

    test('groups digits with the Persian thousands separator', () {
      expect(PriceFormat.group(1250000000), '۱٬۲۵۰٬۰۰۰٬۰۰۰');
      expect(PriceFormat.group(999), '۹۹۹');
      expect(PriceFormat.group(1000), '۱٬۰۰۰');
    });

    test('exact keeps the full figure with the unit', () {
      expect(PriceFormat.exact(3800000000), '۳٬۸۰۰٬۰۰۰٬۰۰۰ تومان');
      expect(PriceFormat.exact(0), '—');
    });

    test('age renders a relative label', () {
      final now = DateTime(2026, 9, 13, 12);
      expect(
        PriceFormat.age(now.subtract(const Duration(seconds: 30)), now: now),
        'همین حالا',
      );
      expect(
        PriceFormat.age(now.subtract(const Duration(hours: 3)), now: now),
        '۳ ساعت پیش',
      );
      expect(
        PriceFormat.age(now.subtract(const Duration(days: 2)), now: now),
        '۲ روز پیش',
      );
      expect(PriceFormat.age(null), 'نامشخص');
      expect(
        PriceFormat.age(now.add(const Duration(hours: 1)), now: now),
        'زمان نامعتبر',
      );
    });
  });

  group('PriceReport', () {
    PriceReport build(List<Map<String, dynamic>> quotes) =>
        PriceReport.fromJson({'quotes': quotes});

    Map<String, dynamic> quote(int toman, {String kind = 'used'}) => {
      'sourceName': 'کار.آی‌آر',
      'sourceUrl': 'https://car.ir/prices',
      'toman': toman,
      'modelLabel': 'مدل',
      'kind': kind,
    };

    test('sorts quotes cheapest first and reports spread', () {
      final r = build([
        quote(3000000000),
        quote(1000000000),
        quote(2000000000),
      ]);

      expect(r.quotes.map((q) => q.toman).toList(), [
        1000000000,
        2000000000,
        3000000000,
      ]);
      expect(r.lowest, 1000000000);
      expect(r.highest, 3000000000);
      expect(r.median, 2000000000);
      expect(r.count, 3);
    });

    test('median of an even set averages the middle pair', () {
      final r = build([quote(1000000000), quote(2000000000)]);
      expect(r.median, 1500000000);
    });

    test('installment quotes stay visible but out of the price band', () {
      // A 450M down-payment on a 4B car must not drag "شروع از" down to 450M.
      final r = build([
        quote(800000000, kind: 'installment'),
        quote(2000000000),
        quote(3000000000),
      ]);

      expect(r.count, 3); // all three rows still listed
      expect(r.pricedCount, 2); // but only real prices enter the band
      expect(r.lowest, 2000000000);
      expect(r.highest, 3000000000);
    });

    test('drops non-positive quotes', () {
      final r = build([quote(0), quote(1500000000)]);
      expect(r.count, 1);
    });

    test('an empty report is empty, not an error', () {
      const r = PriceReport.empty();
      expect(r.isEmpty, isTrue);
      expect(r.lowest, isNull);
      expect(r.median, isNull);
    });

    test('parses string amounts and Persian digits', () {
      final r = build([
        {
          'sourceName': 'باما',
          'sourceUrl': 'https://bama.ir',
          'toman': '۱٬۲۵۰٬۰۰۰٬۰۰۰',
          'kind': 'newCar',
        },
      ]);
      expect(r.lowest, 1250000000);
      expect(r.quotes.single.kind, PriceKind.newCar);
    });

    test('unknown kind falls back rather than throwing', () {
      final r = build([quote(1000000, kind: 'barter')]);
      expect(r.quotes.single.kind, PriceKind.unknown);
    });

    test('ignores malformed quote rows without dropping valid prices', () {
      final r = PriceReport.fromJson({
        'quotes': [
          'not a map',
          {'toman': 1500000000, 'sourceName': 'باما'},
          {'toman': 'not a number', 'sourceName': 42},
        ],
      });

      expect(r.quotes.map((q) => q.toman), [1500000000]);
    });

    test('startingFrom prefers the cheapest new-car quote', () {
      final r = build([
        quote(1800000000, kind: 'used'),
        quote(2500000000, kind: 'newCar'),
        quote(2600000000, kind: 'newCar'),
      ]);
      expect(r.startingFrom, 2500000000);
      expect(r.startingFromLabel, 'قیمت خودرو صفر');
    });

    test('without new-car quotes, startingFrom averages the used band', () {
      // A single cheap used ad must not hijack the headline; the average of
      // the used market is the honest proxy.
      final r = build([
        quote(900000000, kind: 'used'),
        quote(1500000000, kind: 'used'),
        quote(1200000000, kind: 'used'),
      ]);
      expect(r.startingFrom, 1200000000);
      expect(r.startingFromLabel, 'میانگین قیمت کارکرده');
    });

    test('installment-only reports average their down-payments', () {
      final r = build([
        quote(400000000, kind: 'installment'),
        quote(800000000, kind: 'installment'),
      ]);
      expect(r.startingFrom, 600000000);
      expect(r.startingFromLabel, 'میانگین پیش‌پرداخت قسطی');
    });

    test('new-car beats used even when used is cheaper', () {
      final r = build([
        quote(700000000, kind: 'used'),
        quote(2400000000, kind: 'newCar'),
      ]);
      expect(r.startingFrom, 2400000000);
    });

    test('startingFrom falls back to the band min for unlabeled kinds', () {
      final r = build([quote(1300000000, kind: 'unknown')]);
      expect(r.startingFrom, 1300000000);
      expect(r.startingFromLabel, 'کف قیمت بازار');
    });

    test('newCarRange and usedRange split the market by price kind', () {
      final r = build([
        quote(2500000000, kind: 'newCar'),
        quote(3100000000, kind: 'newCar'),
        quote(900000000, kind: 'used'),
        quote(1400000000, kind: 'used'),
        quote(700000000, kind: 'installment'),
      ]);
      expect(r.newCarRange, (2500000000, 3100000000));
      expect(r.usedRange, (900000000, 1400000000));
      expect(r.installmentCount, 1);
    });

    test('bands are null when that price kind has no quote', () {
      final r = build([quote(1500000000, kind: 'used')]);
      expect(r.newCarRange, isNull);
      expect(r.usedRange, isNotNull);
      expect(r.installmentCount, 0);
    });

    test('a single quote forms a one-point band', () {
      final r = build([quote(2000000000, kind: 'newCar')]);
      expect(r.newCarRange, (2000000000, 2000000000));
    });
  });

  group('PriceRepository', () {
    PriceRepository build() => PriceRepository.fromJson({
      'generatedAt': '2026-09-12T22:00:00Z',
      'sources': ['کار.آی‌آر'],
      'cars': {
        'Iran_Khodro_Tara': {
          'quotes': [
            {
              'sourceName': 'کار.آی‌آر',
              'sourceUrl': 'https://car.ir/prices/iran-khodro',
              'toman': 2470000000,
              'modelLabel': 'ایران خودرو تارا اتوماتیک',
              'kind': 'newCar',
            },
          ],
        },
      },
    });

    test('resolves a report by catalog id', () {
      final car = _parseFixture().firstWhere((c) => c.id == 'Iran_Khodro_Tara');
      final report = build().reportFor(car);

      expect(report.isEmpty, isFalse);
      expect(report.lowest, 2470000000);
    });

    test('an unmatched car yields an empty report', () {
      final car = _parseFixture().firstWhere((c) => c.id == 'Tank_300');
      expect(build().reportFor(car).isEmpty, isTrue);
    });

    test('folds punctuation and ZWNJ for the name fallback index', () {
      // "ایران‌خودرو تارا" and "ایران خودرو تارا" must fold identically.
      expect(
        PriceRepository.fold('ایران\u200cخودرو تارا'),
        PriceRepository.fold('ایران خودرو تارا'),
      );
      expect(PriceRepository.fold('Škoda-Karoq'), 'skodakaroq');
    });

    test('an empty repository is still usable', () {
      final repo = PriceRepository.empty();
      expect(repo.hasAny, isFalse);
      expect(repo.reportFor(_parseFixture().first).isEmpty, isTrue);
    });
  });

  test('rootBundle serves price_feed.json', () async {
    final raw = await rootBundle.loadString(PriceRepository.assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;

    expect(decoded['generatedAt'], isA<String>());
    expect(decoded['cars'], isA<Map>());

    // Every published quote must be a real, positive تومان figure with a
    // source link, since the sheet renders all three.
    final cars = decoded['cars'] as Map<String, dynamic>;
    for (final entry in cars.values) {
      final quotes = (entry as Map<String, dynamic>)['quotes'] as List<dynamic>;
      expect(quotes, isNotEmpty);
      expect(quotes.length, lessThanOrEqualTo(5));
      for (final q in quotes) {
        final quote = q as Map<String, dynamic>;
        expect(quote['toman'], isA<int>());
        expect(quote['toman'] as int, greaterThan(0));
        expect(quote['sourceUrl'], isA<String>());
        expect((quote['sourceUrl'] as String).startsWith('http'), isTrue);
      }
    }
  });

  // ---------------------------------------------------------------------------
  // Runtime crawl layer
  // ---------------------------------------------------------------------------

  group('parseIntLoose', () {
    test('translates Persian and Arabic-Indic digits', () {
      expect(parseIntLoose('۳۷'), 37);
      expect(parseIntLoose('٣٧'), 37);
      expect(parseIntLoose('1,250,000'), 1250000);
      expect(parseIntLoose('۱٬۲۵۰٬۰۰۰'), 1250000);
    });

    test('returns null rather than zero when there is no number', () {
      expect(parseIntLoose('--'), isNull);
      expect(parseIntLoose(''), isNull);
      expect(parseIntLoose(null), isNull);
    });
  });

  group('plausibleToman', () {
    test('accepts the real Iranian car range', () {
      expect(plausibleToman(300_000_000), isTrue); // used Pride
      expect(plausibleToman(3_500_000_000), isTrue); // new Tara
      expect(plausibleToman(30_000_000_000), isTrue); // imported luxury
    });

    test('rejects odometer readings, trim codes and phone numbers', () {
      expect(plausibleToman(17), isFalse);
      expect(plausibleToman(150_000), isFalse);
      expect(plausibleToman(0), isFalse);
      expect(plausibleToman(null), isFalse);
      expect(plausibleToman(999_999_999_999), isFalse);
    });
  });

  group('dig', () {
    test('walks nested maps and lists, returning null on a miss', () {
      final node = {
        'a': {
          'b': [
            {'c': 7},
          ],
        },
      };
      expect(dig(node, ['a', 'b', 0, 'c']), 7);
      expect(dig(node, ['a', 'missing']), isNull);
      expect(dig(node, ['a', 'b', 5]), isNull);
      expect(dig(null, ['a']), isNull);
    });
  });

  group('karnameh source', () {
    test('resolves a Persian model name to its slug', () {
      expect(
        karnamehSlugsFor('Iran Khodro', 'ایران‌خودرو', 'ایران‌خودرو تارا'),
        contains('Tara'),
      );
      expect(
        karnamehSlugsFor('Saipa', 'سایپا', 'سایپا کوییک'),
        contains('Quick'),
      );
    });

    test('prefers the model over the brand, which is the coarser rollup', () {
      final slugs = karnamehSlugsFor(
        'Iran Khodro',
        'ایران‌خودرو',
        'ایران‌خودرو تارا',
      );
      expect(slugs.first, 'Tara');
    });

    test('falls back to the brand when the model is not in the index', () {
      expect(karnamehSlugsFor('Kia', 'کیا', 'کیا سراتو'), contains('Kia'));
    });

    test('the lookup tolerates case, ZWNJ and spacing differences', () {
      // ری\u200cرا (with ZWNJ) vs ری را (with a space) must both resolve.
      expect(karnamehSlugsFor('', 'ری\u200cرا', ''), contains('Rira'));
      expect(karnamehSlugsFor('', 'ری را', ''), contains('Rira'));
    });

    test('an unknown brand yields no slug at all', () {
      expect(karnamehSlugsFor('Bogus', 'نامعلوم', 'نامعلوم'), isEmpty);
    });

    test('emits both valuation bands as تومان quotes', () {
      // Shape captured from a real /car-price/tara response.
      const body =
          '<script id="__NEXT_DATA__" type="application/json">'
          '{"props":{"pageProps":{"dehydratedState":{"queries":[{"queryKey":["getZeroPriceList"],'
          '"state":{"data":[{"brand_en":"Tara","brand_fa":"تارا","count":5,'
          '"average_60_percent_of_price":1341000000,'
          '"average_140_percent_of_price":3129000000}]}}]}}}}</script>';

      final source = runtimePriceSources.firstWhere((s) => s.id == 'karnameh');
      final quotes = source.parse(
        body,
        Uri.parse('https://www.karnameh.com/car-price/tara'),
        'tara',
      );

      expect(quotes, hasLength(2));
      expect(quotes.first.toman, 1341000000);
      expect(quotes.last.toman, 3129000000);
      expect(quotes.first.sourceName, 'کارنامه');
      // Both rows must be distinguishable, not collapsed as duplicates.
      expect(quotes.first.listingId, isNot(quotes.last.listingId));
    });

    test('a page with no valuation fields yields nothing', () {
      final source = runtimePriceSources.firstWhere((s) => s.id == 'karnameh');
      expect(
        source.parse(
          '<html>nothing here</html>',
          Uri.parse('https://www.karnameh.com/car-price/x'),
          'x',
        ),
        isEmpty,
      );
    });
  });

  group('bama source', () {
    test('resolves a brand to its Latin slug', () {
      expect(
        bamaSlugsFor('Iran Khodro', 'ایران‌خودرو', 'تارا'),
        contains('iran-khodro'),
      );
      expect(bamaSlugsFor('Peugeot', 'پژو', 'پژو ۲۰۷'), contains('peugeot'));
    });

    test('is a two-stage source', () {
      final source = runtimePriceSources.firstWhere((s) => s.id == 'bama');
      expect(source.isTwoStage, isTrue);
      expect(source.argKind, SourceArgKind.bamaSlug);
    });

    test('the listing stage yields no direct quotes, only links', () {
      final source = runtimePriceSources.firstWhere((s) => s.id == 'bama');
      final quotes = source.parse(
        '<a href="https://bama.ir/car/detail-abc-tara-v1p-1404">x</a>',
        Uri.parse('https://bama.ir/car/tara'),
        'tara',
      );
      expect(quotes, isEmpty);
    });

    test('the detail stage reads the schema.org offer in ريال', () {
      // Shape captured from a real bama ad page.
      const body =
          '<script type="application/ld+json">'
          '{"@type":["Product","Car"],"name":"تارا اتوماتیک V4 LX",'
          '"brand":{"@type":"Brand","name":"ایران خودرو"},'
          '"vehicleModelDate":"1404",'
          '"offers":{"@type":"Offer","price":"2980000000",'
          '"priceCurrency":"IRR","availability":"https://schema.org/InStock"}}'
          '</script>';

      final source = runtimePriceSources.firstWhere((s) => s.id == 'bama');
      final quotes = source.follow!(
        body,
        Uri.parse(
          'https://bama.ir/car/detail-m0nyuxk4-tara-automaticv4-lx-1404',
        ),
        const ['تارا'],
      );

      expect(quotes, hasLength(1));
      // 2,980,000,000 ريال is 298,000,000 تومان.
      expect(quotes.first.toman, 298000000);
      expect(quotes.first.sourceName, 'باما');
      expect(quotes.first.modelLabel, contains('تارا'));
      expect(quotes.first.sourceUrl, contains('bama.ir/car/detail-'));
      expect(quotes.first.listingId, 'detail-m0nyuxk4');
    });

    test('the detail stage ignores an offer outside the plausible range', () {
      const body =
          '<script type="application/ld+json">'
          '{"@type":"Car","name":"x","offers":{"price":"150000"}}</script>';
      final source = runtimePriceSources.firstWhere((s) => s.id == 'bama');
      expect(
        source.follow!(
          body,
          Uri.parse('https://bama.ir/car/detail-x-y'),
          const [],
        ),
        isEmpty,
      );
    });
  });

  group('divar source', () {
    test('reads schema.org listings and converts ريال to تومان', () {
      final body = jsonEncode({
        'seo_details': {
          'linked_data': [
            {
              'name': 'تارا v1p مدل ۱۴۰۵ صفر',
              'url': 'https://divar.ir/v/tara/galOL7nK',
              'offers': {'price': 23600000000},
              'productionDate': '1405',
              'mileageFromOdometer': {'value': '0'},
              'vehicleIdentificationNumber': 'galOL7nK',
            },
          ],
        },
      });

      final source = runtimePriceSources.firstWhere((s) => s.id == 'divar');
      final quotes = source.parse(
        body,
        Uri.parse('https://api.divar.ir/x'),
        'تارا',
      );

      expect(quotes, hasLength(1));
      expect(quotes.first.toman, 2360000000);
      expect(quotes.first.sourceUrl, 'https://divar.ir/v/tara/galOL7nK');
      expect(quotes.first.listingId, 'galOL7nK');
      expect(quotes.first.modelLabel, contains('تارا'));
    });

    test('skips listings with no price and those out of range', () {
      final body = jsonEncode({
        'seo_details': {
          'linked_data': [
            {'name': 'no price', 'offers': <String, dynamic>{}},
            {
              'name': 'absurd',
              'offers': {'price': 999999999999999},
            },
            {
              'name': 'ok',
              'url': 'u',
              'offers': {'price': 30000000000},
            },
          ],
        },
      });

      final source = runtimePriceSources.firstWhere((s) => s.id == 'divar');
      final quotes = source.parse(
        body,
        Uri.parse('https://api.divar.ir/x'),
        'x',
      );

      expect(quotes, hasLength(1));
      expect(quotes.first.modelLabel, contains('ok'));
    });

    test('a malformed body yields nothing instead of throwing', () {
      final source = runtimePriceSources.firstWhere((s) => s.id == 'divar');
      expect(
        source.parse(
          '<html>blocked</html>',
          Uri.parse('https://api.divar.ir/x'),
          'x',
        ),
        isEmpty,
      );
    });

    test('installment ads are flagged as پیش‌پرداخت rather than dropped', () {
      final body = jsonEncode({
        'seo_details': {
          'linked_data': [
            {
              'name': 'تارا مدل ۱۴۰۳ فروش اقساطی با پیش پرداخت',
              'url': 'https://divar.ir/v/tara/qest1',
              'offers': {'price': 8000000000},
            },
            {
              'name': 'تارا مدل ۱۴۰۳',
              'url': 'https://divar.ir/v/tara/norm1',
              'offers': {'price': 15000000000},
            },
          ],
        },
      });

      final source = runtimePriceSources.firstWhere((s) => s.id == 'divar');
      final quotes = source.parse(
        body,
        Uri.parse('https://api.divar.ir/x'),
        'تارا',
      );

      expect(quotes, hasLength(2));
      final inst = quotes.firstWhere((q) => q.kind == PriceKind.installment);
      final norm = quotes.firstWhere((q) => q.kind == PriceKind.used);
      expect(inst.toman, 800000000);
      expect(norm.toman, 1500000000);
    });
  });

  group('source registry', () {
    test('every registered source is uniquely identified and enabled', () {
      final ids = runtimePriceSources.map((s) => s.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(runtimePriceSources.every((s) => s.isEnabled), isTrue);
      expect(runtimePriceSources.length, greaterThanOrEqualTo(4));
    });

    test('each source declares the argument kind its URL builder expects', () {
      final byId = {for (final s in runtimePriceSources) s.id: s};
      expect(byId['divar']!.argKind, SourceArgKind.query);
      expect(byId['carir']!.argKind, SourceArgKind.carirSlug);
      expect(byId['karnameh']!.argKind, SourceArgKind.karnamehSlug);
      expect(byId['bama']!.argKind, SourceArgKind.bamaSlug);
    });

    test('the divar source posts JSON with the query in search_data', () {
      final divar = runtimePriceSources.firstWhere((s) => s.id == 'divar');
      expect(divar.isPost, isTrue);
      final decoded = jsonDecode(divar.body!('تارا')!) as Map<String, dynamic>;
      expect((decoded['search_data'] as Map)['query'], 'تارا');
      expect(divar.buildUri('x').host, 'api.divar.ir');
    });

    test('khodro45 and z4car are two-stage sources with their own linkers', () {
      final byId = {for (final s in runtimePriceSources) s.id: s};
      expect(byId['khodro45']!.isTwoStage, isTrue);
      expect(byId['khodro45']!.links, isNotNull);
      expect(byId['khodro45']!.buildUri('تارا').host, 'khodro45.com');
      expect(byId['z4car']!.isTwoStage, isTrue);
      expect(byId['z4car']!.links, isNotNull);
      expect(byId['z4car']!.buildUri('تارا').host, 'z4car.com');
    });
  });

  group('model-token matching across site spellings', () {
    // The relevance gate each parser applies is exercised through a parser's
    // observable output, since _covers itself is private.

    test('"X55 پرو" matches an ad titled "X55 Pro"', () {
      // Bama detail JSON-LD with the Latin spelling.
      const body =
          '<script type="application/ld+json">'
          '{"@type":"Car","name":"ام وی ام X55 Pro IE",'
          '"brand":{"@type":"Brand","name":"MVM"},"vehicleModelDate":"1404",'
          '"offers":{"price":"3300000000","priceCurrency":"IRR"}}'
          '</script>';
      final source = runtimePriceSources.firstWhere((s) => s.id == 'bama');
      final quotes = source.follow!(
        body,
        Uri.parse('https://bama.ir/car/detail-a-mvm-x55pro-ie-1404'),
        const ['x55', 'pro'], // what PriceCrawler derives from "X55 پرو"
      );
      expect(quotes, hasLength(1));
    });

    test(
      '"ام‌وی‌ام" matches a title that writes "ام وی ام" as three words',
      () {
        const body =
            '<script type="application/ld+json">'
            '{"@type":"Car","name":"ام وی ام X22 پرو",'
            '"offers":{"price":"1200000000","priceCurrency":"IRR"}}'
            '</script>';
        final source = runtimePriceSources.firstWhere((s) => s.id == 'bama');
        final quotes = source.follow!(
          body,
          Uri.parse('https://bama.ir/car/detail-a-mvm-x22pro-1401'),
          const ['امویام', 'x22', 'pro'],
        );
        expect(quotes, hasLength(1));
      },
    );

    test('"تارا" does not match a Vitara row that merely contains it', () {
      // The joined-substring fallback used to let "تارا" through inside
      // "ویتارا", leaking Vitara quotes onto the Tara sheet. Exact token runs
      // only.
      const body =
          '<script type="application/ld+json">'
          '{"@type":"Car","name":"سوزوکی گراند ویتارا",'
          '"brand":{"@type":"Brand","name":"ایران خودرو"},'
          '"offers":{"price":"4800000000","priceCurrency":"IRR"}}'
          '</script>';
      final source = runtimePriceSources.firstWhere((s) => s.id == 'bama');
      final quotes = source.follow!(
        body,
        Uri.parse('https://bama.ir/car/detail-a-suzuki-grandvitara-1399'),
        const ['تارا'],
      );
      expect(quotes, isEmpty);
    });
  });

  group('khodro45 source', () {
    test('stage 1 keeps only posts whose title names the model', () {
      final body = jsonEncode([
        {
          'title': 'قیمت کارخانه ام وی ام X55 پرو',
          'url': 'https://khodro45.com/mag/x55-factory-car-price/',
        },
        {
          'title': 'قیمت کارخانه پژو پارس',
          'url': 'https://khodro45.com/mag/pars-factory-car-price/',
        },
      ]);
      final source = runtimePriceSources.firstWhere((s) => s.id == 'khodro45');
      final links = source.links!(body, source.buildUri('x55 پرو'), const [
        'x55',
        'pro',
      ]);
      expect(links, hasLength(1));
      expect(links.single.path, '/mag/x55-factory-car-price/');
    });

    test('stage 2 reads the ریال consumer-price column', () {
      // Shape captured from a real /mag/irankhodro-factory-car-price/ table.
      const body =
          '<table><tbody>'
          '<tr><td><b>گروه خودرو</b></td><td><b>شرح محصول</b></td>'
          '<td><b>کد کلاس</b></td><td><b>بهای کارخانه (ریال)</b></td>'
          '<td><b>قیمت مصرف‌کننده (ریال)</b></td></tr>'
          '<tr><td><span>تارا</span></td>'
          '<td><span>تارا اتوماتیک V4 LX با موتور TU5P</span></td>'
          '<td><span>۳۲۲۱۷</span></td>'
          '<td><span>۲۱٬۴۳۸٬۰۰۰٬۰۰۰</span></td>'
          '<td><span>۲۴٬۷۰۲٬۰۰۰٬۰۰۰</span></td></tr>'
          '</tbody></table>';
      final source = runtimePriceSources.firstWhere((s) => s.id == 'khodro45');
      final quotes = source.follow!(
        body,
        Uri.parse('https://khodro45.com/mag/tara-mt-v1p-factory-car-price/'),
        const ['تارا'],
      );
      expect(quotes, hasLength(1));
      // 24,702,000,000 ريال is 2,470,200,000 تومان.
      expect(quotes.single.toman, 2470200000);
      expect(quotes.single.modelLabel, contains('قیمت مصرف‌کننده'));
      expect(quotes.single.kind, PriceKind.newCar);
    });

    test('stage 2 reads a single تومان price column', () {
      const body =
          '<table><tbody>'
          '<tr><td>نام خودرو</td><td>قیمت کارخانه (تومان)</td></tr>'
          '<tr><td>بک X3</td><td>۳,۰۱۰,۰۰۰,۰۰۰</td></tr>'
          '</tbody></table>';
      final source = runtimePriceSources.firstWhere((s) => s.id == 'khodro45');
      final quotes = source.follow!(
        body,
        Uri.parse('https://khodro45.com/mag/kermanmotor-factory-car-price/'),
        const ['x3'],
      );
      expect(quotes, hasLength(1));
      expect(quotes.single.toman, 3010000000);
    });
  });

  group('z4car source', () {
    test('stage 1 keeps search anchors naming the model', () {
      const body =
          '<a href="https://z4car.com/price/ikco/%d9%82-tara"> '
          'قیمت تارا توربو اتومات</a>'
          '<a href="https://z4car.com/price/peugeot/%d9%82-pars"> '
          'قیمت پژو پارس</a>';
      final source = runtimePriceSources.firstWhere((s) => s.id == 'z4car');
      final links = source.links!(body, source.buildUri('تارا'), const [
        'تارا',
      ]);
      expect(links, hasLength(1));
      expect(links.single.path, startsWith('/price/ikco/'));
    });

    test('stage 2 reads market trims and the latest factory row', () {
      // Shape captured from a real /price/ikco/…-تارا… page.
      const body =
          '<strong>قیمت تارا توربو اتومات</strong>'
          '<table class="custom-tr-carprice">'
          '<tr><td class="td-head"><h4>نام تیپ</h4></td>'
          '<td class="td-head"><h4>قيمت بازار (تومان)</h4></td>'
          '<td class="td-head"><h4>تغییرات</h4></td></tr>'
          '<tr><td><span>EF7P توربو</span></td>'
          '<td><span>3,600,000,000</span></td>'
          '<td><span>-0.55%</span></td></tr>'
          '</table>'
          '<table class="custom-tr-carprice custom-tr-carprice-company">'
          '<tr><td class="td-head"><h4>ماه</h4></td>'
          '<td class="td-head"><h4>EF7P توربو</h4></td></tr>'
          '<tr><td><span>شهریور 1405</span></td>'
          '<td><span> 2,740,000,000</span></td></tr>'
          '</table>';
      final source = runtimePriceSources.firstWhere((s) => s.id == 'z4car');
      final quotes = source.follow!(
        body,
        Uri.parse('https://z4car.com/price/ikco/%d9%82-tara-turbo'),
        const ['تارا'],
      );
      expect(quotes, hasLength(2));
      final market = quotes.firstWhere((q) => q.kind == PriceKind.used);
      final factory = quotes.firstWhere((q) => q.kind == PriceKind.newCar);
      expect(market.toman, 3600000000);
      expect(factory.toman, 2740000000);
      expect(market.modelLabel, contains('EF7P توربو'));
    });

    test('stage 2 drops rows for trims of another model on a mixed page', () {
      const body =
          '<strong>قیمت دنا پلاس</strong>'
          '<table class="custom-tr-carprice">'
          '<tr><td><span>توربو اتوماتیک</span></td>'
          '<td><span>4,300,000,000</span></td></tr></table>';
      final source = runtimePriceSources.firstWhere((s) => s.id == 'z4car');
      final quotes = source.follow!(
        body,
        Uri.parse('https://z4car.com/price/ikco/dena'),
        const ['تارا'],
      );
      expect(quotes, isEmpty);
    });
  });
}
