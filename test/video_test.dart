import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:khodro/widgets/car_video_section.dart';
import 'package:khodro/widgets/motion.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/models/video.dart';
import 'package:khodro/services/video_crawler.dart';

Car _car({
  String id = 'Iran_Khodro_Tara',
  String name = 'ایران‌خودرو تارا',
  String brand = 'Iran Khodro',
  String brandRaw = 'ایران‌خودرو',
}) => Car.fromJson({
  'id': id,
  'name': name,
  'brand': brand,
  'brandRaw': brandRaw,
  'body': 'sedan',
  'bodyRaw': 'سدان',
  'market': 'domestic',
  'statusRaw': '',
  'fuel': 'petrol',
  'description': '',
  'note': '',
  'sources': <String>[],
  'image': null,
});

/// Builds an Aparat-shaped search document from (id,title) pairs.
String _aparatJson(List<(String, String)> videos, {bool withRow = true}) {
  final included = [
    for (final (id, title) in videos)
      {
        'type': 'Video',
        'id': id,
        'attributes': {
          'uid': 'u$id',
          'title': title,
          'sender_name': 'کانال $id',
          'hls_link':
              'https://www.aparat.com/video/hls/manifest/videohash/u$id/f/x.m3u8?k=abc',
          'medium_poster': 'https://cdn/poster-$id.jpg',
          'duration': '1250',
          'visit_cnt': '۲۴ هزار',
          'sdate': '۲ هفته پیش',
        },
      },
  ];
  final doc = <String, dynamic>{'included': included};
  if (withRow) {
    doc['data'] = [
      {
        'type': 'Row',
        'relationships': {
          'video': {
            'data': [
              for (final (id, _) in videos) {'type': 'Video', 'id': id},
            ],
          },
        },
      },
    ];
  }
  return jsonEncode(doc);
}

class _TestVideoController extends VideoPlayerController {
  _TestVideoController() : super.asset('test-video');

  @override
  Future<void> initialize() async {
    value = const VideoPlayerValue(
      duration: Duration(minutes: 1),
      size: Size(640, 360),
      isInitialized: true,
    );
  }

  @override
  Future<void> play() async {
    value = value.copyWith(isPlaying: true);
  }
}

