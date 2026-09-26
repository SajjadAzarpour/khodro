import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show compute;

import '../models/car.dart';
import '../models/deals.dart';
import '../models/price.dart';
import 'price_source_registry.dart';
import 'price_sources.dart';

/// Outcome of a deals crawl: scored below-market quotes for one model.
class DealsResult {
  const DealsResult({
    required this.deals,
    required this.sourcesQueried,
    required this.sourcesSucceeded,
    required this.quotesConsidered,
    required this.hasBand,
    this.error,
  });

  /// Scored rows: deals first, then suspicious ones. Empty when nothing was
  /// found — which is a valid, expected outcome, not an error.
  final List<ScoredDeal> deals;

  final int sourcesQueried;
  final int sourcesSucceeded;

  /// How many priced, non-installment quotes entered scoring at all.
  final int quotesConsidered;

  /// True when the collected quotes formed a trustworthy reference band
  /// (enough rows). False means the verdict «فرصتی نبود» would be a lie —
  /// the caller must show «قیمت مرجع کافی نیست» instead.
  final bool hasBand;

  final String? error;

  bool get hasDeals => deals.any((d) => d.verdict == DealVerdict.deal);

  List<ScoredDeal> get suspicious =>
      deals.where((d) => d.verdict == DealVerdict.suspicious).toList();
}

/// Outcome of a runtime price crawl.
class LivePriceResult {
  const LivePriceResult({
    required this.report,
    required this.sourcesQueried,
    required this.sourcesSucceeded,
    this.error,
    this.usedSnapshot = false,
  });

  final PriceReport report;
  final int sourcesQueried;
  final int sourcesSucceeded;
  final String? error;

  /// True when the UI had to show the bundled feed after a live crawl found
  /// no usable quotes. It lets the footer describe the data honestly instead
  /// of saying that live sources answered when they did not.
  final bool usedSnapshot;

  bool get isEmpty => report.isEmpty;
}

/// Crawls Iranian car sites on demand for one model.
///
/// This replaces the bundled snapshot as the source of truth for the detail
/// sheet: prices are fetched when the user opens a car, so they reflect the
/// live market rather than whatever was scraped at build time.
///
/// Design constraints that shaped this:
///
///  * **Never block the UI.** Every source runs concurrently under a hard
///    per-source timeout. One slow or dead site must not hold up the others.
///  * **Partial results are results.** A source that fails or times out is
///    dropped silently; whatever the others returned is still shown, along
///    with a count of how many sources answered.
///  * **Results are cached briefly.** Re-opening the same car within
///    [cacheTtl] reuses the previous crawl, so browsing back and forth does
///    not re-hit every site.
class PriceCrawler {
  PriceCrawler({
    this.timeout = const Duration(seconds: 12),
    this.maxResults = 16,
    this.maxPerSource = 5,
  });

  /// Hard ceiling per source request.
  final Duration timeout;

  /// Upper bound on quotes shown, cheapest first.
  final int maxResults;

  /// Ceiling on quotes kept from any single source.
  ///
  /// This prevents one dominant site (e.g. Divar) from flooding the result
  /// list and gives the other sources room to show their own estimates.
  final int maxPerSource;

  /// Freshness window for the memo cache.
  static const Duration cacheTtl = Duration(minutes: 10);

  /// Separate, slightly longer window for the deals crawl: deals don't go
  /// stale as fast as the headline price, and the deeper crawl is expensive,
  /// so repeat presses stay polite to the classifieds sites.
  static const Duration dealsCacheTtl = Duration(minutes: 20);

  static final Map<String, _CacheEntry> _cache = {};
  static final Map<String, _CacheEntry> _dealsCache = {};

  /// Sources whose quotes can mean "below typical": the negotiable
  /// classifieds only. Factory/valuation tables set the market, they don't
  /// undercut it.
  static const Set<String> dealSourceIds = {'divar', 'bama', 'sheypoor'};

