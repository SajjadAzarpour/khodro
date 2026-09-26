import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/models/price.dart';
import 'package:khodro/services/price_crawler.dart';
import 'package:khodro/widgets/car_price_section.dart';
import 'package:khodro/widgets/motion.dart';

class _FakePriceCrawler extends PriceCrawler {
  _FakePriceCrawler(this.result);

  final LivePriceResult result;

  @override
  Future<LivePriceResult> fetch(Car car, {bool force = false}) async => result;
}

Car _car() => Car.fromJson({
  'id': 'Iran_Khodro_Tara',
  'name': 'ایران‌خودرو تارا',
  'brand': 'Iran Khodro',
  'brandRaw': 'ایران‌خودرو',
  'body': 'sedan',
  'bodyRaw': 'سدان خانوادگی',
  'market': 'domestic',
  'statusRaw': 'تولید و عرضه داخلی',
  'fuel': 'petrol',
  'description': 'سدان خانوادگی ایران‌خودرو.',
  'note': '',
  'sources': const <String>[],
  'image': null,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // The price section reads the bundled snapshot feed through rootBundle
    // before the live crawl; in the test zone no engine answers the assets
    // channel, so that future would hang forever and pumpAndSettle would
    // time out. Fail asset loads fast instead — this test drives the live
    // path through the fake crawler, exactly like the other price tests.
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (message) async => null);
  });

  testWidgets('price headline and quote use animated numbers', (tester) async {
    const quote = PriceQuote(
      sourceName: 'منبع آزمایشی',
      sourceUrl: 'https://example.com',
      toman: 2_000_000_000,
      kind: PriceKind.newCar,
    );
    const result = LivePriceResult(
      report: PriceReport(quotes: [quote]),
      sourcesQueried: 1,
      sourcesSucceeded: 1,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CarPriceSection(
              car: _car(),
              crawler: _FakePriceCrawler(result),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(AnimatedNumber), findsNWidgets(3));
    expect(find.text('۲ میلیارد تومان'), findsWidgets);
    expect(find.text('۲٬۰۰۰٬۰۰۰٬۰۰۰ تومان'), findsOneWidget);
  });
}
