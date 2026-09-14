/// Focused diagnostic for the bama two-hop path.
///
/// Run: flutter test test/bama_diag_test.dart --tags live
@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/services/price_crawler.dart';
import 'package:khodro/services/price_source_registry.dart';

void main() {
  test('bama hops', () async {
    final bama = runtimePriceSources.firstWhere((s) => s.id == 'bama');
    // ignore: avoid_print
    print('bama two-stage: ${bama.isTwoStage} argKind=${bama.argKind}');

    // 1. Does the slug resolver produce anything?
    final slugs = bamaSlugsFor('Iran Khodro', 'ایران‌خودرو', 'ایران‌خودرو تارا');
    // ignore: avoid_print
    print('slugs: $slugs');
    expect(slugs, isNotEmpty);

    // 2. Does the model page return 200?
    final crawler = PriceCrawler(timeout: const Duration(seconds: 25));
    final car = Car(
      id: 'x',
      name: 'ایران‌خودرو تارا',
      brand: 'Iran Khodro',
      brandRaw: 'ایران‌خودرو',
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

    final result = await crawler.fetch(car, force: true);
    // ignore: avoid_print
    print('sources: ${result.sourcesSucceeded}/${result.sourcesQueried}');
    for (final q in result.report.quotes) {
      // ignore: avoid_print
      print('  ${q.toman} | ${q.sourceName} | ${q.modelLabel}');
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