  /// Fetches live prices for [car], using the cache when it is warm.
  Future<LivePriceResult> fetch(Car car, {bool force = false}) async {
    final key = car.id;
    final cached = _cache[key];
    if (!force &&
        cached != null &&
        cached.result != null &&
        DateTime.now().difference(cached.at) < cacheTtl) {
      return cached.result!;
    }
    // Site responses can contain large HTML/JSON documents. Parse the cold
    // crawl away from the UI isolate so the first detail open stays responsive.
    final result = await compute<_PriceCrawlRequest, LivePriceResult>(
      _runPriceCrawl,
      _PriceCrawlRequest(
        car: car,
        timeout: timeout,
        maxResults: maxResults,
        maxPerSource: maxPerSource,
      ),
      debugLabel: 'car-price-crawl',
    );
    _cache[key] = _CacheEntry(at: DateTime.now(), result: result);
    return result;
  }

  /// Runs the deals crawl for [car]: classifieds only, scored, cached.
  ///
  /// The regular price crawl asks every source; this one deliberately asks
  /// Runs the deals crawl for [car]: classifieds only, scored, cached.
  ///
  /// The regular price crawl asks every source; this one deliberately asks
  /// only the classifieds (divar, bama, sheypoor), because "below typical"
  /// is a property of the negotiable second-hand market — factory price
  /// tables have nothing to contribute and their rows would only pollute
  /// the reference band.
  Future<DealsResult> fetchDeals(
    Car car, {
    bool force = false,
    List<PriceSource>? sources,
  }) async {
    final key = car.id;
    final cached = _dealsCache[key];
    if (!force &&
        cached != null &&
        cached.dealsResult != null &&
        DateTime.now().difference(cached.at) < dealsCacheTtl) {
      return cached.dealsResult!;
    }

    final classifieds = (sources ?? runtimePriceSources)
        .where((s) => s.isEnabled && dealSourceIds.contains(s.id))
        .toList();
    final queries = _queriesFor(car);

    final futures = <Future<_SourceOutcome>>[];
    for (final source in classifieds) {
      futures.add(_querySource(source, queries, car));
    }
    final outcomes = await Future.wait(futures);

    final quotes = <PriceQuote>[];
    var succeeded = 0;
    for (final outcome in outcomes) {
      if (outcome.ok) succeeded++;
      quotes.addAll(outcome.quotes);
    }

    final scored = DealScorer.scoreQuotes(quotes);
    final result = DealsResult(
      deals: scored,
      sourcesQueried: classifieds.length,
      sourcesSucceeded: succeeded,
      quotesConsidered: quotes
          .where((q) => q.toman > 0 && q.kind != PriceKind.installment)
          .length,
      hasBand:
          quotes.where((q) => q.toman > 0).length >=
          DealThresholds.minGroupSize,
      error: succeeded == 0 ? 'اتصال به سایت‌های آگهی برقرار نشد' : null,
    );

    _dealsCache[key] = _CacheEntry(at: DateTime.now(), dealsResult: result);
    return result;
  }

  Future<LivePriceResult> _crawl(Car car) async {
    final sources = runtimePriceSources.where((s) => s.isEnabled).toList();
    return _crawlSources(sources, car);
  }

  Future<LivePriceResult> _crawlSources(
    List<PriceSource> sources,
    Car car,
  ) async {
    final queries = _queriesFor(car);

    final futures = <Future<_SourceOutcome>>[];
    for (final source in sources) {
      futures.add(_querySource(source, queries, car));
    }

    final outcomes = await Future.wait(futures);

    final quotes = <PriceQuote>[];
    var succeeded = 0;
    for (final outcome in outcomes) {
      if (outcome.ok) succeeded++;
      quotes.addAll(outcome.quotes);
    }

    final report = _condense(quotes);

    return LivePriceResult(
      report: report,
      sourcesQueried: sources.length,
      sourcesSucceeded: succeeded,
      error: succeeded == 0 ? 'اتصال به سایت‌های قیمت برقرار نشد' : null,
    );
  }

