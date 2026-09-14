import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/car.dart';
import 'price_sources.dart' show defaultHeaders;

/// One photo of a model pulled from Wikimedia Commons.
class GalleryImage {
  const GalleryImage({
    required this.thumbUrl,
    required this.title,
  });

  /// ~800px preview URL — fast enough to tile, sharp enough full-screen.
  final String thumbUrl;

  /// File title on Commons, used as the caption.
  final String title;
}

/// Outcome of a gallery crawl.
class GalleryResult {
  const GalleryResult({required this.images});

  final List<GalleryImage> images;

  bool get isEmpty => images.isEmpty;
}

/// Finds real photos of a model on Wikimedia Commons.
///
/// The catalog ships one studio image per model; this adds the "more photos"
/// the gallery needs. Commons is the source of choice: its MediaWiki API is
/// plain JSON over GET (no JS rendering, no consent walls), returns
/// thumbnail URLs directly, and covers car photography far better than any
/// Iranian site's open endpoints.
///
/// Mirrors [VideoCrawler]'s constraints: timeout-guarded requests, retries
/// against this network's dropped connections, and a memo cache keyed by car.
class GalleryCrawler {
  GalleryCrawler({this.timeout = const Duration(seconds: 12), this.maxResults = 24});

  final Duration timeout;
  final int maxResults;

  static const Duration cacheTtl = Duration(hours: 6);
  static final Map<String, _CacheEntry> _cache = {};

  Future<GalleryResult> fetch(Car car, {bool force = false}) async {
    final key = car.id;
    final cached = _cache[key];
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.at) < cacheTtl) {
      return cached.result;
    }

    final result = await _crawl(car);
    // Only a non-empty answer is cached, so a model whose photos appeared
    // later (or whose fetch failed offline) is retried on the next open.
    if (!result.isEmpty) {
      _cache[key] = _CacheEntry(result, DateTime.now());
    }
    return result;
  }

  static void clearCache() => _cache.clear();

  /// The ids are Latin model names ("Suzuki_Grand_Vitara") — exactly what
  /// Commons search wants. Persian names are kept as a fallback.
  List<String> _queriesFor(Car car) {
    final latin = car.id.replaceAll('_', ' ').trim();
    return {latin, car.name.trim()}
        .where((q) => q.isNotEmpty)
        .toList(growable: false);
  }

  Future<GalleryResult> _crawl(Car car) async {
    for (final query in _queriesFor(car)) {
      final body = await _get(query);
      if (body == null) continue;
      final images = parseCommons(body);
      if (images.isNotEmpty) {
        return GalleryResult(images: images.take(maxResults).toList());
      }
    }
    return const GalleryResult(images: []);
  }

  Future<String?> _get(String query) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final body = await _getOnce(query);
      if (body != null) return body;
    }
    return null;
  }

  Future<String?> _getOnce(String query) async {
    final uri = Uri.https(
      'commons.wikimedia.org',
      '/w/api.php',
      {
        'action': 'query',
        'format': 'json',
        'generator': 'search',
        'gsrsearch': query,
        'gsrnamespace': '6', // File: namespace only
        'gsrlimit': '$maxResults',
        'prop': 'imageinfo',
        'iiprop': 'url|mime',
        'iiurlwidth': '800',
      },
    );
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

  /// Extracts usable photos from a Commons `generator=search` reply.
  ///
  /// Only raster image files (jpeg/png/webp) with a real thumbnail survive;
  /// GIFs, SVGs and odd formats are skipped so the grid never breaks.
  static List<GalleryImage> parseCommons(String body) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      return const [];
    }
    if (decoded is! Map<String, dynamic>) return const [];

    final query = decoded['query'];
    if (query is! Map) return const [];
    final pages = query['pages'];
    if (pages is! Map) return const [];

    const usable = {'image/jpeg', 'image/jpg', 'image/png', 'image/webp'};
    final seen = <String>{};
    final out = <GalleryImage>[];
    for (final page in pages.values.whereType<Map>()) {
      final info = (page['imageinfo'] as List?)?.firstOrNull;
      if (info is! Map) continue;
      if (!usable.contains(info['mime'])) continue;
      final thumb = (info['thumburl'] as String?) ?? '';
      final full = (info['url'] as String?) ?? '';
      final url = thumb.isNotEmpty ? thumb : full;
      if (!url.startsWith('http')) continue;
      if (!seen.add(url)) continue;
      final title = (page['title'] as String?)?.toString() ?? '';
      out.add(
        GalleryImage(
          thumbUrl: url,
          title: title.startsWith('File:') ? title.substring(5) : title,
        ),
      );
    }
    return out;
  }
}

class _CacheEntry {
  const _CacheEntry(this.result, this.at);

  final GalleryResult result;
  final DateTime at;
}