void main() {
  testWidgets('runtime playback errors appear after controls hide', (
    tester,
  ) async {
    final controller = _TestVideoController();
    final clip = VideoClip.fromAparatJson({
      'uid': 'test',
      'title': 'بررسی تارا',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: CarVideoPlayerScreen(clip: clip, controller: controller),
      ),
    );
    await tester.pump();
    expect(find.byType(VideoPlayer), findsOneWidget);
    final controlsChrome = find.byType(MotionChrome).last;
    expect(
      motionDuration(tester.element(controlsChrome), MotionDurations.quick),
      MotionDurations.quick,
    );
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: controlsChrome,
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity,
      1,
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 90));

    final chrome = tester.widgetList<MotionChrome>(find.byType(MotionChrome));
    expect(chrome, hasLength(2));
    expect(chrome.every((item) => !item.visible), isTrue);
    final controlsFade = tester.widget<FadeTransition>(
      find.descendant(
        of: controlsChrome,
        matching: find.byType(FadeTransition),
      ),
    );
    expect(controlsFade.opacity.value, greaterThan(0));
    expect(controlsFade.opacity.value, lessThan(1));
    expect(
      tester
          .widget<IgnorePointer>(
            find
                .ancestor(
                  of: find.byType(Slider),
                  matching: find.byType(IgnorePointer),
                )
                .first,
          )
          .ignoring,
      isTrue,
    );

    await tester.pump(const Duration(milliseconds: 110));
    expect(
      tester
          .widget<FadeTransition>(
            find.descendant(
              of: controlsChrome,
              matching: find.byType(FadeTransition),
            ),
          )
          .opacity
          .value,
      0,
    );

    controller.value = const VideoPlayerValue.erroneous('Stream interrupted');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.text('پخش این ویدیو ممکن نشد. ممکن است لینک عوض شده باشد.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(VideoPlayer), findsNothing);
    expect(
      tester.widget<MotionChrome>(find.byType(MotionChrome)).visible,
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('VideoClip.fromAparatJson', () {
    test('strips the expiring key param from the hls url', () {
      final clip = VideoClip.fromAparatJson({
        'uid': 'q1756tp',
        'title': 'بررسی تارا',
        'hls_link':
            'https://www.aparat.com/video/hls/manifest/videohash/q1756tp/f/q1756tp.m3u8?k=df8d9',
      });
      expect(
        clip.hlsUrl,
        'https://www.aparat.com/video/hls/manifest/videohash/q1756tp/f/q1756tp.m3u8',
      );
      expect(clip.watchUrl, 'https://www.aparat.com/v/q1756tp');
      expect(clip.sourceName, 'آپارات');
    });

    test('duration label formats minutes and hours', () {
      VideoClip clip(String seconds) =>
          VideoClip.fromAparatJson({'uid': 'x', 'duration': seconds});
      expect(clip('1250').durationLabel, '20:50');
      expect(clip('3725').durationLabel, '1:02:05');
      expect(clip('0').durationLabel, '');
    });
  });

  group('VideoCrawler.parseAparatSearch', () {
    final tara = _car();

    test('keeps clips whose title mentions the model word', () {
      final body = _aparatJson([
        ('1', 'تست و بررسی تارا ایران خودرو'),
        ('2', 'بررسی تارا اتوماتیک V4'),
      ]);
      final clips = VideoCrawler.parseAparatSearch(body, car: tara);
      expect(clips.map((c) => c.uid), ['u1', 'u2']);
    });

    test('drops videos about a different model', () {
      final body = _aparatJson([('1', 'بررسی دنا پلاس'), ('2', 'تست ۲۰۷i')]);
      expect(VideoCrawler.parseAparatSearch(body, car: tara), isEmpty);
    });

    test('matches model digits written in Latin in the title', () {
      final peugeot = _car(
        id: 'Iran_Khodro_207',
        name: 'ایران‌خودرو پژو ۲۰۷',
        brandRaw: 'ایران‌خودرو',
        brand: 'Iran Khodro',
      );
      final body = _aparatJson([('1', 'بررسی پژو 207 سقف شیشه‌ای')]);
      final clips = VideoCrawler.parseAparatSearch(body, car: peugeot);
      expect(clips.single.uid, 'u1');
    });

    test('falls back to included order when the row is absent', () {
      final body = _aparatJson([
        ('1', 'تارا اتوماتیک'),
        ('2', 'بررسی کامل تارا'),
      ], withRow: false);
      final clips = VideoCrawler.parseAparatSearch(body, car: tara);
      expect(clips.length, 2);
    });

    test('survives a non-JSON body', () {
      expect(
        VideoCrawler.parseAparatSearch('<html>blocked</html>', car: tara),
        isEmpty,
      );
    });

    test(
      'drops install/repair/sale noise that carries no analysis keyword',
      () {
        final body = _aparatJson([
          ('1', 'نصب لوازم جانبی تارا'),
          ('2', 'فروش تارا کارکرده'),
          ('3', 'بررسی کامل تارا'),
          ('4', 'تست رانندگی تارا اتوماتیک'),
        ]);
        final clips = VideoCrawler.parseAparatSearch(body, car: tara);
        expect(clips.map((c) => c.uid).toSet(), {'u3', 'u4'});
      },
    );

    test('a review that merely mentions a part word is not dropped', () {
      final body = _aparatJson([
        ('1', 'بررسی تیونینگ و رنگ تارا'),
        ('2', 'معرفی موتور و گیربکس تارا'),
      ]);
      final clips = VideoCrawler.parseAparatSearch(body, car: tara);
      expect(clips.map((c) => c.uid).toSet(), {'u1', 'u2'});
    });

    test('analysis-heavy titles are sorted ahead of plain mentions', () {
      final body = _aparatJson([
        ('1', 'تارا اتوماتیک'), // no keyword: kept, lowest tier
        ('2', 'بررسی تارا V4'), // one keyword
        ('3', 'تست و بررسی و رانندگی تارا'), // three keywords
      ]);
      final clips = VideoCrawler.parseAparatSearch(body, car: tara);
      expect(clips.map((c) => c.analysisScore), [3, 1, 0]);
    });

    test('game recordings and accessory installs drop even with keywords', () {
      // Live-reported noise: "تست … در بازی" and "کلاچ کولر | معرفی" —
      // hard markers disqualify regardless of analysis keywords.
      final body = _aparatJson([
        ('1', 'تست و بررسی ویتارا در بازی پارکینگ حرفه ای ۲'),
        ('2', 'کلاچ کولر ویتارا | معرفی، عملکرد و نکات خرید'),
        ('3', 'بررسی ویژگی های گرند ویتارا'),
      ]);
      final clips = VideoCrawler.parseAparatSearch(
        body,
        car: _car(
          id: 'Suzuki_Grand_Vitara',
          name: 'سوزوکی گرند ویتارا',
          brand: 'Suzuki',
          brandRaw: 'سوزوکی',
        ),
      );
      expect(clips.map((c) => c.uid), ['u3']);
    });
  });

  group('VideoCrawler.pick', () {
    VideoClip clip(String uid, {String source = 'آپارات'}) =>
        VideoClip.fromAparatJson({
          'uid': uid,
          'title': 'بررسی تارا $uid',
          'hls_link': 'https://a/$uid.m3u8',
        }).copyWithSource(source);

    test('caps each source at perSource clips', () {
      final crawler = VideoCrawler(perSource: 3);
      final pool = [for (var i = 0; i < 10; i++) clip('a$i')];
      expect(crawler.pick(pool), hasLength(3));
    });

    test('takes perSource from every distinct source site', () {
      final crawler = VideoCrawler(perSource: 3);
      final pool = [
        for (var i = 0; i < 8; i++) clip('ap$i'),
        for (var i = 0; i < 8; i++) clip('tl$i', source: 'تلوبیون'),
      ];
      final picked = crawler.pick(pool);
      expect(picked, hasLength(6));
      expect(picked.where((c) => c.sourceName == 'آپارات'), hasLength(3));
      expect(picked.where((c) => c.sourceName == 'تلوبیون'), hasLength(3));
    });

    test('selection varies between calls but stays inside the pool', () {
      final pool = [for (var i = 0; i < 10; i++) clip('u$i')];
      final crawler = VideoCrawler(perSource: 3);
      final first = crawler.pick(pool).map((c) => c.uid).toSet();
      // With 10C3 = 120 combinations, the same trio twice in a row is
      // possible but unlikely; the contract that matters is membership.
      for (var run = 0; run < 10; run++) {
        for (final uid in crawler.pick(pool).map((c) => c.uid)) {
          expect(pool.map((c) => c.uid), contains(uid));
        }
      }
      expect(first, hasLength(3));
    });

    test('empty pool yields no clips', () {
      expect(VideoCrawler().pick(const []), isEmpty);
    });
  });

  group('VideoCrawler.queriesFor', () {
    test('replaces ZWNJ half-spaces with real spaces', () {
      // Aparat's search matches nothing on ZWNJ, so queries must be folded
      // to plain spaces. Verified live: "ام وی ام X55 پرو" returns dozens of
      // clips while the ZWNJ form returns zero.
      final mvm = _car(
        id: 'MVM_X55_Pro',
        name: 'ام‌وی‌ام X55 پرو',
        brand: 'MVM',
        brandRaw: 'MVM',
      );
      final queries = VideoCrawler().queriesFor(mvm);
      expect(queries, isNotEmpty);
      for (final q in queries) {
        expect(q.contains('\u200c'), isFalse, reason: 'ZWNJ survived in "$q"');
      }
      expect(queries, contains('ام وی ام X55 پرو'));
    });

    test('strips the brand prefix and keeps the review-suffixed form', () {
      final tara = _car(); // ایران‌خودرو تارا / ایران‌خودرو
      final queries = VideoCrawler().queriesFor(tara);
      expect(queries, contains('تارا بررسی'));
      expect(queries.first.contains('\u200c'), isFalse);
    });
  });
}
