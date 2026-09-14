import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/car.dart';
import 'price_sources.dart' show defaultHeaders;

/// Persian encyclopedic text about a model, from a Wikipedia crawl.
class CarArticle {
  const CarArticle({
    required this.title,
    required this.paragraphs,
    this.sourceLabel = 'ویکی‌پدیای فارسی',
  });

  /// Article title as resolved, e.g. "سوزوکی گرند ویتارا".
  final String title;

  /// Prose paragraphs, longest-first irrelevant filler removed upstream.
  final List<String> paragraphs;

  /// Attribution line shown under the text.
  final String sourceLabel;

  bool get isEmpty => paragraphs.isEmpty;
}

/// Fetches the model's encyclopedic introduction so the "معرفی و تحلیل"
/// block carries real detail instead of the catalog's one-liners.
///
/// Fallback chain:
/// 1. **fa.wikipedia** — prose in Persian as-is (searched by the model's
///    Persian name first, then its Latin id).
/// 2. **en.wikipedia + machine translation** — the English lead section
///    (plain API, no consent walls) translated to Persian in chunks via the
///    free MyMemory endpoint.
/// 3. The caller keeps the catalog text when both miss; [fetch] then returns
///    an empty article.
///
/// Mirrors [VideoCrawler]'s constraints: timeout-guarded requests, retries
/// against dropped connections, and a long-lived memo cache per car.
class ArticleCrawler {
  ArticleCrawler({this.timeout = const Duration(seconds: 12)});

  final Duration timeout;

  static const Duration cacheTtl = Duration(days: 7);
  static final Map<String, _CacheEntry> _cache = {};