  /// Query strings to try for a model, most specific first.
  ///
  /// Source sites label models inconsistently, so a single query string is
  /// fragile. The brand-qualified name is tried first; if a source returns
  /// nothing, the bare model name is tried, which catches sites that already
  /// scope results by brand.
  List<String> _queriesFor(Car car) {
    final name = car.name.trim();
    final brand = car.brandRaw.isNotEmpty ? car.brandRaw : car.brand;

    final queries = <String>[name];
    // Strip a leading brand word so "ایران‌خودرو تارا" also queries "تارا".
    final withoutBrand = _stripBrandPrefix(name, brand);
    if (withoutBrand.isNotEmpty && withoutBrand != name) {
      queries.add(withoutBrand);
    }
    return queries;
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

  static String _fold(String input) => input
      .replaceAll('\u200c', '')
      .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
      .replaceAll(RegExp(r'[\s\-_./\\:؛()\[\]،]'), '')
      .toLowerCase();

  /// Runs one source, trying each candidate argument until it yields quotes.
  Future<_SourceOutcome> _querySource(
    PriceSource source,
    List<String> queries,
    Car car,
  ) async {
    final args = _argsFor(source, queries, car);
    if (args.isEmpty) {
      // No slug for this brand — the site has no page for this car at all, so
      // it should not count as a source that answered.
      return const _SourceOutcome(ok: false, quotes: []);
    }

    final mustMatch = _modelTokens(car);

    var reachable = false;
    for (final arg in args) {
      final outcome = await _runOnce(source, arg, mustMatch);
      if (outcome.quotes.isNotEmpty) return outcome;
      if (outcome.ok) reachable = true;
    }
    // Distinguish "site answered, this model isn't listed" from "site is
    // unreachable" — the UI reports how many sources actually responded.
    return _SourceOutcome(ok: reachable, quotes: const []);
  }

  /// The words that identify the *model*, with the brand removed.
  ///
  /// Used to reject ads for a different car on a brand-level listing page:
  /// for "ایران‌خودرو تارا" this is ["تارا"], so an MG ad is dropped.
  /// Tokens are alias-normalised (پرو→pro, امویام→mvm) on both sides, so a
  /// Persian brand transliteration inside the name is recognised as brand
  /// noise and stripped: "ام‌وی‌ام X55 پرو" reduces to ["x55", "pro"], which
  /// is what ad titles on every site actually say.
  List<String> _modelTokens(Car car) {
    final brandTokens = <String>{
      ..._foldTokens(car.brand),
      ..._foldTokens(car.brandRaw),
    }.map((t) => tokenAliases[t] ?? t).toSet();
    return _foldTokens(car.name)
        .map((t) => tokenAliases[t] ?? t)
        .where((t) => !brandTokens.contains(t))
        .toList();
  }

  /// Per-word folding: split first, then fold each word.
  ///
  /// Folding the whole string before splitting (the previous behaviour) welded
  /// "پژو ۲۰۷" into one unmatchable token. Persian/Arabic-Indic digits are
  /// normalised here so a catalog name like "پژو ۲۰۷" covers a page that
  /// writes "207".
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
    return b
        .toString()
        .split(RegExp(r'[\s/،()\-_.]+'))
        .map((w) => _fold(w))
        .where((t) => t.length >= 2)
        .toList();
  }

  /// Candidate arguments for one source.
  ///
  /// Slug-addressed sources get a single resolved identifier: a brand with no
  /// known slug yields nothing and is skipped. Free-text sources get every
  /// query variant, most specific first.
  List<String> _argsFor(PriceSource source, List<String> queries, Car car) {
    switch (source.argKind) {
      case SourceArgKind.query:
        return queries;
      case SourceArgKind.none:
        // Fixed page (khodroshop's single price table); the model is
        // filtered out of it by parseScoped.
        return const [''];
      case SourceArgKind.carirSlug:
        final slug = carirSlugFor(car.brand) ?? carirSlugFor(car.brandRaw);
        return slug == null ? const [] : [slug];
      case SourceArgKind.hamrahSlug:
        final slug = hamrahSlugFor(car.brand) ?? hamrahSlugFor(car.brandRaw);
        return slug == null ? const [] : [slug];
      case SourceArgKind.karnamehSlug:
        return karnamehSlugsFor(car.brand, car.brandRaw, car.name);
      case SourceArgKind.bamaSlug:
        return bamaSlugsFor(car.brand, car.brandRaw, car.name);
      case SourceArgKind.sheypoorSlug:
        final slug = sheypoorSlugFor(car.brand, car.brandRaw, car.name);
        return slug == null ? const [] : [slug];
    }
  }

