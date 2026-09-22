import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/models/car_verdict.dart';
import 'package:khodro/widgets/car_verdict_section.dart';

Car _car({
  String name = 'تست',
  BodyType body = BodyType.sedan,
  Fuel fuel = Fuel.petrol,
  Market market = Market.domestic,
  String statusRaw = 'تولید و عرضه داخلی',
  String description = '',
  String note = '',
}) =>
    Car.fromJson({
      'id': 'Test_Car',
      'name': name,
      'brand': 'Test',
      'brandRaw': 'تست',
      'body': body.name,
      'bodyRaw': body.label,
      'market': market.name,
      'statusRaw': statusRaw,
      'fuel': fuel.name,
      'description': description,
      'note': note,
      'sources': <String>[],
      'image': null,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CarVerdict', () {
    test('summary names the car and its main use', () {
      final v = CarVerdict.of(_car(
        name: 'تارا',
        description: 'سدان خانوادگی spacious',
      ));
      expect(v.summary, contains('تارا'));
      // "فضای" / "خانوادگی" keywords back the خانوادگی axis.
      expect(v.summary, contains('کاربرد خانوادگی'));
    });

    test('evidence-backed strength is mentioned as such in the summary', () {
      final v = CarVerdict.of(_car(
        body: BodyType.hatchback,
        description: 'کاملاً کم‌مصرف و اقتصادی برای شهر',
      ));
      expect(v.summary, contains('تأکید دارد'));
    });

    test('body-only estimates are qualified and do not become tags or pros', () {
      for (final body in BodyType.values) {
        final v = CarVerdict.of(_car(body: body));
        expect(v.summary, startsWith('برآورد بر اساس کلاس ${body.label}'),
            reason: body.name);
        expect(v.summary, contains('احتمالاً'), reason: body.name);
        expect(v.summary, isNot(contains('تأکید دارد')), reason: body.name);
        expect(v.summary, isNot(contains('نقطه‌ضعف آشکار')), reason: body.name);
        expect(v.suits, isEmpty, reason: body.name);
        expect(v.pros.where((p) => p.contains(':')), isEmpty, reason: body.name);
      }
    });

    test('estimated weakness stays qualified even with an evidenced strength', () {
      for (final description in ['', 'خانوادگی']) {
        final v = CarVerdict.of(_car(description: description));
        expect(v.summary, contains('در برآورد کلاسی، آفرود'));
        expect(v.summary, contains('برای خود مدل تأیید نشده'));
        expect(v.summary, isNot(contains('نقطه‌ضعف آشکار')));
        expect(v.cons.first, startsWith('برآورد بر اساس کلاس سدان'));
        expect(v.cons.first, contains('آفرود احتمالاً پایین'));
        expect(v.cons.first, contains('برای خود مدل تأیید نشده'));
      }
    });

    test('catalog جایگاه mentions do not recommend family use', () async {
      final repo = await CarRepository.load();
      for (final id in ['Maxus_Star_H', 'Maxus_Tiarra']) {
        final car = repo.cars.singleWhere((car) => car.id == id);
        expect(car.description, contains('جایگاه'));
        final v = CarVerdict.of(car);
        expect(v.suits, isNot(contains(SuitTag.family)), reason: id);
        expect(v.pros.where((p) => p.startsWith('خانوادگی:')), isEmpty,
            reason: id);
        expect(v.summary, isNot(contains('تأکید دارد')), reason: id);
        expect(v.summary, contains('برآورد'), reason: id);
      }
    });

    test('trip tags need both city and family evidence', () {
      final city = CarVerdict.of(_car(
        body: BodyType.crossover,
        description: 'شهری',
      ));
      expect(city.suits, contains(SuitTag.city));
      expect(city.suits, isNot(contains(SuitTag.family)));
      expect(city.suits, isNot(contains(SuitTag.trip)));
      final both = CarVerdict.of(_car(
        body: BodyType.crossover,
        description: 'شهری و خانوادگی',
      ));
      expect(both.suits, containsAll([SuitTag.city, SuitTag.family, SuitTag.trip]));
    });

    test('discontinued cars are framed as used-market options', () {
      final v = CarVerdict.of(_car(
        market: Market.discontinued,
        statusRaw: 'تولید متوقف‌شده',
      ));
      expect(v.summary, contains('بازار کارکرده'));
      expect(v.cons.any((c) => c.contains('تولید متوقف')), isTrue);
    });

    test('foreign cars get the currency-sensitivity caveat', () {
      final v = CarVerdict.of(_car(market: Market.imported));
      expect(v.cons.any((c) => c.contains('واردات')), isTrue);
    });

    test('electric cars warn about charging infrastructure', () {
      final v = CarVerdict.of(_car(fuel: Fuel.electric));
      expect(v.cons.any((c) => c.contains('شارژ')), isTrue);
    });

    test('cons always disclose the honest unknowns', () {
      final v = CarVerdict.of(_car());
      expect(
        v.cons.any((c) => c.contains('نقدشوندگی') && c.contains('ثبت نشده')),
        isTrue,
      );
    });

    test('the catalog note surfaces as the caution line', () {
      final v = CarVerdict.of(_car(note: 'تجهیزات بین تیپ‌ها متفاوت است.'));
      expect(v.caution, contains('تجهیزات'));
      expect(CarVerdict.of(_car()).caution, isNull);
    });

    test('suits tags respect the signals', () {
      final city = CarVerdict.of(_car(
        body: BodyType.hatchback,
        description: 'جمع‌وجور و مناسب پارک در شهر',
      ));
      expect(city.suits, contains(SuitTag.city));
      expect(city.suits, contains(SuitTag.beginner));

      final off = CarVerdict.of(_car(
        body: BodyType.suv,
        description: 'شاسی‌بلند آفرودی با چهار‌چرخ متحرک',
      ));
      expect(off.suits, contains(SuitTag.offroad));
      expect(off.suits, isNot(contains(SuitTag.beginner)));
    });

    test('pros and cons stay bounded and non-empty', () {
      final v = CarVerdict.of(_car(description: 'توربو قدرتمند کم‌مصرف'));
      expect(v.pros, isNotEmpty);
      expect(v.cons.length, lessThanOrEqualTo(5));
      expect(v.pros.length, lessThanOrEqualTo(5));
      expect(v.suits.length, lessThanOrEqualTo(5));
    });

    test('deterministic: same car in, same verdict out', () {
      final car = _car(body: BodyType.crossover, description: 'شهری و خانوادگی');
      final a = CarVerdict.of(car);
      final b = CarVerdict.of(car);
      expect(a.summary, b.summary);
      expect(a.pros, b.pros);
      expect(a.cons, b.cons);
    });
  });

  // Exercise the real bundled dataset: every record must yield a verdict the
  // UI can render without blank or broken strings.
  test('every catalog car yields a renderable verdict', () async {
    final repo = await CarRepository.load();
    expect(repo.cars.length, greaterThan(150));

    for (final car in repo.cars) {
      final v = CarVerdict.of(car);
      expect(v.summary.trim(), isNotEmpty, reason: car.id);
      expect(v.cons, isNotEmpty, reason: car.id);
      for (final p in v.pros) {
        expect(p.trim(), isNotEmpty, reason: car.id);
      }
      for (final t in v.suits) {
        expect(t.label, startsWith('مناسب'), reason: car.id);
      }
    }

    // At least some cars earn real strengths from their descriptions — if
    // every single one fell back to the boilerplate unknown, the derivation
    // would be dead code.
    final withPros = repo.cars
        .where((c) => CarVerdict.of(c).pros.isNotEmpty)
        .length;
    expect(withPros, greaterThan(repo.cars.length ~/ 2));
  });

  group('CarVerdictSection widget', () {
    testWidgets('renders the three decision blocks in order', (tester) async {
      final car = _car(
        name: 'تارا',
        description: 'سدان خانوادگی با فضای سرنشین مناسب',
        note: 'تجهیزات بین تیپ‌ها متفاوت است.',
      );
      final v = CarVerdict.of(car);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CarVerdictSection(car: car),
          ),
        ),
      ));

      expect(find.text('جمع‌بندی خرید'), findsOneWidget);
      expect(find.text('مناسب چه کسی است؟'), findsOneWidget);
      expect(find.text('مزایا و معایب'), findsOneWidget);
      expect(find.textContaining(v.summary), findsOneWidget);
      expect(find.textContaining('تجهیزات بین تیپ‌ها'), findsOneWidget);
      for (final tag in v.suits) {
        expect(find.text(tag.label), findsOneWidget);
      }
      // Section order: summary above suits, suits above pros/cons.
      expect(
        tester.getTopLeft(find.text('مناسب چه کسی است؟')).dy,
        greaterThan(tester.getTopLeft(find.text('جمع‌بندی خرید')).dy),
      );
      expect(
        tester.getTopLeft(find.text('مزایا و معایب')).dy,
        greaterThan(tester.getTopLeft(find.text('مناسب چه کسی است؟')).dy),
      );
    });

    testWidgets('fits landscape width without overflow', (tester) async {
      tester.view.physicalSize = const Size(2340, 1080);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 780,
              child: SingleChildScrollView(
                child: CarVerdictSection(
                  car: _car(
                    body: BodyType.suv,
                    fuel: Fuel.electric,
                    description: 'شاسی‌بلند برقی آفرودی و خانوادگی',
                  ),
                ),
              ),
            ),
          ),
        ),
      ));

      expect(tester.takeException(), isNull);
      expect(find.text('جمع‌بندی خرید'), findsOneWidget);
    });
  });
}