  /// Persian prose paragraphs plus the attribution line to display.
  Future<CarArticle> fetch(Car car, {bool force = false}) async {
    final key = car.id;
    final cached = _cache[key];
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.at) < cacheTtl) {
      return cached.article;
    }

    final article = await _crawl(car);
    // Only successful lookups are cached; a miss (offline, or no article
    // for this model) is retried the next time the sheet opens.
    if (!article.isEmpty) {
      _cache[key] = _CacheEntry(article, DateTime.now());
    }
    return article;
  }

  static void clearCache() => _cache.clear();

  Future<CarArticle> _crawl(Car car) async {
    // 1. Persian Wikipedia.
    for (final query in _queriesFor(car)) {
      final body = await _get('fa.wikipedia.org', {'gsrsearch': query});
      if (body == null) continue;
      final article = parseWikiSearch(body);
      if (!article.isEmpty) return article;
    }

    // 2. English Wikipedia lead → machine translation.
    final latin = car.id.replaceAll('_', ' ').trim();
    if (latin.isNotEmpty) {
      final body = await _get('en.wikipedia.org', {
        'gsrsearch': latin,
        'exintro': '1',
      });
      if (body != null) {
        final article = parseWikiSearch(body);
        if (!article.isEmpty) {
          final translated = await _translateParagraphs(article.paragraphs);
          if (translated.isNotEmpty) {
            return CarArticle(
              title: article.title,
              paragraphs: translated,
              sourceLabel: 'ویکی‌پدیای انگلیسی (ترجمه ماشینی)',
            );
          }
        }
      }
    }

    return const CarArticle(title: '', paragraphs: []);
  }

  /// Translates each English paragraph, keeping the Persian lead of the
  /// source language visible. MyMemory caps requests at 500 chars, so long
  /// paragraphs are split at sentence boundaries first.
  Future<List<String>> _translateParagraphs(List<String> paragraphs) async {
    final out = <String>[];
    for (final para in paragraphs.take(3)) {
      final buffer = StringBuffer();
      for (final chunk in _chunks(para)) {
        final translated = await _translateChunk(chunk);
        if (translated != null) buffer.write(translated);
      }
      final text = buffer.toString().trim();
      if (text.length > 40) out.add(text);
    }
    return out;
  }

  static List<String> _chunks(String text) {
    const limit = 450;
    if (text.length <= limit) return [text];
    final parts = <String>[];
    final remaining = StringBuffer();
    for (final sentence in text.split(RegExp(r'(?<=\.)\s+'))) {
      if (remaining.length + sentence.length + 1 > limit &&
          remaining.isNotEmpty) {
        parts.add(remaining.toString());
        remaining.clear();
      }
      remaining.write('$sentence ');
    }
    if (remaining.toString().trim().isNotEmpty) {
      parts.add(remaining.toString().trim());
    }
    return parts;
  }

  Future<String?> _translateChunk(String text) async {
    final uri = Uri.https('api.mymemory.translated.net', '/get', {
      'q': text,
      'langpair': 'en|fa',
    });
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = defaultHeaders['User-Agent'];
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) return null;
      final body =
          await response.transform(utf8.decoder).join().timeout(timeout);
      final decoded = jsonDecode(body);
      if (decoded is! Map) return null;
      final data = decoded['responseData'];
      if (data is! Map) return null;
      final translated = (data['translatedText'] as String?)?.trim();
      if (translated == null || translated.isEmpty) return null;
      return translated;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  List<String> _queriesFor(Car car) {
    final latin = car.id.replaceAll('_', ' ').trim();
    final name = car.name.trim();
    // "ایران‌خودرو تارا" also deserves a bare "تارا" try: many articles are
    // titled without the brand prefix.
    final bare = _stripBrand(name);
    return {name, bare, latin}
        .where((q) => q.isNotEmpty)
        .toList(growable: false);
  }

  static String _stripBrand(String name) {
    const prefixes = ['ایران‌خودرو', 'ایرانخودرو', 'سایپا', 'بهمن', 'فارس', 'کرمان', 'موبین'];
    for (final p in prefixes) {
      final foldedName = name.replaceAll('\u200c', '');
      final foldedPrefix = p.replaceAll('\u200c', '');
      if (foldedName.replaceAll('\u200c', '').startsWith(foldedPrefix)) {
        return foldedName.substring(foldedPrefix.length).trim();
      }
      if (name.startsWith(p)) return name.substring(p.length).trim();
    }
    return '';
  }

  Future<String?> _get(String host, Map<String, String> extra) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final body = await _getOnce(host, extra);
      if (body != null) return body;
    }
    return null;
  }

  Future<String?> _getOnce(String host, Map<String, String> extra) async {
    final uri = Uri.https(host, '/w/api.php', {
      'action': 'query',
      'format': 'json',
      'redirects': '1',
      'generator': 'search',
      'gsrnamespace': '0',
      'gsrlimit': '1',
      'prop': 'extracts',
      'explaintext': '1',
      'exlimit': '1',
      ...extra,
    });
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = defaultHeaders['User-Agent'];
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) return null;
      return await response.transform(utf8.decoder).join().timeout(timeout);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Pulls the first page's plaintext extract out of the API payload and
  /// splits it into prose paragraphs. Disambiguation stubs and redirects
  /// ("... ممکن است به یکی از موارد زیر اشاره داشته باشد") are discarded.
  static CarArticle parseWikiSearch(String body) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      return const CarArticle(title: '', paragraphs: []);
    }
    if (decoded is! Map<String, dynamic>) {
      return const CarArticle(title: '', paragraphs: []);
    }
    final query = decoded['query'];
    if (query is! Map) return const CarArticle(title: '', paragraphs: []);
    final pages = query['pages'];
    if (pages is! Map) return const CarArticle(title: '', paragraphs: []);

    for (final page in pages.values.whereType<Map>()) {
      final title = (page['title'] as String?)?.toString() ?? '';
      final extract = (page['extract'] as String?) ?? '';
      final paragraphs = extract
          .split(RegExp(r'\n\n+'))
          .map((p) => p.trim())
          .where((p) => p.length > 40)
          .toList(growable: false);
      final looksLikeStub =
          extract.contains('اشاره داشته باشد') || extract.contains('ممکن است به');
      if (paragraphs.isEmpty || (looksLikeStub && paragraphs.length < 2)) {
        continue;
      }
      return CarArticle(title: title, paragraphs: paragraphs);
    }
    return const CarArticle(title: '', paragraphs: []);
  }
}

class _CacheEntry {
  const _CacheEntry(this.article, this.at);

  final CarArticle article;
  final DateTime at;
}
