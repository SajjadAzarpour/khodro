/// End-to-end validation of the runtime crawl, run on the host Dart VM.
///
/// Exercises the real `PriceCrawler` against the live Iranian sites for a set
/// of catalog models, so schema drift is caught here rather than on-device.
///
/// Run with:
///   flutter test test/crawler_live_test.dart --tags live
///
/// Tagged `live` because it needs the network; excluded from the default run.
@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/services/price_crawler.dart';
import 'package:khodro/services/price_sources.dart';

Car _car(String id, String name, String brand, String brandRaw) => Car(
      id: id,
      name: name,
      brand: brand,
      brandRaw: brandRaw,
      body: BodyType.sedan,
      bodyRaw: 'سدان',
      market: Market.domestic,
      statusRaw: 'تولید',
      fuel: Fuel.petrol,
      description: '',
      note: '',
      sources: const [],
      image: null,
    );

void main() {
  final crawler = PriceCrawler(timeout: const Duration(seconds: 25));

  final models = [
    _car('Iran_Khodro_Tara', 'ایران‌خودرو تارا', 'Iran Khodro', 'ایران‌خودرو'),
    _car('Saipa_Quick', 'سایپا کوییک', 'Saipa', 'سایپا'),
    _car('Peugeot_207', 'پژو ۲۰۷', 'Peugeot', 'پژو'),
    _car('Kia_Cerato', 'کیا سراتو', 'Kia', 'کیا'),
  ];

  for (final car in models) {
    test('crawls ${car.name}', () async {
      PriceCrawler.clearCache();
      final result = await crawler.fetch(car, force: true);

      // ignore: avoid_print
      print('\n=== ${car.name}');
      // ignore: avoid_print
      print('    sources: ${result.sourcesSucceeded}/${result.sourcesQueried} '
          'answered | quotes: ${result.report.count}');

      for (final q in result.report.quotes) {
        // ignore: avoid_print
        print('    ${q.toman.toString().padLeft(13)} تومان  '
            '${q.sourceName.padRight(9)} ${q.modelLabel}');
        // ignore: avoid_print
        print('        ${q.sourceUrl}');
      }
      if (result.error != null) {
        // ignore: avoid_print
        print('    error: ${result.error}');
      }

      // The crawler must never exceed the cap, and any quote it returns must
      // be a plausible تومان figure with a link the user can open. Assert via
      // the same `plausibleToman` the crawler filters with, so the test can
      // never drift from the filter's inclusive bounds.
      expect(result.report.count, lessThanOrEqualTo(16));
      for (final q in result.report.quotes) {
        expect(plausibleToman(q.toman), isTrue,
            reason: 'implausible quote ${q.toman} from ${q.sourceName}');
        expect(q.sourceUrl, startsWith('http'));
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
