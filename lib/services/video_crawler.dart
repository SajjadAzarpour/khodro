import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/car.dart';
import '../models/video.dart';
import 'price_sources.dart' show defaultHeaders;

/// Outcome of a runtime video crawl.
class VideoResult {
  const VideoResult({required this.clips, this.error});

  final List<VideoClip> clips;
  final String? error;

  bool get isEmpty => clips.isEmpty;
}

/// Finds Persian video analyses of a car on Iranian video sites.
///
/// Aparat is the only source crawled: it is Iran's largest video host, its
/// search API is public JSON, and every result carries a direct HLS manifest
/// URL — so clips play inside the app through a native player instead of a
/// browser. Other Persian car channels publish reviews on Aparat too, so one
/// source covers the whole ecosystem.
///
/// Mirrors [PriceCrawler]'s constraints: a hard per-request timeout, a brief
/// cache so re-opening a car is instant, and a query fallback chain (review
/// phrase first, bare model name second).
///
/// The cache holds the full candidate pool; the visible picks are drawn
/// randomly per source site on every [fetch], so re-opening a car shows a
/// fresh set even though the underlying search is cached.
class VideoCrawler {
  VideoCrawler({
    this.timeout = const Duration(seconds: 12),
    this.perSource = 3,
    this.poolSize = 30,
    Random? random,
  }) : _random = random ?? Random();

  final Duration timeout;

  /// How many clips to show from each source site (Aparat today).
  final int perSource;

  /// How many relevant candidates to keep per car in the pool.
  final int poolSize;

  final Random _random;

  static const Duration cacheTtl = Duration(minutes: 30);
  static final Map<String, _CacheEntry> _cache = {};