  Future<_SourceOutcome> _runOnce(
    PriceSource source,
    String arg,
    List<String> mustMatch,
  ) async {
    final page = await _get(source, arg);
    if (page == null) return const _SourceOutcome(ok: false, quotes: []);

    // Scope-aware sources filter the page against the model's words rather
    // than the slug that addressed the page — car.ir, hamrah-mechanic and
    // khodroshop serve a whole brand's table from one URL.
    final quotes = source.parseScoped != null
        ? source.parseScoped!(page.body, page.url, mustMatch)
        : source.parse(page.body, page.url, arg);

    // Two-stage sources list ad links but publish prices only on the ad page,
    // so fetch those and parse them. Bounded and concurrent: the model page
    // yields up to [twoStageFanout] links, and a per-link failure is dropped.
    if (source.isTwoStage && quotes.isEmpty) {
      final linkQuotes = await _followLinks(
        source,
        page.body,
        page.url,
        mustMatch,
      );
      return _SourceOutcome(ok: true, quotes: linkQuotes);
    }

    return _SourceOutcome(ok: true, quotes: quotes);
  }

  /// How many detail pages a two-stage source will fetch per model page.
  static const int twoStageFanout = 6;

  Future<List<PriceQuote>> _followLinks(
    PriceSource source,
    String listingBody,
    Uri listingUrl,
    List<String> mustMatch,
  ) async {
    // Sources whose listing shape is not bama's ad markup (khodro45's search
    // JSON, z4car's search page) supply their own extractor; the default reads
    // bama's `/car/detail-` links.
    final links = source.links != null
        ? source.links!(listingBody, listingUrl, mustMatch)
        : _detailLinks(listingBody);
    if (links.isEmpty) return const [];

    final futures = <Future<List<PriceQuote>>>[];
    for (final link in links.take(twoStageFanout)) {
      futures.add(_fetchDetail(source, link, mustMatch));
    }

    final results = await Future.wait(futures);
    final out = <PriceQuote>[];
    for (final list in results) {
      out.addAll(list);
    }
    return out;
  }

  Future<List<PriceQuote>> _fetchDetail(
    PriceSource source,
    Uri url,
    List<String> mustMatch,
  ) async {
    final page = await _getUri(source, url);
    if (page == null) return const [];
    return source.follow!(page.body, page.url, mustMatch);
  }

  /// Extracts the detail-page URLs a two-stage source should follow.
  ///
  /// Bama exposes ad links two ways: absolute URLs inside the schema.org
  /// `ItemList` JSON-LD, and *relative* `href="/car/detail-..."` attributes in
  /// the rendered markup. Both are read, relative ones resolved against the
  /// listing page, and the absolute form is preferred so the order is stable.
  static final RegExp _detailAbsolute = RegExp(
    r'https?://[a-zA-Z0-9.\-]+/car/detail-[^"\\\s]+',
  );
  static final RegExp _detailRelative = RegExp(r'href="(/car/detail-[^"]+)"');

  List<Uri> _detailLinks(String body) {
    final seen = <String>{};
    final out = <Uri>[];

    void add(String raw, {Uri? base}) {
      final uri = base == null ? Uri.tryParse(raw) : base.resolve(raw);
      if (uri == null) return;
      final key = uri.toString();

      // The trailing slug segment is bama's ad id; two links that differ only
      // in tracking query string are the same ad.
      final slug = uri.pathSegments.isEmpty ? key : uri.pathSegments.last;
      if (!seen.add(slug)) return;
      out.add(uri);
    }

    for (final match in _detailAbsolute.allMatches(body)) {
      add(match.group(0)!);
    }
    for (final match in _detailRelative.allMatches(body)) {
      add(match.group(1)!, base: Uri.parse('https://bama.ir/'));
    }
    return out;
  }

  /// Fetches a source's own page for [arg], going through its URL builder.
  Future<_Page?> _get(PriceSource source, String arg) =>
      _getUri(source, source.buildUri(arg), arg: arg);

