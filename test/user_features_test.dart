import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/models/car_share_text.dart';
import 'package:khodro/models/rivals.dart';
import 'package:khodro/models/price_repository.dart';
import 'package:khodro/state/catalog_controller.dart';
import 'package:khodro/services/user_prefs.dart';

/// Fixture: two same-body sedans with prices, a same-body sedan without, and
/// an off-body car with a price — enough to exercise every ranking gate.
List<Car> _cars() => [
  Car.fromJson({
    'id': 'Iran_Khodro_Tara',
    'name': 'ایران‌خودرو تارا',
    'brand': 'Iran Khodro',
    'brandRaw': 'ایران‌خودرو',
    'body': 'sedan',
    'bodyRaw': 'سدان',
    'market': 'domestic',
    'statusRaw': 'تولید و عرضه داخلی',
    'fuel': 'petrol',
    'description': '',
    'note': '',
    'sources': [],
    'image': null,
  }),
  Car.fromJson({
    'id': 'Iran_Khodro_Dena_Plus',
    'name': 'ایران‌خودرو دنا پلاس',
    'brand': 'Iran Khodro',
    'brandRaw': 'ایران‌خودرو',
    'body': 'sedan',
    'bodyRaw': 'سدان',
    'market': 'domestic',
    'statusRaw': 'تولید و عرضه داخلی',
    'fuel': 'petrol',
    'description': '',
    'note': '',
    'sources': [],
    'image': null,
  }),
  Car.fromJson({
    'id': 'MG_5',
    'name': 'ام‌جی ۵',
    'brand': 'MG',
    'brandRaw': 'MG',
    'body': 'sedan',
    'bodyRaw': 'سدان',
    'market': 'imported',
    'statusRaw': 'وارداتی',
    'fuel': 'petrol',
    'description': '',
    'note': '',
    'sources': [],
    'image': null,
  }),
  Car.fromJson({
    'id': 'No_Price_Sedan',
    'name': 'سدان بی‌قیمت',
    'brand': 'Other',
    'brandRaw': 'Other',
    'body': 'sedan',
    'bodyRaw': 'سدان',
    'market': 'other',
    'statusRaw': '',
    'fuel': 'petrol',
    'description': '',
    'note': '',
    'sources': [],
    'image': null,
  }),
  Car.fromJson({
    'id': 'Priced_Crossover',
    'name': 'کراس بی‌ربط',
    'brand': 'Other',
    'brandRaw': 'Other',
    'body': 'crossover',
    'bodyRaw': 'کراس‌اوور',
    'market': 'other',
    'statusRaw': '',
    'fuel': 'petrol',
    'description': '',
    'note': '',
    'sources': [],
    'image': null,
  }),
];

/// Anchor تارا at 2.5B; دنا پلاس near (2.4B, same brand), ام‌جی ۵ far
/// (4B, other brand); the unpriced sedan and the crossover never qualify.
PriceRepository _prices() => PriceRepository.fromJson({
  'generatedAt': '2026-09-20T10:00:00Z',
  'sources': ['کار.آی‌آر'],
  'cars': {
    'Iran_Khodro_Tara': {
      'quotes': [
        {
          'sourceName': 'کار.آی‌آر',
          'sourceUrl': 'https://car.ir',
          'toman': 2500000000,
          'kind': 'newCar',
        },
      ],
    },
    'Iran_Khodro_Dena_Plus': {
      'quotes': [
        {
          'sourceName': 'کار.آی‌آر',
          'sourceUrl': 'https://car.ir',
          'toman': 2400000000,
          'kind': 'newCar',
        },
      ],
    },
    'MG_5': {
      'quotes': [
        {
          'sourceName': 'کار.آی‌آر',
          'sourceUrl': 'https://car.ir',
          'toman': 4000000000,
          'kind': 'used',
        },
      ],
    },
    'Priced_Crossover': {
      'quotes': [
        {
          'sourceName': 'کار.آی‌آر',
          'sourceUrl': 'https://car.ir',
          'toman': 2500000000,
          'kind': 'newCar',
        },
      ],
    },
  },
});

