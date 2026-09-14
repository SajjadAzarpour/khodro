import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/services/article_crawler.dart';

Car _car({
  String id = 'Suzuki_Grand_Vitara',
  String name = 'سوزوکی گرند ویتارا',
}) =>
    Car.fromJson({
      'id': id,
      'name': name,
      'brand': 'Suzuki',
      'brandRaw': 'سوزوکی',
      'body': 'suv',
      'bodyRaw': 'شاسی‌بلند',
      'market': 'discontinued',
      'statusRaw': '',
      'fuel': 'petrol',
      'description': '',
      'note': '',
      'sources': <String>[],
      'image': null,
    });

String _wikiJson(List<(String, String)> pages) => jsonEncode({
      'query': {
        'pages': {
          for (final (id, extract) in pages)
            id: {'title': 'مقاله $id', 'extract': extract},
        },
      },
    });

void main() {
  group('ArticleCrawler.parseWikiSearch', () {
    test('returns paragraphs above the length floor', () {
      final body = _wikiJson([
        (
          '1',
          'گرند ویتارا خودرویی است که از سال ۱۹۸۸ تاکنون در ژاپن تولید می‌شود '
              'و در ایران نیز مونتاژ شده است.\n\n'
              'نسل دوم آن با نام گرند ویتارا عرضه شد و در کلاس اس‌یووی کوچک قرار دارد.',
        ),
      ]);
      final article = ArticleCrawler.parseWikiSearch(body);
      expect(article.paragraphs, hasLength(2));
      expect(article.sourceLabel, 'ویکی‌پدیای فارسی');
    });

    test('short stub paragraphs are dropped', () {
      final body = _wikiJson([
        ('1', 'تاریخ.\n\nاین یک معرفی کامل از خودروی مورد بحث است که ادامه دارد.'),
      ]);
      final article = ArticleCrawler.parseWikiSearch(body);
      expect(article.paragraphs, hasLength(1));
    });

    test('disambiguation stubs yield no article', () {
      final body = _wikiJson([
        (
          '1',
          'تارا ممکن است به یکی از موارد زیر اشاره داشته باشد: تارا ایران‌خودرو، '
              'تارا اسب، تارا (اهرم‌های کهن).',
        ),
      ]);
      expect(ArticleCrawler.parseWikiSearch(body).isEmpty, isTrue);
    });

    test('no pages / garbage yields empty article', () {
      expect(ArticleCrawler.parseWikiSearch('{}').isEmpty, isTrue);
      expect(ArticleCrawler.parseWikiSearch('not json').isEmpty, isTrue);
    });

    test('_car id maps to a Latin search form', () {
      // The English fallback searches "Suzuki Grand Vitara" built from the id.
      expect(_car().id.replaceAll('_', ' '), 'Suzuki Grand Vitara');
    });
  });
}
