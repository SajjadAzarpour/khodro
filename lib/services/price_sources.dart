/// Live price sources queried on-device when a car's detail sheet opens.
///
/// Each source knows how to turn a model name into a list of quotes. They are
/// heterogeneous by necessity: some expose JSON APIs, some expose
/// schema.org metadata, some only publish server-rendered price tables. The
/// registry is deliberately data-driven so adding a site is a data edit rather
/// than a code change.
library;

import '../models/price.dart';

/// One site the app can query at runtime.
class PriceSource {
  const PriceSource({
    required this.id,
    required this.label,
    required this.buildUri,
    required this.parse,
    this.parseScoped,
    this.method = 'GET',
    this.body,
    this.headers = const {},
    this.isEnabled = true,
    this.follow,
    this.links,
    this.argKind = SourceArgKind.query,
  });

  /// Stable identifier, also used for cache keys.
  final String id;

  /// Persian display name shown on each quote.
  final String label;

  /// Builds the request URI for a model name.
  final Uri Function(String query) buildUri;

  /// Extracts quotes from the response body. [sourceUrl] is the URL that was
  /// actually requested, stored on each quote so the user can open it.
  ///
  /// For a source with [follow], this should instead return *detail page URLs*
  /// and may return an empty quote list — the quotes come from the follow-up.
  final List<PriceQuote> Function(String body, Uri sourceUrl, String query) parse;

  /// Scope-aware variant of [parse].
  ///
  /// Slug-addressed sources (car.ir, hamrah-mechanic, khodroshop) serve a
  /// whole brand's price table from one page, so relevance must be filtered
  /// against the *model's* words rather than the slug that addressed the
  /// page. When set, the crawler calls this with [mustMatch] instead of
  /// [parse].
  final List<PriceQuote> Function(String body, Uri sourceUrl, List<String> mustMatch)?
      parseScoped;

  final String method;
  final String? Function(String query)? body;
  final Map<String, String> headers;

  /// Set false to keep a source registered but disabled — used when a site's
  /// markup changes and its parser would return noise rather than nothing.
  final bool isEnabled;

  /// Optional second hop.
  ///
  /// Some sites (bama) list ads on a model page but only publish prices on the
  /// individual ad pages. For those, [parse] yields the ad URLs and this
  /// callback parses each one's HTML into quotes.
  ///
  /// [mustMatch] carries the model's distinguishing words, because a
  /// brand-level listing page mixes models — without this the Tara page yields
  /// MG and Renault ads.
  final List<PriceQuote> Function(
    String body,
    Uri pageUrl,
    List<String> mustMatch,
  )? follow;

  /// Custom detail-page link extractor for [follow] sources.
  ///
  /// The crawler's default extractor reads bama's `/car/detail-` markup. Sites
  /// whose listing page carries links in another shape (khodro45's WP search
  /// JSON, z4car's `/price/<brand>/<slug>` search page) supply their own here,
  /// so the two-stage flow stays generic.
  final List<Uri> Function(
    String body,
    Uri listingUrl,
    List<String> mustMatch,
  )? links;


  /// How the crawler should supply an argument to [buildUri].
  ///
  /// Most sources take a free-text model name. car.ir and karnameh are
  /// per-brand/per-model pages addressed by a Latin slug, so they need a
  /// resolved identifier rather than the name itself.
  final SourceArgKind argKind;

  bool get isPost => method == 'POST';

  bool get isTwoStage => follow != null;
}

/// What kind of string [PriceSource.buildUri] expects.
enum SourceArgKind {
  /// Free-text model name, URL-encoded by the source.
  query,

  /// car.ir brand slug.
  carirSlug,

  /// karnameh `/car-price/<slug>` identifier.
  karnamehSlug,

  /// bama `/car/<slug>` identifier.
  bamaSlug,

  /// sheypoor `/s/iran/car/<slug>` identifier.
  sheypoorSlug,

  /// hamrah-mechanic `/carprice/<slug>` brand identifier.
  hamrahSlug,

  /// The source takes no argument; its page is fixed and the model is
  /// filtered out of it client-side (khodroshop's single price table).
  none,
}

/// Shared request headers. Iranian sites commonly reject requests without a
/// browser-like UA and an Accept-Language that includes Persian.
const Map<String, String> defaultHeaders = {
  'User-Agent':
      'Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36',
  'Accept-Language': 'fa-IR,fa;q=0.9,en;q=0.8',
  'Accept': 'application/json, text/html;q=0.9, */*;q=0.8',
};

/// ---------------------------------------------------------------------------
/// Parsing helpers
/// ---------------------------------------------------------------------------

/// Converts Persian/Arabic-Indic digits to ASCII and strips separators.
int? parseIntLoose(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.round();

  var text = value.toString();
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    final faIndex = fa.indexOf(ch);
    final arIndex = ar.indexOf(ch);
    if (faIndex >= 0) {
      buffer.write(faIndex);
    } else if (arIndex >= 0) {
      buffer.write(arIndex);
    } else {
      buffer.write(ch);
    }
  }
  text = buffer.toString();

  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  return int.tryParse(digits);
}

/// Reads a nested key path from decoded JSON, returning null on any miss.
Object? dig(Object? node, List<Object> path) {
  var current = node;
  for (final key in path) {
    if (current is Map && key is String) {
      current = current[key];
    } else if (current is List && key is int) {
      current = key < current.length ? current[key] : null;
    } else {
      return null;
    }
  }
  return current;
}

/// True when [value] is a plausible car price in تومان.
///
/// The range is wide but bounded: even the cheapest used domestic car is well
/// above 50 میلیون تومان in the current market (the bundled feed's minimum is
/// ~723M), and imported luxury models run into the tens of billions. Anything
/// outside this is a trim code, an odometer reading, a model-year digit or a
/// phone number that happened to be scraped as a number — the 20M floor once
/// let a `پژو 207` artifact valued at exactly 20,000,000 through.
bool plausibleToman(int? value) {
  if (value == null) return false;
  return value >= 50_000_000 && value <= 60_000_000_000;
}

/// IRR -> تومان. Iranian listing sites publish ريال in their schema.org data.
int irrToToman(int irr) => irr ~/ 10;
