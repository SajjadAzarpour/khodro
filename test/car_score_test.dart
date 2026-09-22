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
}) => Car.fromJson({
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

int scoreOf(CarScore s, String axis) => s.axis(axis).score;

void main() {
  group('ScoreLevel', () {
    test('bands map 0–100 onto the four grades', () {
      expect(ScoreLevel.of(15), ScoreLevel.weak);
      expect(ScoreLevel.of(39), ScoreLevel.weak);
      expect(ScoreLevel.of(45), ScoreLevel.fair);
      expect(ScoreLevel.of(59), ScoreLevel.fair);
      expect(ScoreLevel.of(65), ScoreLevel.good);
      expect(ScoreLevel.of(74), ScoreLevel.good);
      expect(ScoreLevel.of(80), ScoreLevel.excellent);
      expect(ScoreLevel.of(95), ScoreLevel.excellent);
    });
  });

  group('CarScore', () {
    test('always yields the five axes in radar order', () {
      final s = CarScore.of(_car());
      expect(s.axes.map((a) => a.label), CarScore.axisLabels);
    });

    test('scores stay inside 10..95', () {
      final s = CarScore.of(
        _car(
          body: BodyType.suv,
          fuel: Fuel.electric,
          market: Market.imported,
          description: 'توربو قدرتمند کم‌مصرف آفرود خانوادگی شهری',
        ),
      );
      for (final a in s.axes) {
        expect(a.score, inInclusiveRange(10, 95));
      }
    });

    test('deterministic: same car in, same scores out', () {
      final car = _car(body: BodyType.crossover, description: 'مناسب پارک');
      expect(
        CarScore.of(car).axes.map((a) => a.score),
        CarScore.of(car).axes.map((a) => a.score),
      );
    });

    test('off-road keywords lift آفرود above a plain sedan', () {
      final off = _car(
        body: BodyType.suv,
        description: 'مناسب آفرود و جاده‌های خاکی با چهار‌چرخ متحرک',
      );
      final plain = _car(body: BodyType.suv);
      expect(
        scoreOf(CarScore.of(off), 'آفرود'),
        greaterThan(scoreOf(CarScore.of(plain), 'آفرود')),
      );
    });

    test('electric scores higher on اقتصاد than petrol', () {
      final ev = _car(fuel: Fuel.electric);
      final petrol = _car(fuel: Fuel.petrol);
      expect(
        scoreOf(CarScore.of(ev), 'اقتصاد'),
        greaterThan(scoreOf(CarScore.of(petrol), 'اقتصاد')),
      );
    });

    test('city cars beat pickups on شهری', () {
      final hatch = _car(body: BodyType.hatchback);
      final pickup = _car(body: BodyType.pickup);
      expect(
        scoreOf(CarScore.of(hatch), 'شهری'),
        greaterThan(scoreOf(CarScore.of(pickup), 'شهری')),
      );
    });

    group('evidence', () {
      test('every axis carries a non-empty reason', () {
        for (final a in CarScore.of(_car()).axes) {
          expect(a.reason.trim(), isNotEmpty);
        }
      });

      test('a keyword hit makes its axis data-backed', () {
        final s = CarScore.of(
          _car(body: BodyType.hatchback, description: 'خیلی کم‌مصرف و بهینه'),
        );
        expect(s.axis('اقتصاد').estimated, isFalse);
        expect(s.axis('اقتصاد').reason, contains('کم‌مصرف'));
      });

      test('Persian keyword boundaries reject unrelated words', () {
        for (final text in [
          'جایگاه',
          'جایگاهش',
          'جایگزین',
          'ناجای',
          'جای‌گاه',
          'پارکینگ',
          'شنیسل',
          'اقتصاددان',
          'غیرشهری',
          'خارج‌شهری',
        ]) {
          final s = CarScore.of(_car(description: text));
          expect(s.evidenced, isEmpty, reason: text);
          expect(
            s.axes.map((a) => a.score),
            CarScore.of(_car()).axes.map((a) => a.score),
            reason: text,
          );
        }
      });

      test('Persian punctuation and intended inflections retain evidence', () {
        for (final (text, axis) in [
          ('«جای» کافی', 'خانوادگی'),
          ('سرنشینان', 'خانوادگی'),
          ('سرنشین‌های عقب', 'خانوادگی'),
          ('فضای کابین', 'خانوادگی'),
          ('خانوادگی؛', 'خانوادگی'),
          ('اقتصادی', 'اقتصاد'),
          ('اقتصادی‌تر', 'اقتصاد'),
          ('اقتصادی‌ترین', 'اقتصاد'),
          ('کم‌مصرف،', 'اقتصاد'),
          ('کم مصرف', 'اقتصاد'),
          ('آفرودی', 'آفرود'),
          ('چهار‌چرخ متحرک', 'آفرود'),
          ('جمع‌وجوری', 'شهری'),
          ('جمع و جوری', 'شهری'),
          ('کوچک‌تر', 'شهری'),
          ('قدرتمندترین', 'قدرت'),
        ]) {
          final s = CarScore.of(_car(description: text));
          expect(s.axis(axis).estimated, isFalse, reason: text);
          expect(
            s.axis(axis).score,
            greaterThan(CarScore.of(_car()).axis(axis).score),
            reason: text,
          );
        }
      });

      test('body class without evidence leaves every axis estimated', () {
        for (final body in BodyType.values) {
          final s = CarScore.of(_car(body: body));
          expect(s.evidenced, isEmpty, reason: body.name);
          expect(s.axes.every((a) => a.estimated), isTrue, reason: body.name);
        }
      });

      test('catalog جایگاه mentions do not create family evidence', () async {
        final repo = await CarRepository.load();
        for (final id in ['Maxus_Star_H', 'Maxus_Tiarra']) {
          final car = repo.cars.singleWhere((car) => car.id == id);
          expect(car.description, contains('جایگاه'));
          final s = CarScore.of(car);
          expect(s.axis('خانوادگی').estimated, isTrue, reason: id);
          expect(
            s.axis('خانوادگی').score,
            CarScore.of(_car(body: car.body)).axis('خانوادگی').score,
            reason: id,
          );
        }
      });

      test('fuel type counts as evidence, body class alone does not', () {
        final ev = CarScore.of(_car(fuel: Fuel.electric));
        expect(ev.axis('اقتصاد').estimated, isFalse);
        // قدرت of a plain petrol domestic sedan has no direct signal.
        final plain = CarScore.of(_car());
        expect(plain.axis('قدرت').estimated, isTrue);
        expect(plain.axis('قدرت').reason, contains('بر اساس کلاس'));
      });

      test('evidenced axes are strongest-first and exclude estimates', () {
        final s = CarScore.of(
          _car(body: BodyType.suv, description: 'مناسب آفرود؛ مصرف هم بالا'),
        );
        final e = s.evidenced;
        expect(e.every((a) => !a.estimated), isTrue);
        for (var i = 1; i < e.length; i++) {
          expect(e[i - 1].score, greaterThanOrEqualTo(e[i].score));
        }
      });

      test('weakest axis is the lowest score', () {
        final s = CarScore.of(_car(body: BodyType.suv));
        expect(
          s.weakest.score,
          s.axes.map((a) => a.score).reduce((a, b) => a < b ? a : b),
        );
      });
    });
  });

  group('CarScoreSection widget', () {
    testWidgets('renders radar, levels and no raw numbers', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CarScoreSection(car: _car(body: BodyType.crossover)),
            ),
          ),
        ),
      );
      expect(find.text('کارنامه'), findsOneWidget);
      for (final label in CarScore.axisLabels) {
        // The radar labels are canvas-painted, so the only widget texts are
        // the grade-list rows.
        expect(find.text(label), findsOneWidget);
      }
      // The honesty rule: the list shows qualitative grades, never the
      // underlying 0–100 score as text.
      final s = CarScore.of(_car(body: BodyType.crossover));
      for (final a in s.axes) {
        expect(find.text('${a.score}'), findsNothing);
        expect(find.text(a.level.label), findsWidgets);
      }
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('estimated axes are marked as برآورد', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: CarScoreSection(car: _car())),
          ),
        ),
      );
      final s = CarScore.of(_car());
      final estimated = s.axes.where((a) => a.estimated).length;
      expect(estimated, greaterThan(0));
      // Each estimated row prefixes its reason with the marker.
      for (final a in s.axes.where((a) => a.estimated)) {
        expect(
          find.textContaining('برآورد', findRichText: true),
          findsWidgets,
          reason: 'estimated axis ${a.label} should be tagged',
        );
      }
    });

    testWidgets('shows the qualitative disclaimer', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: CarScoreSection(car: _car())),
          ),
        ),
      );
      expect(find.textContaining('نتیجه آزمون عددی'), findsOneWidget);
    });

    testWidgets('fits landscape width without overflow', (tester) async {
      tester.view.physicalSize = const Size(2340, 1080);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 780,
                child: SingleChildScrollView(
                  child: CarScoreSection(car: _car(body: BodyType.suv)),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('کارنامه'), findsOneWidget);
    });
  });
}