  /// Fetches an already-resolved URL.
  ///
  /// Used by the two-stage follow-up, where the URL came off the listing page
  /// and must *not* be passed through the source's builder again — doing so
  /// would nest it inside the builder's own path template.
  Future<_Page?> _getUri(PriceSource source, Uri uri, {String? arg}) async {
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = defaultHeaders['User-Agent'];

    try {
      final request = await client
          .openUrl(source.isPost ? 'POST' : 'GET', uri)
          .timeout(timeout);

      defaultHeaders.forEach((k, v) => request.headers.set(k, v));
      source.headers.forEach((k, v) => request.headers.set(k, v));

      if (source.isPost && arg != null) {
        final payload = utf8.encode(source.body?.call(arg) ?? '');
        request.headers.contentLength = payload.length;
        request.add(payload);
      }

      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) return null;

      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      return _Page(body, uri);
    } catch (_) {
      // Timeout, DNS failure, TLS error, malformed body — all mean "this
      // source has nothing to say". The other sources still report.
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Merges, de-duplicates and bounds the collected quotes.
  PriceReport _condense(List<PriceQuote> quotes) {
    if (quotes.isEmpty) return const PriceReport.empty();

    // Collapse duplicates. Same listing id is the strongest signal; otherwise
    // fall back to source + URL + price, which catches the same page surfacing
    // under two query strings.
    final seen = <String>{};
    final unique = <PriceQuote>[];
    for (final quote in quotes) {
      final key = quote.listingId.isNotEmpty
          ? '${quote.sourceName}|#${quote.listingId}'
          : '${quote.sourceName}|${quote.sourceUrl}|${quote.toman}';
      if (seen.add(key)) unique.add(quote);
    }

    // Interleave sources so the first few rows are not all from one site,
    // which is what makes the bounded list read as independent checks
    // rather than a handful of rows off divar.
    final bySource = <String, List<PriceQuote>>{};
    for (final quote in unique) {
      bySource.putIfAbsent(quote.sourceName, () => []).add(quote);
    }
    for (final list in bySource.values) {
      list.sort((a, b) => a.toman.compareTo(b.toman));
      if (list.length > maxPerSource) {
        list.length = maxPerSource; // truncate in place
      }
    }

    final interleaved = <PriceQuote>[];
    var index = 0;
    while (interleaved.length < unique.length) {
      var added = false;
      for (final list in bySource.values) {
        if (index < list.length) {
          interleaved.add(list[index]);
          added = true;
        }
      }
      if (!added) break;
      index++;
    }

    final bounded = interleaved.take(maxResults).toList()
      ..sort((a, b) => a.toman.compareTo(b.toman));

    // Link-out rows (toman == 0 — sites whose value is the deep link, not a
    // scraped figure) belong at the end of the list, above nothing but below
    // every real price. A leading 0-toman row would otherwise hijack the
    // "شروع از" headline after the ascending sort.
    final priced = bounded.where((q) => q.toman > 0).toList();
    final links = bounded.where((q) => q.toman == 0).toList();

    return PriceReport(
      quotes: List.unmodifiable([...priced, ...links]),
      fetchedAt: DateTime.now(),
      isStale: false,
    );
  }

  /// Test/refresh seam.
  static void clearCache() => _cache.clear();
}

class _SourceOutcome {
  const _SourceOutcome({required this.ok, required this.quotes});

  final bool ok;
  final List<PriceQuote> quotes;
}

/// A fetched page plus the URL it came from.
class _Page {
  const _Page(this.body, this.url);

  final String body;
  final Uri url;
}

class _CacheEntry {
  const _CacheEntry({required this.at, this.result, this.dealsResult});

  /// Set for entries in the regular price cache.
  final LivePriceResult? result;

  /// Set for entries in the deals cache.
  final DealsResult? dealsResult;

  final DateTime at;
}

class _PriceCrawlRequest {
  const _PriceCrawlRequest({
    required this.car,
    required this.timeout,
    required this.maxResults,
    required this.maxPerSource,
  });

  final Car car;
  final Duration timeout;
  final int maxResults;
  final int maxPerSource;
}

Future<LivePriceResult> _runPriceCrawl(_PriceCrawlRequest request) {
  final crawler = PriceCrawler(
    timeout: request.timeout,
    maxResults: request.maxResults,
    maxPerSource: request.maxPerSource,
  );
  return crawler._crawl(request.car);
}