Car _byId(String id) => _cars().firstWhere((c) => c.id == id);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RivalFinder', () {
    test('ranks same-body cars by relative price gap', () {
      final rivals = const RivalFinder().find(
        _byId('Iran_Khodro_Tara'),
        _cars(),
        _prices(),
      );

      expect(rivals.first.car.id, 'Iran_Khodro_Dena_Plus');
      // 4B vs 2.5B is a 60% gap; still listed, but after the near car.
      expect(rivals.map((r) => r.car.id), contains('MG_5'));
      expect(rivals.indexOf(rivals.first), lessThan(rivals.indexOf(
        rivals.lastWhere((r) => r.car.id == 'MG_5'),
      )));
    });

    test('never crosses body classes', () {
      final rivals = const RivalFinder().find(
        _byId('Iran_Khodro_Tara'),
        _cars(),
        _prices(),
      );

      // The crossover is priced identically to the anchor but is a different
      // body class — it must never appear.
      expect(rivals.map((r) => r.car.id), isNot(contains('Priced_Crossover')));
      expect(rivals.every((r) => r.car.body == BodyType.sedan), isTrue);
    });

    test('drops cars with no price data', () {
      final rivals = const RivalFinder().find(
        _byId('Iran_Khodro_Tara'),
        _cars(),
        _prices(),
      );

      expect(rivals.map((r) => r.car.id), isNot(contains('No_Price_Sedan')));
    });

    test('an anchor with no price yields no rivals', () {
      final rivals = const RivalFinder().find(
        _byId('No_Price_Sedan'),
        _cars(),
        _prices(),
      );

      expect(rivals, isEmpty);
    });

    test('the anchor itself is never its own rival', () {
      final rivals = const RivalFinder().find(
        _byId('Iran_Khodro_Tara'),
        _cars(),
        _prices(),
      );

      expect(rivals.map((r) => r.car.id), isNot(contains('Iran_Khodro_Tara')));
    });

    test('limit caps the suggestion count', () {
      final rivals = const RivalFinder(limit: 1).find(
        _byId('Iran_Khodro_Tara'),
        _cars(),
        _prices(),
      );

      expect(rivals, hasLength(1));
    });

    test('the basis label names the price band', () {
      final rivals = const RivalFinder().find(
        _byId('Iran_Khodro_Tara'),
        _cars(),
        _prices(),
      );

      // دنا پلاس carries a صفر quote; ام‌جی ۵ only a کارکرده one.
      final dena = rivals.firstWhere((r) => r.car.id == 'Iran_Khodro_Dena_Plus');
      final mg = rivals.firstWhere((r) => r.car.id == 'MG_5');
      expect(dena.kind, RivalBasis.newCar);
      expect(mg.kind, RivalBasis.used);
    });
  });

  group('buildCarShareText', () {
    test('includes name, price, band and source', () {
      final text = buildCarShareText(
        _byId('Iran_Khodro_Tara'),
        report: _prices().reportFor(_byId('Iran_Khodro_Tara')),
      );

      expect(text, contains('ایران‌خودرو تارا'));
      expect(text, contains('شروع از'));
      expect(text, contains('قیمت نو'));
      expect(text, contains('کار.آی‌آر'));
      expect(text, contains('به‌روزرسانی'));
    });

    test('flags a used-only market so the figure is not read as صفر', () {
      final text = buildCarShareText(
        _byId('MG_5'),
        report: _prices().reportFor(_byId('MG_5')),
      );

      expect(text, startsWith('ام‌جی ۵ (کارکرده)'));
      expect(text, contains('میانگین قیمت کارکرده'));
    });

    test('degrades gracefully without a report', () {
      final text = buildCarShareText(_byId('Iran_Khodro_Tara'));

      expect(text, contains('ایران‌خودرو تارا'));
      expect(text, contains('قیمتی ثبت نشده'));
    });
  });

  group('favorites + recency in the catalog', () {
    setUp(() {
      UserPrefs.instance.resetForTesting();
    });

    test('favorites filter shows only saved cars', () async {
      final repo = CarRepository.forTesting(_cars());
      await UserPrefs.instance.toggleFavorite('MG_5');
      await UserPrefs.instance.toggleFavorite('Priced_Crossover');
      final controller = CatalogController(repo)
        ..selectFilter(CatalogFilter.favorites);

      expect(controller.visible.map((c) => c.id).toSet(), {
        'MG_5',
        'Priced_Crossover',
      });
      expect(controller.headline, 'ذخیره‌شده‌ها');
      expect(controller.showingFavorites, isTrue);
    });

    test('un-favoriting empties the saved view live', () async {
      final repo = CarRepository.forTesting(_cars());
      final controller = CatalogController(repo);
      await UserPrefs.instance.toggleFavorite('MG_5');

      controller.selectFilter(CatalogFilter.favorites);
      expect(controller.visible, hasLength(1));

      await UserPrefs.instance.toggleFavorite('MG_5');
      expect(controller.visible, isEmpty);
    });

    test('favorites filter composes with search and origin', () async {
      final repo = CarRepository.forTesting(_cars());
      await UserPrefs.instance.toggleFavorite('MG_5');
      await UserPrefs.instance.toggleFavorite('Iran_Khodro_Tara');
      final controller = CatalogController(repo)
        ..selectFilter(CatalogFilter.favorites)
        ..search('ام‌جی');

      expect(controller.visible.single.id, 'MG_5');
    });
  });

  group('UserPrefs', () {
    test('recency is ordered most-recent-first and capped', () async {
      UserPrefs.instance.resetForTesting();
      final prefs = UserPrefs.instance;

      await prefs.recordView('a');
      await prefs.recordView('b');
      await prefs.recordView('c');
      await prefs.recordView('a'); // moves back to front

      expect(prefs.recent, ['a', 'c', 'b']);

      for (var i = 0; i < 10; i++) {
        await prefs.recordView('new$i');
      }
      expect(prefs.recent.length, UserPrefs.maxRecent);
      expect(prefs.recent.first, 'new9');
    });

    test('favorites toggle round-trips through the store', () async {
      UserPrefs.instance.resetForTesting();
      final prefs = UserPrefs.instance;

      await prefs.toggleFavorite('X');
      expect(prefs.isFavoriteCar('X'), isTrue);

      // A fresh instance over the same store must see the saved state.
      final restored = UserPrefs.forTesting(store: prefs.store);
      await restored.load();
      expect(restored.isFavoriteCar('X'), isTrue);
      expect(restored.recent, isEmpty);
    });
  });
}
