import 'package:flutter_test/flutter_test.dart';
import 'package:khodro/services/gallery_crawler.dart';

void main() {
  group('GalleryCrawler.parseCommons', () {
    test('keeps raster image files with thumbs, skips non-images', () {
      const body = '''
      {"query":{"pages":{
        "1":{"title":"File:a.jpg","imageinfo":[{"mime":"image/jpeg","thumburl":"https://up/a-thumb.jpg","url":"https://up/a.jpg"}]},
        "2":{"title":"File:b.png","imageinfo":[{"mime":"image/png","thumburl":"https://up/b-thumb.png","url":"https://up/b.png"}]},
        "3":{"title":"File:x.gif","imageinfo":[{"mime":"image/gif","thumburl":"https://up/x.gif"}]},
        "4":{"title":"File:y.svg","imageinfo":[{"mime":"image/svg+xml","thumburl":"https://up/y.png"}]},
        "5":{"title":"File:no-info.jpg"}
      }}}
      ''';
      final images = GalleryCrawler.parseCommons(body);
      expect(images.map((i) => i.thumbUrl), [
        'https://up/a-thumb.jpg',
        'https://up/b-thumb.png',
      ]);
      expect(images.first.title, 'a.jpg');
    });

    test('falls back to full url when thumburl is missing', () {
      const body = '''
      {"query":{"pages":{
        "1":{"title":"File:only.jpg","imageinfo":[{"mime":"image/jpg","url":"https://up/only.jpg"}]}
      }}}
      ''';
      final images = GalleryCrawler.parseCommons(body);
      expect(images.single.thumbUrl, 'https://up/only.jpg');
    });

    test('dedupes identical urls', () {
      const body = '''
      {"query":{"pages":{
        "1":{"title":"File:s.jpg","imageinfo":[{"mime":"image/jpeg","thumburl":"https://up/s.jpg"}]},
        "2":{"title":"File:s2.jpg","imageinfo":[{"mime":"image/jpeg","thumburl":"https://up/s.jpg"}]}
      }}}
      ''';
      expect(GalleryCrawler.parseCommons(body), hasLength(1));
    });

    test('garbage and empty payloads yield no images', () {
      expect(GalleryCrawler.parseCommons('not json'), isEmpty);
      expect(GalleryCrawler.parseCommons('{}'), isEmpty);
      expect(GalleryCrawler.parseCommons('{"query":{}}'), isEmpty);
    });

    test('real commons payload has usable entries', () {
      // Shape checked against a live commons.wikimedia.org response.
      const body = '''
      {"query":{"pages":{
        "67817838":{"title":"File:2008 Suzuki Grand Vitara 3-door blue rear.jpg",
          "imageinfo":[{"mime":"image/jpeg",
            "thumburl":"https://upload.wikimedia.org/wikipedia/commons/thumb/a/ab/2008_Suzuki_Grand_Vitara_3-door_blue_rear.JPG/800px-2008_Suzuki_Grand_Vitara_3-door_blue_rear.JPG",
            "url":"https://upload.wikimedia.org/wikipedia/commons/a/ab/2008_Suzuki_Grand_Vitara_3-door_blue_rear.JPG"}]}
      }}}
      ''';
      final images = GalleryCrawler.parseCommons(body);
      expect(images.single.thumbUrl, contains('800px-'));
      expect(
        images.single.title,
        '2008 Suzuki Grand Vitara 3-door blue rear.jpg',
      );
    });
  });
}