  Future<VideoResult> fetch(Car car, {bool force = false}) async {
    final key = car.id;
    final cached = _cache[key];
    final VideoResult pool;
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.at) < cacheTtl) {
      pool = cached.result;
    } else {
      pool = await _crawl(car);
      // An empty result due to network failure is not cached — next open
      // retries. An empty-but-reachable result is cached so offline models
      // don't re-hit Aparat every time the sheet opens.
      if (!pool.isEmpty || pool.error == null) {
        _cache[key] = _CacheEntry(pool, DateTime.now());
      }
    }
    // Selection happens fresh every call: same pool, different three.
    return VideoResult(clips: pick(pool.clips), error: pool.error);
  }

  /// Up to [perSource] random clips from each source site in the pool.
  ///
  /// Analyses are drawn first: the pool is score-sorted, so the random draw
  /// happens among the analysis-tagged clips and only falls through to plain
  /// model-name mentions when a site has fewer reviews than slots.
  List<VideoClip> pick(List<VideoClip> pool) {
    if (pool.isEmpty) return const [];
    final bySource = <String, List<VideoClip>>{};
    for (final clip in pool) {
      bySource.putIfAbsent(clip.sourceName, () => []).add(clip);
    }
    final out = <VideoClip>[];
    for (final group in bySource.values) {
      final analyses = group.where((c) => c.analysisScore > 0).toList();
      final rest = group.where((c) => c.analysisScore == 0).toList();
      // Shuffle inside each tier so "3 random" still varies per sheet open.
      final picked = [...[...analyses]..shuffle(_random), ...[...rest]..shuffle(_random)]
          .take(perSource)
          .toList();
      // Dart's sort is stable, so this keeps the random order within each
      // tier while pinning the analyses to the top of the section.
      picked.sort((a, b) => b.analysisScore.compareTo(a.analysisScore));
      out.addAll(picked);
    }
    return out;
  }

  static void clearCache() => _cache.clear();

  Future<VideoResult> _crawl(Car car) async {
    var reachable = false;
    for (final query in queriesFor(car)) {
      final body = await _get(query);
      if (body == null) continue;
      reachable = true;
      final clips = parseAparatSearch(body, car: car);
      if (clips.isNotEmpty) {
        return VideoResult(clips: clips.take(poolSize).toList());
      }
    }
    return VideoResult(
      clips: const [],
      error: reachable ? null : 'اتصال به آپارات برقرار نشد',
    );
  }

  /// Search phrases tried, most analysis-flavoured first.
  ///
  /// "تارا بررسی" surfaces review videos; the bare name catches channels
  /// that title films without the keyword.
  ///
  /// Public for tests — the ZWNJ stripping is load-bearing and silently
  /// regressions cost whole models their video section.
  List<String> queriesFor(Car car) {
    final out = <String>[];
    final brand = car.brandRaw.isNotEmpty ? car.brandRaw : car.brand;
    final shortName = _stripBrandPrefix(car.name.trim(), brand);
    final base = shortName.isNotEmpty ? shortName : car.name.trim();
    if (base.isEmpty) return out;

    // Aparat's search tokenizer silently matches nothing on ZWNJ: "ام‌وی‌ام"
    // returns zero while "ام وی ام" (and even bare "ام‌وی‌ام"-as-typed with
    // spaces) returns dozens. Search-space the half-spaces out of queries.
    String q(String text) =>
        text.replaceAll('\u200c', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    out.add(q('$base بررسی'));
    if (base != car.name.trim()) out.add(q('${car.name.trim()} بررسی'));
    out.add(q(base));
    return out.toSet().toList();
  }

  static String _stripBrandPrefix(String name, String brand) {
    final foldedBrand = _fold(brand);
    if (foldedBrand.isEmpty) return name;

    final words = name.split(RegExp(r'\s+'));
    var consumed = 0;
    final accumulated = StringBuffer();
    for (final word in words) {
      accumulated.write(_fold(word));
      consumed++;
      if (accumulated.toString() == foldedBrand) {
        return words.skip(consumed).join(' ').trim();
      }
      if (accumulated.length >= foldedBrand.length) break;
    }
    return name;
  }

  Future<String?> _get(String query) async {
    // Aparat (behind its CDN) intermittently drops the response mid-stream on
    // this network — an early `Connection closed while receiving data`.
    // A couple of quick retries turn that flaky endpoint into a reliable one.
    for (var attempt = 0; attempt < 3; attempt++) {
      final body = await _getOnce(query);
      if (body != null) return body;
    }
    return null;
  }

  Future<String?> _getOnce(String query) async {
    final uri = Uri.https('www.aparat.com', '/api/fa/v1/video/video/search', {
      'text': query,
    });
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = defaultHeaders['User-Agent'];
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set('Accept', 'application/json');
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) return null;
      // Must `await` inside the try: returning the future unawaited lets its
      // errors escape the catch below and blow up the whole fetch.
      return await response.transform(utf8.decoder).join().timeout(timeout);
    } catch (_) {
      // Timeout, DNS failure, TLS error — retry, and if all fail this
      // source simply "has nothing to say".
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Parses an Aparat search JSON body into clips relevant to [car].
  ///
  /// The response is a JSON:API-style document: one "Row" listing video ids
  /// under `relationships`, with full video objects in the top-level
  /// `included` array. Rows are filtered against the model's words so an
  /// Aparat result set polluted by a near-name (e.g. searching "تارا" and
  /// getting unrelated uploads) doesn't leak into the sheet.
  static List<VideoClip> parseAparatSearch(String body, {required Car car}) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      return const [];
    }
    if (decoded is! Map<String, dynamic>) return const [];

    final included = decoded['included'];
    if (included is! List) return const [];

    // Order matters: Aparat ranks by relevance. Walk the row's id list when
    // present and fall back to document order.
    final byId = <String, Map<String, dynamic>>{};
    for (final e in included.whereType<Map<String, dynamic>>()) {
      if (e['type'] != 'Video') continue;
      final id = '${e['id']}';
      final attrs = e['attributes'];
      if (attrs is Map<String, dynamic>) byId[id] = attrs;
    }

    final orderedIds = <String>[];
    final data = decoded['data'];
    if (data is List) {
      for (final row in data.whereType<Map<String, dynamic>>()) {
        final rel = row['relationships'];
        if (rel is! Map) continue;
        final videos = rel['video'];
        if (videos is! Map) continue;
        final vids = videos['data'];
        if (vids is! List) continue;
        for (final v in vids.whereType<Map<String, dynamic>>()) {
          if (v['type'] == 'Video') orderedIds.add('${v['id']}');
        }
      }
    }
    if (orderedIds.isEmpty) orderedIds.addAll(byId.keys);

    final mustMatch = _modelTokens(car);
    final seen = <String>{};
    final byScore = <int, List<VideoClip>>{};
    for (final id in orderedIds) {
      final attrs = byId[id];
      if (attrs == null) continue;
      final clip = VideoClip.fromAparatJson(attrs);
      if (clip.uid.isEmpty || clip.hlsUrl.isEmpty) continue;
      if (!seen.add(clip.uid)) continue;
      if (!_isRelevant(clip.title, mustMatch)) continue;
      final score = _analysisScore(clip.title);
      // Search results for a model name are polluted by accessory/repair/sale
      // uploads ("نصب چراغ تارا", "خرید موتور …") and game recordings titled
      // "تست … در بازی". Hard markers disqualify even with analysis
      // keywords; soft ones only disqualify score-0 titles, so a genuine
      // "بررسی …" never gets dropped for one stray word.
      if (_isHardOffTopic(clip.title)) continue;
      if (score == 0 && _isOffTopic(clip.title)) continue;
      (byScore[score] ??= <VideoClip>[]).add(clip.copyWithScore(score));
    }
    // Reviews first, Aparat's own relevance order preserved within a tier (a
    // plain score-sort is not stable), so the cached pool that [pick] draws
    // from is already analysis-weighted.
    final scores = byScore.keys.toList()..sort((a, b) => b.compareTo(a));
    final out = <VideoClip>[];
    for (final s in scores) {
      out.addAll(byScore[s]!);
    }
    return out;
  }

  /// Title words that read as an actual analysis/review. Substrings are
  /// chosen so both Persian and Arabic letter variants (ی/ي, ک/ك) match
  /// through the folding in [_fold].
  static const List<String> _analysisWords = [
    'بررس', // بررسی / بررسي
    'باکس', 'آنباک', 'انباک', 'پکس', // آنباکس / آنپکس
    'تست',
    'رانندگ', // رانندگی / رانندگي
    'نقد',
    'معرف', // معرفی / معرفي
    'مشخصات',
    'مقایسه', 'مقايسه',
    'اسپک', 'امکانات',
    'سوار', 'دریافت', 'دريافت',
    'آزمایش', 'آزمايش', 'تجربه',
  ];

  /// Title words marking install/repair/parts/sale content. Off-topic only
  /// disqualifies titles that carry no analysis keyword, so a genuine
  /// "بررسی …" that mentions a part as topic survives. Each marker is
  /// written as a prefix-safe substring so the ی/ي و ک/ك spelling variants
  /// of the *start* of a word still match after folding (ک itself is not
  /// folded, so words beginning with ک/گ keep their full form).
  static const List<String> _offTopicWords = [
    'نمایندگ', 'نمايندگ',
    'تعمیر', 'تعمير', 'ترمیم', 'ترميم',
    'تعویض', 'تعويض',
    'خراب', 'رفع', 'نقض',
    'فروش', 'اجاره', 'حراج', 'قرعه', 'ستوک',
    'موزش', // آموزش / اموزش
    'نستا', // اینستا / اينستا
    'رینگ', 'رينگ', 'لنت', 'تسمه', 'فیلتر', 'فيلتر',
    'کارواش',
    'گارانتی', 'گارانتي',
    'قسط', 'اقساط',
    'بدنه', 'لازمی', 'لازمي',
    'تیونینگ', 'تينينگ',
    'موتور',
  ];

  /// Positive score: how many analysis-flavoured keywords the title carries.
  static int _analysisScore(String title) {
    final folded = _fold(title);
    var score = 0;
    for (final word in _analysisWords) {
      if (folded.contains(_fold(word))) score++;
    }
    return score;
  }

  static bool _isOffTopic(String title) {
    final folded = _fold(title);
    return _offTopicWords.any((w) => folded.contains(_fold(w)));
  }

  /// Markers that disqualify a title *even with* analysis keywords: game
  /// recordings ("تست و بررسی … در بازی"), accessory installs ("نصب چراغ"),
  /// and part-only pieces ("کلاچ کولر | معرفی"). These are never car
  /// analyses no matter how the uploader titled them.
  static const List<String> _hardOffTopicWords = [
    'نصب',
    'بازی', 'بازي',
    'ماکت',
    'کلاچ',
    'چراغ',
    'تلمبات',
    'پدال',
    'شمع',
    'لوازم',
  ];

  static bool _isHardOffTopic(String title) {
    final folded = _fold(title);
    return _hardOffTopicWords.any((w) => folded.contains(_fold(w)));
  }

  /// The words that identify the model, brand excluded; digits normalised so
  /// "پژو ۲۰۷" matches titles written "207".
  static List<String> _modelTokens(Car car) {
    final brandTokens = <String>{
      ..._foldTokens(car.brand),
      ..._foldTokens(car.brandRaw),
    };
    return _foldTokens(car.name).where((t) => !brandTokens.contains(t)).toList();
  }

  static List<String> _foldTokens(String text) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      final fi = fa.indexOf(ch);
      final ai = ar.indexOf(ch);
      if (fi >= 0) {
        b.write(fi);
      } else if (ai >= 0) {
        b.write(ai);
      } else {
        b.write(ch);
      }
    }
    return b.toString()
        .split(RegExp(r'[\s/،()\-_.]+'))
        .map((w) => _fold(w))
        .where((t) => t.length >= 2)
        .toList();
  }

  static String _fold(String input) => input
      .replaceAll('\u200c', '')
      .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
      .replaceAll(RegExp(r'[\s\-_./\\:؛()\[\]،]'), '')
      .toLowerCase();

  static bool _isRelevant(String title, List<String> mustMatch) {
    if (mustMatch.isEmpty) return title.isNotEmpty;
    // The title gets the same digit normalisation as the tokens: Aparat
    // titles mix Persian and Latin numerals for the same model ("۲۰۷"/"207").
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    final latinTitle = StringBuffer();
    for (final rune in title.runes) {
      final ch = String.fromCharCode(rune);
      final fi = fa.indexOf(ch);
      latinTitle.write(fi >= 0 ? '$fi' : ch);
    }
    final foldedTitle = _fold(latinTitle.toString());
    return mustMatch.any((t) => foldedTitle.contains(t));
  }
}

class _CacheEntry {
  const _CacheEntry(this.result, this.at);

  final VideoResult result;
  final DateTime at;
}
