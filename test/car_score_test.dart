import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/models/car_score.dart';
import 'package:khodro/widgets/car_score_section.dart';

Car _car({
  BodyType body = BodyType.sedan,
  Fuel fuel = Fuel.petrol,
  Market market = Market.domestic,
  String description = '',
}) =>
    Car.fromJson({
      'id': 'Test_Car',
      'name': 'تست',
      'brand': 'Test',
      'brandRaw': 'تست',
      'body': body.name,
      'bodyRaw': '',
      'market': market.name,
      'statusRaw': '',
      'fuel': fuel.name,
      'description': description,
      'note': '',
      'sources': <String>[],
      'image': null,
    });

int scoreOf(CarScore s, String axis) =>
    s.axes.firstWhere((a) => a.label == axis).score;

void main() {
  group('CarScore', () {
    test('always yields the five axes in radar order', () {
      final s = CarScore.of(_car());
      expect(s.axes.map((a) => a.label), CarScore.axisLabels);
    });

    test('scores stay inside 10..95', () {
      final s = CarScore.of(_car(
        body: BodyType.suv,
        fuel: Fuel.electric,
        market: Market.imported,
        description: 'توربو قدرتمند کم‌مصرف آفرود خانوادگی شهری',
      ));
      for (final a in s.axes) {
        expect(a.score, inInclusiveRange(10, 95));
      }
    });

    test('deterministic: same car in, same scores out', () {
      final car = _car(body: BodyType.crossover, description: 'مناسب پارک');
      expect(CarScore.of(car).axes.map((a) => a.score),
          CarScore.of(car).axes.map((a) => a.score));
    });

    test('off-road keywords lift آفرود above a plain sedan', () {
      final off = _car(
        body: BodyType.suv,
        description: 'مناسب آفرود و جاده‌های خاکی با چهار‌چرخ متحرک',
      );
      final plain = _car(body: BodyType.suv);
      expect(scoreOf(CarScore.of(off), 'آفرود'),
          greaterThan(scoreOf(CarScore.of(plain), 'آفرود')));
    });

    test('electric scores higher on اقتصاد than petrol', () {
      final ev = _car(fuel: Fuel.electric);
      final petrol = _car(fuel: Fuel.petrol);
      expect(scoreOf(CarScore.of(ev), 'اقتصاد'),
          greaterThan(scoreOf(CarScore.of(petrol), 'اقتصاد')));
    });

    test('city cars beat pickups on شهری', () {
      final hatch = _car(body: BodyType.hatchback);
      final pickup = _car(body: BodyType.pickup);
      expect(scoreOf(CarScore.of(hatch), 'شهری'),
          greaterThan(scoreOf(CarScore.of(pickup), 'شهری')));
    });
  });

  group('CarScoreSection widget', () {
    testWidgets('renders radar and all five score rows', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CarScoreSection(car: _car(body: BodyType.crossover)),
          ),
        ),
      ));
      expect(find.text('کارنامه'), findsOneWidget);
      for (final label in CarScore.axisLabels) {
        // The radar labels are canvas-painted, so the only widget texts are
        // the score-list rows.
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byType(CustomPaint), findsWidgets);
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
              child: CarScoreSection(car: _car(body: BodyType.suv)),
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.text('کارنامه'), findsOneWidget);
    });
  });
}
