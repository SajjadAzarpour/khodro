@Tags(['live'])
library;

import 'dart:io';

import 'package:flutter/foundation.dart' show ByteData;
import 'package:flutter/services.dart' show CachingAssetBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:khodro/models/car.dart';
import 'package:khodro/services/price_crawler.dart';

class _FileAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final path = key.startsWith('assets/') ? key : 'assets/$key';
    final bytes = await File(path).readAsBytes();
    return ByteData.view(bytes.buffer);
  }
}

void main() {
  test('all sources return quotes for real cars', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null; // flutter_test blocks real sockets by default
    final repo = await CarRepository.load(bundle: _FileAssetBundle());
    final cars = repo.cars
        .where((c) =>
            ['ام‌وی‌ام X55 پرو', 'سوزوکی گرند ویتارا', 'ایران‌خودرو تارا']
                .contains(c.name))
        .toList();
    expect(cars, hasLength(3));

    final crawler = PriceCrawler(timeout: const Duration(seconds: 15));
    for (final car in cars) {
      final res = await crawler.fetch(car, force: true);
      // ignore: avoid_print
      print('\n===== ${car.name} =====');
      // ignore: avoid_print
      print('  ${res.sourcesSucceeded}/${res.sourcesQueried} sites answered');
      final bySrc = <String, int>{};
      for (final q in res.report.quotes) {
        bySrc[q.sourceName] = (bySrc[q.sourceName] ?? 0) + 1;
      }
      // ignore: avoid_print
      print('  per source: $bySrc');
      for (final q in res.report.quotes.take(4)) {
        // ignore: avoid_print
        print('    - ${q.sourceName}: ${q.toman} | ${q.modelLabel}');
      }
      expect(res.sourcesSucceeded, greaterThanOrEqualTo(5));
      expect(res.report.quotes, isNotEmpty);
    }
  }, timeout: const Timeout(Duration(minutes: 6)));
}
