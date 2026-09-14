/// The concrete source list, queried at runtime from the detail sheet.
///
/// Coverage notes, since these are scrapers and will rot:
///
///  * **divar** — the strongest source. A public JSON search endpoint returns
///    schema.org `Car` records with `offers.price` (in ريال), the listing URL,
///    production year and odometer. It is the only source that is genuinely
///    per-model and per-listing rather than a published price table.
///  * **car.ir** — per-brand server-rendered tables carrying both factory list
///    price and street price. Queried by brand slug, so a model matches
///    against the whole brand's rows and is filtered client-side.
///  * **bama** — classifieds; its search page embeds result JSON. Kept for
///    used-market coverage of models the price tables omit.
///
/// Every parser returns an empty list rather than throwing when a site changes
/// shape, so a stale selector degrades to "no results from this source"
/// instead of breaking the sheet.
library;

import 'dart:convert';

import '../models/price.dart';
import 'price_sources.dart';

/// `https://api.divar.ir/v8/postlist/w/search` request body for a query.
String _divarBody(String query) => jsonEncode({
      'city_ids': ['1'],
      'search_data': {'query': query},
    });

/// Words marking a divar ad as *not* a whole car.
///
/// Divar's free-text search returns anything mentioning the model, which in
/// practice means accessories, parts, transfer vouchers and instalment
/// brokers. Those carry real prices but they are not the price of a car, and a
/// 23-million-تومان "engine door" would drag the headline "شروع از" figure
/// down to something meaningless.
const List<String> _notACar = [
  'درب', 'کاپوت', 'گلگیر', 'سپر', 'چراغ', 'آینه', 'موتور', 'گیربکس',
  'دیفرانسیل', 'کولر', 'رادیاتور', 'لاستیک', 'رینگ', 'صندلی', 'کولر گازی',
  'قطعات', 'یدکی', 'لوازم', 'تعمیرگاه', 'باطری', 'باتری', 'شیشه',
  'حواله', 'وکالتی', 'اجاره', 'رهن', 'بیمه', 'قالب', 'فروش قطعه', 'اسقاط',
];

/// Words marking an ad as an *installment* listing whose published figure is
/// a down-payment (پیش‌پرداخت), not the full price of the car. Kept separate
/// from `_notACar` because these ARE cars — the price just means something
/// different, so the row is retained but labelled and excluded from the band.
const List<String> _installmentWords = [
  'اقساط', 'قسطی', 'پیش پرداخت', 'پیش‌پرداخت', 'پیش فروش', 'پیش‌فروش',
  'لیزینگ',
];

/// The kind implied by an ad title, when the source only publishes a bare
/// price. Installment ads are detected by keyword; everything else that
/// survived the whole-car filter is treated as a market (used) price.
PriceKind _kindFromTitle(String title) {
  final folded = _foldText(title);
  for (final word in _installmentWords) {
    if (folded.contains(_foldText(word))) return PriceKind.installment;
  }
  return PriceKind.used;
}

/// Persian digits that only ever appear in a year or an odometer reading.
///
/// Used to decide whether an ad is even about a car, by checking it names a
/// model year. An accessory ad almost never does, while a car ad usually does.
bool _looksLikeWholeCar(String text) {
  final folded = _foldText(text);
  for (final word in _notACar) {
    if (folded.contains(_foldText(word))) return false;
  }
  return true;
}

/// Folds text for keyword matching: ZWNJ and harakat removed, Arabic yeh/kaf
/// normalised to their Persian forms, lowercased.
String _foldText(String input) => input
    .replaceAll('\u200c', '')
    .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .toLowerCase();

/// Extracts schema.org car listings from divar's search response.
///
/// Prices come back in ريال under `offers.price`, so they are divided by ten.
/// Only `seo_details.linked_data` is trusted: it is the stable, documented
/// shape, whereas `list_widgets` is a UI tree that changes with the web app.
List<PriceQuote> _parseDivar(String body, Uri sourceUrl, String query) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return const [];
  }

  final listings = dig(decoded, ['seo_details', 'linked_data']);
  if (listings is! List) return const [];

  final out = <PriceQuote>[];
  for (final raw in listings) {
    final offers = dig(raw, ['offers']);
    final irr = parseIntLoose(dig(offers, ['price']));
    if (irr == null || irr <= 0) continue;

    final toman = irrToToman(irr);
    if (!plausibleToman(toman)) continue;

    final name = (dig(raw, ['name']) ?? '').toString().trim();
    if (!_looksLikeWholeCar(name)) continue;

    final url = (dig(raw, ['url']) ?? '').toString();
    final year = (dig(raw, ['productionDate']) ?? dig(raw, ['vehicleModelDate']) ?? '')
        .toString()
        .trim();
    final mileage = (dig(raw, ['mileageFromOdometer', 'value']) ?? '').toString().trim();

    // Listing labels are short and specific ("تارا v1p مدل ۱۴۰۵ صفر"), which is
    // exactly the disambiguating detail the user needs, so keep them.
    final label = [
      if (name.isNotEmpty) name,
      if (year.isNotEmpty) 'مدل $year',
      if (mileage.isNotEmpty && mileage != '0') '$mileage کیلومتر',
    ].join(' · ');

    out.add(PriceQuote(
      sourceName: 'دیوار',
      sourceUrl: url.isNotEmpty ? url : sourceUrl.toString(),
      toman: toman,
      modelLabel: label,
      // Installment ads quote a down-payment; keep them visible but flagged,
      // out of the price band.
      kind: _kindFromTitle(name),
      listingId: (dig(raw, ['vehicleIdentificationNumber']) ?? '').toString(),
    ));
  }
  return out;
}

/// Brand slug used by `car.ir/prices/<slug>`.
///
/// car.ir slugs are internal Latin identifiers, not a transform of the Persian
/// name, so this is an explicit map. A model whose brand is missing here gets
/// no car.ir coverage, which is the correct degradation.
const Map<String, String> _carirSlugs = {
  'audi': 'audi',
  'bac': 'bac',
  'bahman': 'bahman',
  'baic': 'baic-motor',
  'bestune': 'bestune',
  'bmw': 'bmw',
  'byd': 'byd',
  'changan': 'changan',
  'chery': 'chery',
  'dayun': 'dayun',
  'dongfeng': 'dong-feng',
  'farda': 'farda',
  'fiat': 'fiat',
  'foton': 'foton',
  'fownix': 'fownix',
  'gac': 'gac',
  'geely': 'geely',
  'great wall': 'great-wall',
  'haima': 'haima',
  'haval': 'haval',
  'honda': 'honda',
  'hongqi': 'hongqi',
  'hyundai': 'hyundai',
  'iran khodro': 'iran-khodro',
  'jac': 'jac',
  'jetta': 'jetta',
  'kermanmotor kmc': 'kermanmotor-kmc',
  'kmc': 'kermanmotor-kmc',
  'kia': 'kia',
  'lamaco': 'lamaco',
  'lamari': 'lamari',
  'leap motor': 'leap-motor',
  'lucano': 'lucano',
  'maanian': 'maanian',
  'max motor': 'max-motor',
  'maxus': 'maxus',
  'mazda': 'mazda',
  'mg': 'mg',
  'mitsubishi': 'mitsubishi',
  'mvm': 'mvm',
  'nissan': 'nissan',
  'opel': 'opel',
  'peugeot': 'peugeot',
  'renault': 'renault',
  'saipa': 'saipa',
  'skoda': 'skoda',
  'suzuki': 'suzuki',
  'swm': 'swm',
  'tank': 'tank',
  'tigard': 'tigard',
  'toyota': 'toyota',
  'venucia': 'venocia',
  'volkswagen': 'volkswagen',
  'xtrim': 'xtrim',
  'zotye': 'zotye',
};

/// Resolves a catalog brand to its car.ir slug, or null when uncovered.
String? carirSlugFor(String brand) => _carirSlugs[brand.trim().toLowerCase()];

/// Extracts the model-year-bearing rows from a car.ir brand page, filtered to
/// the specific model being viewed.
///
/// The page lists the whole brand, so rows are scored and filtered rather than
/// all being taken. Only the portion of the row text before the price table is
/// the model name; the rest is the table itself.
///
/// [mustMatch] is the model's distinguishing words (brand stripped, digits
/// normalised) supplied by the crawler — not the brand slug the page was
/// addressed by, which can never match a Persian row name.
List<PriceQuote> _parseCarir(String body, Uri sourceUrl, List<String> mustMatch) {
  // car.ir renders `.trim-price-list-item` cards. A full HTML parser is not
  // available in the Dart core libraries, so this walks the markup with
  // anchored regexes against the stable class names and the تومان figure.
  final cards = RegExp(
    r'<div class="trim-price-list-item[^"]*"(.*?)</table>',
    dotAll: true,
  ).allMatches(body);

  final out = <PriceQuote>[];

  for (final card in cards) {
    final html = card.group(1) ?? '';

    // Model name: text before the first <table>.
    final nameEnd = html.indexOf('<table');
    final head = nameEnd >= 0 ? html.substring(0, nameEnd) : html;
    final name = _stripTags(head).trim();
    if (name.isEmpty) continue;

    // Score against the viewed model so unrelated brand rows are dropped.
    final nameTokens = _tokens(name);
    if (nameTokens.isEmpty) continue;
    if (!_covers(nameTokens, mustMatch)) continue;

    final factory = _amountAfter(html, 'قیمت کارخانه');
    final market = _amountAfter(html, 'قیمت بازار');

    if (factory != null && plausibleToman(factory)) {
      out.add(PriceQuote(
        sourceName: 'کار.آی‌آر',
        sourceUrl: sourceUrl.toString(),
        toman: factory,
        modelLabel: '$name · قیمت کارخانه',
        kind: PriceKind.newCar,
      ));
    }
    if (market != null && plausibleToman(market)) {
      out.add(PriceQuote(
        sourceName: 'کار.آی‌آر',
        sourceUrl: sourceUrl.toString(),
        toman: market,
        modelLabel: '$name · قیمت بازار',
        kind: PriceKind.used,
      ));
    }
  }
  return out;
}

/// Reads the تومان amount that follows a given label inside one card.
///
/// car.ir wraps the figure in its own markup (`<div class="price-cell__price">
/// 1,960,000,000 <small> تومان </small></div>`), so the window is taken up to
/// the *next* price label — otherwise a missing factory price ("---") would
/// let the following market figure be read as the factory one — and tags are
/// stripped before the number is matched.
int? _amountAfter(String html, String label) {
  final index = html.indexOf(label);
  if (index < 0) return null;
  var end = (index + label.length + 400).clamp(0, html.length);
  final next = html.indexOf('price-label', index + label.length);
  if (next >= 0 && next < end) end = next;
  final window = _stripTags(html.substring(index, end));
  final match = RegExp(r'([\d۰-۹][\d۰-۹,٬\.]*)\s*تومان').firstMatch(window);
  if (match == null) return null;
  return parseIntLoose(match.group(1));
}

String _stripTags(String html) =>
    html.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ');

/// Folds text into search tokens, dropping ZWNJ and punctuation.
///
/// Persian and Arabic-Indic digits are normalised to ASCII so "پژو ۲۰۷"
/// matches a page that writes "207". Transliteration aliases are applied per
/// token so a catalog name like "X55 پرو" matches a site that writes
/// "X55 Pro", and "گرند ویتارا" matches "گراند ویتارا".
List<String> _tokens(String text) {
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
  final cleaned = b.toString()
      .replaceAll('\u200c', '')
      .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
      .replaceAll(RegExp(r'''[-_.،()\[\]/\\:؛"'!?×]'''), ' ')
      // Arabic yeh/kaf are the same letters as their Persian variants on
      // sites that mix the orthographies (z4car writes "قيمت", others "قیمت").
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .toLowerCase();
  return cleaned
      .split(RegExp(r'\s+'))
      .map((t) => tokenAliases[t] ?? t)
      .where((t) => t.length >= 2)
      .toList();
}

/// Spelling variants sites use interchangeably, mapped to one canonical form.
///
/// Public because [PriceCrawler] normalises model tokens through the same
/// table before using it as a relevance gate. Keys and values must be
/// *single* folded tokens: [_tokens] applies the map per token after
/// splitting, so a key with a space inside can never match.
const Map<String, String> tokenAliases = {
  'پرو': 'pro',
  'گراند': 'گرند',
  'کلاس': 'class',
  'امویام': 'mvm',
  'ایرانخودرو': 'irankhodro',
};

/// Reverse of [tokenAliases]: a canonical Latin form back to the Persian
/// spelling it replaced. Site titles weld "ام وی ام" into `امویام` only in the
/// *joined* token run, so a required canonical token must still accept its
/// Persian sibling there.
const Map<String, String> _canonicalSiblings = {
  'mvm': 'امویام',
  'pro': 'پرو',
  'گرند': 'گراند',
  'class': 'کلاس',
  'irankhodro': 'ایرانخودرو',
};

/// True when every token in [required] appears in [available].
///
/// Used instead of a substring test so a short model name cannot match inside
/// a longer unrelated one.
bool _covers(List<String> available, List<String> required) {
  for (final token in required) {
    final t = tokenAliases[token] ?? token;
    if (!_tokenCovers(available, t)) return false;
  }
  return true;
}

/// Does [available] spell [t], either as one exact token or as a run of
/// consecutive tokens whose *exact* concatenation is [t] (or [t]'s Persian
/// sibling)? Sites split transliterations differently — the catalog's single
/// word «ام‌وی‌ام» is "ام وی ام" on every site — so a token-set equality
/// alone is not enough; but only an exact run counts, so "تارا" is not found
/// inside "ویتارا" the way a substring test would wrongly allow.
bool _tokenCovers(List<String> available, String t) {
  if (available.contains(t)) return true;
  final sibling = _canonicalSiblings[t];
  for (final needle in <String>{t, if (sibling != null) sibling}) {
    for (var i = 0; i < available.length; i++) {
      if (available[i].length > needle.length) continue;
      final b = StringBuffer();
      for (var j = i; j < available.length && b.length < needle.length; j++) {
        b.write(available[j]);
        if (b.toString() == needle) return true;
      }
    }
  }
  return false;
}

/// Bama stage 1: collects nothing, because the model page carries no prices.
///
/// Bama publishes ads as links from a model page and prices only on each ad's
/// own page, so the crawler follows the links and calls [_parseBamaDetail].
/// Returning an empty list here is what tells it to do the second hop.
List<PriceQuote> _parseBamaListing(String body, Uri sourceUrl, String query) =>
    const [];

/// Bama stage 2: reads the schema.org offer off one ad page.
///
/// Ad pages carry a `Product`+`Car` JSON-LD block with
/// `offers.price` in ريال, plus `name`/`brand`/`vehicleModelDate` for the trim.
/// That is far more stable than scraping the rendered markup.
///
/// [mustMatch] is the model's distinguishing words. A brand-level listing page
/// (e.g. `/car/iran-khodro`) mixes models, so without this gate a Tara lookup
/// returns MG and Renault ads that happen to sit on the same page.
List<PriceQuote> _parseBamaDetail(
  String body,
  Uri pageUrl,
  List<String> mustMatch,
) {
  final out = <PriceQuote>[];

  for (final match in RegExp(
    r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>',
    dotAll: true,
  ).allMatches(body)) {
    final Object? decoded;
    try {
      decoded = jsonDecode(match.group(1) ?? '');
    } catch (_) {
      continue;
    }

    // The block is sometimes a bare object and sometimes a list.
    final nodes = decoded is List ? decoded : [decoded];
    for (final node in nodes) {
      final offers = dig(node, ['offers']);
      if (offers is! Map) continue;

      final irr = parseIntLoose(dig(offers, ['price']));
      if (irr == null || irr <= 0) continue;

      final toman = irrToToman(irr);
      if (!plausibleToman(toman)) continue;

      final name = (dig(node, ['name']) ?? '').toString().trim();
      final brand = dig(node, ['brand']);
      final brandName = brand is Map ? (dig(brand, ['name']) ?? '').toString() : '';
      final year = (dig(node, ['vehicleModelDate']) ??
              dig(node, ['productionDate']) ??
              dig(node, ['modelDate']) ??
              '')
          .toString()
          .trim();

      // Relevance gate: the ad must name the model being viewed.
      final haystack = _tokens('$name $brandName');
      if (mustMatch.isNotEmpty && !_covers(haystack, mustMatch)) continue;

      final label = [
        if (name.isNotEmpty) name else brandName,
        if (year.isNotEmpty) 'مدل $year',
      ].join(' · ');

      out.add(PriceQuote(
        sourceName: 'باما',
        sourceUrl: pageUrl.toString(),
        toman: toman,
        modelLabel: label.isEmpty ? 'باما' : label,
        kind: _kindFromTitle('$name $brandName'),
        // The trailing slug segment is bama's own ad id.
        listingId: pageUrl.pathSegments.isEmpty
            ? ''
            : pageUrl.pathSegments.last.split('-').take(2).join('-'),
      ));
    }
  }
  return out;
}

/// Bama's model-page slug, e.g. `tara`, `peugeot-207`.
///
/// Bama addresses models by a Latin slug. The catalog's canonical brand is
/// Latin already for most entries, so the lookup is mostly a normalisation
/// (`Iran Khodro` -> `iran-khodro`); Persian sub-brand names resolve through
/// the same table. An unknown brand yields no candidate rather than a wrong
/// page, which is the correct degradation.
const Map<String, String> _bamaSlugs = {
  'arian': 'arian',
  'arisan': 'arisan',
  'atlas': 'atlas',
  'audi': 'audi',
  'bahman': 'bahman',
  'baic': 'baic',
  'byd': 'byd',
  'changan': 'changan',
  'chery': 'chery',
  'citroen': 'citroen',
  'dena': 'dena',
  'dignity': 'dignity',
  'dongfeng': 'dongfeng',
  'farda': 'farda',
  'fidelity': 'fidelity',
  'fownix': 'fownix',
  'gac': 'gac',
  'haima': 'haima',
  'haval': 'haval',
  'honda': 'honda',
  'hongqi': 'hongqi',
  'hyundai': 'hyundai',
  'iran khodro': 'iran-khodro',
  'jac': 'jac',
  'kia': 'kia',
  'kmc': 'kmc',
  'lamaco': 'lamaco',
  'lamari': 'lamari',
  'leap motor': 'leap-motor',
  'lucano': 'lucano',
  'maanian': 'maanian',
  'max motor': 'max-motor',
  'maxus': 'maxus',
  'mazda': 'mazda',
  'mg': 'mg',
  'mitsubishi': 'mitsubishi',
  'mvm': 'mvm',
  'nissan': 'nissan',
  'opel': 'opel',
  'pars khodro': 'pars-khodro',
  'peugeot': 'peugeot',
  'pride': 'pride',
  'renault': 'renault',
  'saipa': 'saipa',
  'sahand': 'sahand',
  'saina': 'saina',
  'samand': 'samand',
  'shahin': 'shahin',
  'skoda': 'skoda',
  'suzuki': 'suzuki',
  'swm': 'swm',
  'tara': 'tara',
  'tigard': 'tigard',
  'toyota': 'toyota',
  'volkswagen': 'volkswagen',
  'zamyad': 'zamyad',
  'zotye': 'zotye',
  // Persian model names. Bama files these as their own pages, and a model page
  // is far more precise than the brand page — `/car/iran-khodro` mixes models,
  // while `/car/tara` is just Taras. Model entries are tried first.
  'آریسان': 'arisan',
  'اطلس': 'atlas',
  'تیبا': 'tiba',
  'دنا': 'dena',
  'دنا پلاس': 'dena-plus',
  'رانا': 'runna',
  'ساینا': 'saina',
  'سمند': 'samand',
  'سهند': 'sahand',
  'شاهین': 'shahin',
  'کوییک': 'saipa-quick',
  'کوئیک': 'saipa-quick',
  'تارا': 'tara',
  'پارس': 'peugeot-pars',
  'پژو پارس': 'peugeot-pars',
  '۲۰۷': 'peugeot-207',
  '207': 'peugeot-207',
  '۴۰۵': 'peugeot-405',
  'پراید': 'pride',
  'زامیاد': 'zamyad',
  'آریو': 'arrizo',
  'تیگو': 'chery-tiggo',
  'فیدلیتی': 'fidelity',
  'دیگنیتی': 'dignity',
  'ری‌را': 'rira',
  'رسپکت': 'respect',
  'لاماری': 'lamari',
  // Brand spellings that appear as the first *word of the model name* in the
  // catalog (e.g. "سوزوکی گرند ویتارا" is filed under Iran Khodro, so the
  // brand fallback resolves to a page without these cars).
  'سوزوکی': 'suzuki',
  'ام‌وی‌ام': 'mvm',
  'ام وی ام': 'mvm',
  'امویام': 'mvm',
  'هایما': 'haima',
  'جک': 'jac',
  'فونیکس': 'fownix',
  'تیگارد': 'tigard',
  'بهمن': 'bahman',
  'بهمان': 'bahman',
  'فردا': 'farda',
  'کرمان‌موتور': 'kermanmotor',
  'کرمان موتور': 'kermanmotor',
  'مدیران‌خودرو': 'modiran-khodro',
  'مدیران خودرو': 'modiran-khodro',
  'پارس‌خودرو': 'pars-khodro',
};

/// Latin bama slug candidates for a car, most specific first.
///
/// Model-level pages come first: `/car/tara` is only Taras, whereas
/// `/car/iran-khodro` is a brand landing page that mixes in other makers' ads.
/// The brand is kept as a fallback for models bama has no page for.
List<String> bamaSlugsFor(String brand, String brandRaw, String name) {
  final out = <String>[];

  void add(String? slug) {
    if (slug != null && !out.contains(slug)) out.add(slug);
  }

  // Model words first, e.g. "تارا" out of "ایران‌خودرو تارا".
  for (final token in _tokens(name)) {
    add(_bamaSlug(token));
  }

  for (final candidate in [brand, brandRaw]) {
    add(_bamaSlug(candidate));
  }
  return out;
}

/// Case- and spacing-tolerant lookup into [_bamaSlugs].
String? _bamaSlug(String raw) {
  final key = _foldKey(raw);
  if (key.isEmpty) return null;
  final direct = _bamaSlugs[key];
  if (direct != null) return direct;

  // Blank out the space so "kermanmotor kmc" also matches "kermanmotorkmc".
  final joined = key.replaceAll(RegExp(r'\s'), '');
  for (final entry in _bamaSlugs.entries) {
    if (entry.key.replaceAll(' ', '') == joined) return entry.value;
  }
  return null;
}

/// ---------------------------------------------------------------------------
/// karnameh
/// ---------------------------------------------------------------------------
///
/// karnameh publishes a *valuation* rather than an ad: for a given slug it
/// reports how far the 60th and 140th percentile asking prices sit from a
/// reference figure. Both are real market numbers and they bracket the spread,
/// so both are emitted as quotes.
///
/// The slug space is karnameh's own index (63 entries, 40 of which resolve),
/// and it is a flat mix of brands and popular models — so one lookup can
/// satisfy either. The map below is generated by
/// `tools/validate_karnameh_slugs.py`.
const Map<String, String> _karnamehSlugs = {
  'آریسان': 'Arisan',
  'اطلس': 'Atlas',
  'آئودی': 'Audi',
  'بک': 'BAC',
  'بایک': 'BAIC',
  'بی‌وای‌دی': 'BYD',
  'بیجینگ': 'Beijing',
  'چانگان': 'Changan',
  'چری': 'Chery',
  'سیتروئن': 'Citroen',
  'دنا': 'Dena',
  'دیگنیتی': 'Dignity',
  'دانگ فنگ': 'Dongfeng',
  'جک': 'JAC',
  'کی‌ام‌سی': 'KMC',
  'کیا': 'Kia',
  'لاماکو': 'Lamaco',
  'لاماری': 'Lamari',
  'لیپ': 'Leap',
  'لوکانو': 'Lucano',
  'ام‌جی': 'MG',
  'ام‌وی‌ام': 'MVM',
  'مکسوس': 'Maxus',
  'مزدا': 'Mazda',
  'بنز': 'Mercedes-Benz',
  'میتسوبیشی': 'Mitsubishi',
  'نیسان': 'Nissan',
  'اپل': 'Opel',
  'پژو': 'Peugeot',
  'پراید': 'Pride',
  'کوییک': 'Quick',
  'ریسپکت': 'Respect',
  'ری‌را': 'Rira',
  'رانا': 'Runna',
  'سهند': 'Sahand',
  'ساینا': 'Saina',
  'سمند': 'Samand',
  'زامیاد': 'Zamyad',
  'زوتی': 'Zotye',
  'اینرودز': 'inroads',
  // Model-level pages that exist but are not linked from the index page;
  // confirmed live by tools/probe_karnameh_extra_slugs.py.
  'تارا': 'Tara',
  'شاهین': 'Shahin',
  'فیدلیتی': 'Fidelity',
  'فونیکس': 'Fownix',
  'تیگارد': 'Tigard',
  'اکستریم': 'Xtrim',
  // Brand spellings that sit in the model-name position for mounted/imported
  // badges in the catalog ("سوزوکی گرند ویتارا" is filed under Iran Khodro).
  // These pages are brand rollups, so karnameh's own label is shown.
  'سوزوکی': 'Suzuki',
  'ام وی ام': 'MVM', // 'ام‌وی‌ام' is already mapped above.
  'امویام': 'MVM',
  'mvm': 'MVM',
  'suzuki': 'Suzuki',
};

/// Candidate karnameh slugs for a car, most specific first.
///
/// The model name is tried before the brand, because karnameh's index contains
/// model-level entries (Tarh/Tara, Quick, Dena) that are more precise than the
/// brand rollup. Falls back to a Latin transliteration of the brand so an
/// unlisted brand can still match.
List<String> karnamehSlugsFor(String brand, String brandRaw, String name) {
  final out = <String>[];

  void add(String? slug) {
    if (slug != null && !out.contains(slug)) out.add(slug);
  }

  // Model words first: "تارا" out of "ایرانخودرو تارا" is more precise than the
  // brand rollup, which averages the whole lineup.
  for (final token in _tokens(name)) {
    add(_karnamehSlug(token));
  }

  for (final candidate in [brand, brandRaw]) {
    add(_karnamehSlug(candidate));
  }

  return out;
}

/// Map lookup that tolerates case, ZWNJ and surrounding whitespace.
///
/// The catalog, the source site and the slug table disagree on all three:
/// `Iran Khodro` vs `ایرانخودرو`, `Tara` vs `tara`, `ری\u200cرا` vs `ری را`.
String? _karnamehSlug(String raw) {
  final direct = _karnamehSlugs[raw.trim()];
  if (direct != null) return direct;

  final key = _foldKey(raw);
  if (key.isEmpty) return null;
  for (final entry in _karnamehSlugs.entries) {
    if (_foldKey(entry.key) == key) return entry.value;
  }
  return null;
}

/// Normalises a name for map comparison: drop ZWNJ, diacritics and spacing.
String _foldKey(String input) => input
    .replaceAll('\u200c', '')
    .replaceAll(RegExp(r'[\u064B-\u0652\u0670\s\u200f\u200e]'), '')
    .toLowerCase();

/// Extracts karnameh's valuation bands from its `__NEXT_DATA__` payload.
///
/// Rather than parsing the whole Next.js blob, this reads the two named
/// numeric fields directly, which is what survives a layout change.
List<PriceQuote> _parseKarnameh(String body, Uri sourceUrl, String query) {
  final lo = RegExp(r'"average_60_percent_of_price"\s*:\s*(\d+)').firstMatch(body);
  final hi = RegExp(r'"average_140_percent_of_price"\s*:\s*(\d+)').firstMatch(body);
  final fa = RegExp(r'"brand_fa"\s*:\s*"([^"]+)"').firstMatch(body);
  final count = RegExp(r'"count"\s*:\s*(\d+)').firstMatch(body);

  if (lo == null || hi == null) return const [];

  final low = parseIntLoose(lo.group(1));
  final high = parseIntLoose(hi.group(1));
  if (!plausibleToman(low) || !plausibleToman(high)) return const [];

  final model = fa?.group(1) ?? query;
  final n = parseIntLoose(count?.group(1));

  return [
    PriceQuote(
      sourceName: 'کارنامه',
      sourceUrl: sourceUrl.toString(),
      toman: low!,
      modelLabel: n == null
          ? '$model · بازه پایین بازار'
          : '$model · بازه پایین بازار ($n مدل)',
      kind: PriceKind.used,
      listingId: 'karnameh-lo-${sourceUrl.pathSegments.last}',
    ),
    PriceQuote(
      sourceName: 'کارنامه',
      sourceUrl: sourceUrl.toString(),
      toman: high!,
      modelLabel: '$model · بازه بالای بازار',
      kind: PriceKind.used,
      listingId: 'karnameh-hi-${sourceUrl.pathSegments.last}',
    ),
  ];
}

/// ---------------------------------------------------------------------------
/// sheypoor
/// ---------------------------------------------------------------------------
///
/// sheypoor is Iran's second-largest classifieds site. Its Next.js app embeds
/// listing data as line-based JSON inside `self.__next_f.push()` flight
/// payloads. Each listing carries title, URL and a price reference that
/// resolves to an `{amount, currency}` object.
///
/// Brand/model pages like `/s/iran/car/peugeot` are server-rendered and
/// contain live listings, so no second hop is needed.
const Map<String, String> _sheypoorSlugs = {
  'peugeot': 'peugeot',
  'pride': 'pride',
  'samand': 'samand',
  'chery': 'chery',
  'renault': 'renault',
  'mvm': 'mvm',
  'kia': 'kia',
  'hyundai': 'hyundai',
  'toyota': 'toyota',
  'bmw': 'bmw',
  'changan': 'changan',
  'haval': 'haval',
  'dongfeng': 'dongfeng',
  'byd': 'byd',
  'mg': 'mg',
  'nissan': 'nissan',
  'mazda': 'mazda',
  'opel': 'opel',
  'skoda': 'skoda',
  'suzuki': 'suzuki',
  'citroen': 'citroen',
  'jac': 'jac',
  'gac': 'gac',
  'iran khodro': 'iran-khodro',
  'saipa': 'saipa',
  'fiat': 'fiat',
  'honda': 'honda',
  'mitsubishi': 'mitsubishi',
  'volkswagen': 'volkswagen',
  'landrover': 'landrover',
  'daewoo': 'daewoo',
  'fidelity': 'fidelity',
  'dignity': 'dignity',
  'fownix': 'fownix',
  'haima': 'haima',
  'lamari': 'lamari',
  'lamaco': 'lamaco',
  'lucano': 'lucano',
  'maanian': 'maanian',
  'maxus': 'maxus',
  'tigard': 'tigard',
  'venucia': 'venucia',
  'xtrim': 'xtrim',
  'zotye': 'zotye',
  'bestune': 'bestune',
  'geely': 'geely',
  'great wall': 'great-wall',
  'tank': 'tank',
  'leap motor': 'leap-motor',
  'max motor': 'max-motor',
  'aria': 'arya',
  'sinad': 'sinad',
  'changhe': 'changhe',
  // Persian model names that have their own pages
  'پراید': 'pride',
  'سمند': 'samand',
  'تیبا': 'tiba',
  'ساینا': 'saina',
  'کوییک': 'saipa-quick',
  'کوئیک': 'saipa-quick',
  'تارا': 'tara',
  'شاهین': 'shahin',
  'آریسان': 'arisan',
  'اطلس': 'atlas',
  'دنا': 'dena',
  'دنا پلاس': 'dena-plus',
  'رانا': 'runna',
  'سهند': 'sahand',
  'پارس': 'peugeot-pars',
  'پژو پارس': 'peugeot-pars',
  '۲۰۷': 'peugeot-207',
  '۲۰۶': 'peugeot-206',
  '۴۰۵': 'peugeot-405',
  '۲۰۰۸': 'peugeot-2008',
  'آریو': 'arrizo',
  'تیگو': 'chery-tiggo',
  'ام‌وی‌ام': 'mvm',
  'ام جی': 'mg',
  'زامیاد': 'zamyad',
  'فیدلیتی': 'fidelity',
  'دیگنیتی': 'dignity',
  'ری‌را': 'rira',
  'رسپکت': 'respect',
  'لاماری': 'lamari',
  'فونیکس': 'fownix',
  'تیگارد': 'tigard',
  'اکستریم': 'xtrim',
  'بسترن': 'bestune',
  'هایما': 'haima',
  'جک': 'jac',
  'چانگان': 'changan',
  'هاوال': 'haval',
  'کی‌ام‌سی': 'kmc',
  'کیا': 'kia',
  'هیوندای': 'hyundai',
  'تویوتا': 'toyota',
  'بی‌ام‌و': 'bmw',
  'نیسان': 'nissan',
  'مزدا': 'mazda',
  'میتسوبیشی': 'mitsubishi',
  'اپل': 'opel',
  'اشکودا': 'skoda',
  'سوزوکی': 'suzuki',
  'سیتروئن': 'citroen',
  'ولکس‌واگن': 'volkswagen',
  'دوو': 'daewoo',
  'بی‌وای‌دی': 'byd',
  'دانگ‌فنگ': 'dongfeng',
  'لندروور': 'landrover',
  'جی‌ای‌سی': 'gac',
  'جی‌پی': 'jac',
};

/// Resolves a catalog brand/model to a sheypoor slug.
String? sheypoorSlugFor(String brand, String brandRaw, String name) {
  void add(String? slug, List<String> out) {
    if (slug != null && !out.contains(slug)) out.add(slug);
  }

  final out = <String>[];

  // Model words first — sheypoor has model pages like /car/pride
  for (final token in _tokens(name)) {
    add(_sheypoorSlug(token), out);
  }

  for (final candidate in [brand, brandRaw]) {
    add(_sheypoorSlug(candidate), out);
  }

  return out.isEmpty ? null : out.first;
}

String? _sheypoorSlug(String raw) {
  final key = _foldKey(raw);
  if (key.isEmpty) return null;
  final direct = _sheypoorSlugs[key];
  if (direct != null) return direct;
  // Try without spaces so "great wall" → "greatwall" → "great-wall"
  final joined = key.replaceAll(RegExp(r'\s'), '');
  for (final entry in _sheypoorSlugs.entries) {
    if (entry.key.replaceAll(' ', '') == joined) return entry.value;
  }
  return null;
}

/// Parses sheypoor's Next.js flight data into [PriceQuote]s.
///
/// The page was addressed by a Latin slug (`/s/iran/car/tara`), so relevance
/// is filtered against [mustMatch] — the model's Persian words — not against
/// the slug itself, which can never occur inside a Persian ad title.
List<PriceQuote> _parseSheypoor(String body, Uri sourceUrl, List<String> mustMatch) {
  final out = <PriceQuote>[];
  final lookup = <String, dynamic>{};
  final entries = <(String, dynamic)>[];

  // Extract self.__next_f.push([1,"..."]) blocks. The string contains escaped
  // quotes (\"), so a naive regex won't work; we scan character by character.
  const pushStart = 'self.__next_f.push([1,"';
  var start = body.indexOf(pushStart);
  while (start != -1) {
    final contentStart = start + pushStart.length;
    var i = contentStart;
    var escaped = false;
    while (i < body.length - 2) {
      if (escaped) {
        escaped = false;
      } else if (body.codeUnitAt(i) == 0x5C) {
        escaped = true;
      } else if (body.codeUnitAt(i) == 0x22 &&
          body.codeUnitAt(i + 1) == 0x5D &&
          body.codeUnitAt(i + 2) == 0x29) {
        break;
      }
      i++;
    }
    if (i < body.length - 2) {
      final block = body.substring(contentStart, i);
      final unescaped = block
          .replaceAll(r'\n', '\n')
          .replaceAll('\\"', '"')
          .replaceAll('\\\\', '\\');
      for (var line in unescaped.split('\n')) {
        line = line.trim();
        if (line.isEmpty) continue;
        final colonIdx = line.indexOf(':');
        if (colonIdx <= 0) continue;
        final id = line.substring(0, colonIdx).trim();
        final jsonStr = line.substring(colonIdx + 1).trim();
        try {
          final obj = jsonDecode(jsonStr);
          entries.add((id, obj));
          lookup[id] = obj;
        } catch (_) {
          // Not valid JSON, skip.
        }
      }
    }
    start = body.indexOf(pushStart, i);
  }

  final queryTokens = mustMatch;

  for (final entry in entries) {
    final v = entry.$2;
    if (v is! Map) continue;
    if (!v.containsKey('title') || !v.containsKey('url')) continue;

    final title = (v['title'] ?? '').toString().trim();
    final url = (v['url'] ?? '').toString();
    if (title.isEmpty || url.isEmpty) continue;

    // Resolve price reference: "$ref" → ["\$inner"] → {amount, currency}
    final priceRef = v['price'];
    String? amount;
    if (priceRef is String && priceRef.startsWith('\$')) {
      final refKey = priceRef.substring(1);
      var priceObj = lookup[refKey];
      if (priceObj is List && priceObj.isNotEmpty) {
        final innerRef = priceObj[0];
        if (innerRef is String && innerRef.startsWith('\$')) {
          priceObj = lookup[innerRef.substring(1)];
        }
      }
      if (priceObj is Map) {
        amount = priceObj['amount']?.toString();
      }
    } else if (priceRef is Map) {
      amount = priceRef['amount']?.toString();
    }

    if (amount == null || amount == 'توافقی' || amount.isEmpty) continue;

    final toman = parseIntLoose(amount.replaceAll(',', ''));
    if (toman == null || !plausibleToman(toman)) continue;

    if (!_looksLikeWholeCar(title)) continue;

    final titleTokens = _tokens(title);
    if (queryTokens.isNotEmpty && !_covers(titleTokens, queryTokens)) continue;

    out.add(PriceQuote(
      sourceName: 'شیپور',
      sourceUrl: url,
      toman: toman,
      modelLabel: title,
      kind: _kindFromTitle(title),
    ));
  }

  return out;
}

/// ---------------------------------------------------------------------------
/// hamrah-mechanic
/// ---------------------------------------------------------------------------
///
/// همراه مکانیک publishes a per-brand valuation page at `/carprice/<brand>`
/// with one card per model showing the market price *range* ("بازه قیمت:
/// 275,000,000 ~ 375,000,000 تومان"). Both ends are real market figures, so
/// each is emitted as a quote, mirroring the karnameh bands.
const Map<String, String> _hamrahSlugs = {
  'audi': 'audi',
  'bac': 'bac',
  'bahman': 'bahmangroup',
  'baic': 'baic',
  'beijing': 'beijing',
  'bestune': 'bestune',
  'bmw': 'bmw',
  'byd': 'byd',
  'changan': 'changan',
  'chery': 'chery',
  'citroen': 'citroen',
  'daewoo': 'daewoo',
  'dayun': 'dayun',
  'dongfeng': 'dongfeng',
  'farda': 'fardamotors',
  'fiat': 'fiat',
  'foton': 'foton',
  'fownix': 'fownix',
  'gac': 'gakgono',
  'geely': 'geely',
  'great wall': 'greatwall',
  'haima': 'haima',
  'haval': 'haval',
  'honda': 'honda',
  'hongqi': 'hongqi',
  'hyundai': 'hyundai',
  'iran khodro': 'irankhodro',
  'ares': 'ares',
  'jac': 'jac',
  'jetta': 'getta',
  'kermanmotor kmc': 'kermanmotor',
  'kmc': 'kermanmotor',
  'kia': 'kia',
  'lamaco': 'lamaco',
  'lamari': 'lamari',
  'leap motor': 'leapmotor',
  'lucano': 'lucano',
  'maanian': 'maanian',
  'max motor': 'max-motor',
  'maxus': 'maxus',
  'mazda': 'mazda',
  'mercedes-benz': 'mercedesbenz',
  'mg': 'mg',
  'mitsubishi': 'mitsubishi',
  'mvm': 'mvm',
  'nissan': 'nissan',
  'opel': 'opel',
  'parskhodro': 'parskhodro',
  'peugeot': 'peugeot',
  'renault': 'renault',
  'saipa': 'saipa',
  'skoda': 'skoda',
  'suzuki': 'suzuki',
  'swm': 'swm',
  'tank': 'tank',
  'tigard': 'tigard',
  'toyota': 'toyota',
  'venocia': 'venucia',
  'volkswagen': 'volkswagen',
  'xtrim': 'xtrim',
  'zotye': 'zotye',
  'modiran khodro': 'modirankhodro',
  'bahman group': 'bahmangroup',
  'farda motors': 'fardamotors',
};

/// Resolves a catalog brand to its hamrah-mechanic slug, or null.
String? hamrahSlugFor(String brand) => _hamrahSlugs[brand.trim().toLowerCase()];

/// Extracts the price-range cards from a hamrah-mechanic brand page.
///
/// Rows are filtered against [mustMatch] (the model's words, brand stripped)
/// because one page carries the whole brand's lineup.
List<PriceQuote> _parseHamrah(String body, Uri sourceUrl, List<String> mustMatch) {
  final out = <PriceQuote>[];

  // Each card: a titled review link followed by a price-range span pair.
  final card = RegExp(
    r'<a class="modelCard_header-title__[^"]*" href="(/carreview/[^"]+)"'
    r'>([^<]+)</a>(.*?)modelCard_price-number__[^"]*">'
    r'([\d.,]+)<!-- --> ~ <!-- -->([\d.,]+)',
    dotAll: true,
  ).allMatches(body);

  for (final m in card) {
    final path = m.group(1)!;
    final name = m.group(2)!.trim();
    final lo = parseIntLoose(m.group(4));
    final hi = parseIntLoose(m.group(5));
    if (lo == null || hi == null) continue;
    if (!_covers(_tokens(name), mustMatch)) continue;

    final page = Uri.parse('https://hamrah-mechanic.com$path');
    if (plausibleToman(lo)) {
      out.add(PriceQuote(
        sourceName: 'همراه مکانیک',
        sourceUrl: page.toString(),
        toman: lo,
        modelLabel: '$name · کف بازه بازار',
        kind: PriceKind.used,
        listingId: 'hamrah-lo-$path',
      ));
    }
    if (plausibleToman(hi) && hi != lo) {
      out.add(PriceQuote(
        sourceName: 'همراه مکانیک',
        sourceUrl: page.toString(),
        toman: hi,
        modelLabel: '$name · سقف بازه بازار',
        kind: PriceKind.used,
        listingId: 'hamrah-hi-$path',
      ));
    }
  }
  return out;
}

/// ---------------------------------------------------------------------------
/// khodroshop
/// ---------------------------------------------------------------------------
///
/// خودروشاپ publishes one giant server-rendered price table at `/prices` —
/// every tracked model × year × price type (کارخانه / نمایندگی / بازار).
/// The whole table is fetched and filtered client-side against the viewed
/// model, so no slug resolution is needed and coverage is the entire catalog
/// in one request.
List<PriceQuote> _parseKhodroshop(String body, Uri sourceUrl, List<String> mustMatch) {
  final out = <PriceQuote>[];

  final row = RegExp(
    r'<div class="modern-price-row">.*?mp-title">([^<]*)</span>'
    r'(.*?)mp-year-col">.*?<span>(\d*)</span>.*?mp-price-wrap">\s*([\d.,]+)'
    r'\s*<span>تومان</span>.*?mp-badge price-type-([^"]*)"',
    dotAll: true,
  ).allMatches(body);

  for (final m in row) {
    final title = m.group(1)!.trim();
    final subs = RegExp(r'mp-subtitle">([^<]*)').allMatches(m.group(2) ?? '')
        .map((e) => e.group(1)!.trim())
        .where((s) => s.isNotEmpty)
        .join(' ');
    final year = m.group(3)!.trim();
    final price = parseIntLoose(m.group(4));
    final badge = m.group(5)!.trim();
    if (price == null || !plausibleToman(price)) continue;

    final name = '$title $subs'.trim();
    if (!_covers(_tokens(name), mustMatch)) continue;

    final factory = badge == 'قیمت کارخانه';
    final label = [
      if (name.isNotEmpty) name,
      if (year.isNotEmpty) 'مدل $year',
      if (badge.isNotEmpty) badge,
    ].join(' · ');

    out.add(PriceQuote(
      sourceName: 'خودروشاپ',
      sourceUrl: sourceUrl.toString(),
      toman: price,
      modelLabel: label,
      kind: factory ? PriceKind.newCar : PriceKind.used,
      listingId: 'ks-${_foldKey(name)}-$year-$badge',
    ));
  }
  return out;
}

/// ---------------------------------------------------------------------------
/// khodro45 (خودرو ۴۵)
/// ---------------------------------------------------------------------------
///
/// khodro45 keeps a WordPress news section under `/mag/` whose per-model
/// "قیمت کارخانه" posts each carry a factory-price table. The WP REST search
/// endpoint resolves a model name to those posts, so this is a two-stage
/// source: stage 1 is the search JSON, stage 2 is the article's table.
///
/// Tables are not shaped uniformly: Iran Khodro's publishes
/// «بهای کارخانه (ریال)» and «قیمت مصرف‌کننده (ریال)» columns, while other
/// brands use «نام خودرو / قیمت کارخانه (تومان)». Columns are therefore
/// resolved from the header row, and ریal figures are converted to تومان.
Uri khodro45SearchUri(String query) {
  // WP search is a literal word-AND; z4car and khodro45 titles spell "گراند"
  // where the catalog says "گرند". Normalise so the query can hit.
  final q = query.replaceAll('\u200c', ' ').replaceAll('گرند', 'گراند');
  return Uri.https('khodro45.com', '/mag/wp-json/wp/v2/search', {
    'search': q.trim(),
    'per_page': '5',
  });
}

/// Stage-1 links: every search hit whose title names the viewed model.
List<Uri> _khodro45Links(String body, Uri listingUrl, List<String> mustMatch) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return const [];
  }
  if (decoded is! List) return const [];

  final out = <Uri>[];
  for (final item in decoded.whereType<Map>()) {
    final title = (item['title'] ?? '').toString();
    final url = Uri.tryParse((item['url'] ?? '').toString());
    if (url == null || title.isEmpty) continue;
    if (!_covers(_tokens(title), mustMatch)) continue;
    out.add(url);
    if (out.length >= 3) break;
  }
  return out;
}

/// The plain-text cells of one `<tr>` chunk, tags stripped.
///
/// Rows are located with a lookahead so the last row of a table — which z4car
/// sometimes leaves unclosed — still yields its cells.
List<String> _rowCells(String rowHtml) => RegExp(
      r'<t[dh][^>]*>(.*?)</t[dh]>',
      dotAll: true,
    ).allMatches(rowHtml).map((m) => _stripTags(m.group(1) ?? '').trim()).toList();

/// Rows of a table body chunk, as cell lists.
List<List<String>> _tableRows(String tableHtml) => RegExp(
      r'<tr[^>]*>(.*?)(?=</tr>|$)',
      dotAll: true,
    )
        .allMatches(tableHtml)
        .map((r) => _rowCells(r.group(1)!))
        .where((cells) => cells.isNotEmpty)
        .toList(growable: false);

/// Parses one khodro45 article page's factory-price tables.
List<PriceQuote> _parseKhodro45Article(
  String body,
  Uri pageUrl,
  List<String> mustMatch,
) {
  final out = <PriceQuote>[];

  for (final table in RegExp(
    r'<table[^>]*>(.*?)</table>',
    dotAll: true,
  ).allMatches(body)) {
    final rows = _tableRows(table.group(1) ?? '');
    if (rows.length < 2) continue;

    // Resolve price columns from whichever header row the table uses:
    // IKCO tables carry «بهای کارخانه (ریال)» + «قیمت مصرف‌کننده (ریال)»,
    // other brands a single «قیمت کارخانه (تومان)».
    int? factoryCol;
    int? consumerCol;
    int? nameCol;
    var factoryInRial = false;
    var consumerInRial = false;
    for (final cells in rows) {
      var sawPriceHeader = false;
      for (var i = 0; i < cells.length; i++) {
        final folded = _foldText(cells[i]);
        final isRial = folded.contains('ریال');
        if ((folded.contains('قیمت') || folded.contains('بهای')) &&
            (isRial || folded.contains('تومان'))) {
          sawPriceHeader = true;
          if (folded.contains('مصرف')) {
            if (consumerCol == null) {
              consumerCol = i;
              consumerInRial = isRial;
            }
          } else if (factoryCol == null) {
            factoryCol = i;
            factoryInRial = isRial;
          }
        } else if (folded.contains('نام') || folded.contains('شرح')) {
          nameCol ??= i;
        }
      }
      if (sawPriceHeader) break;
    }
    final consumer = consumerCol;
    final factory = factoryCol;
    final priceCol = consumer ?? factory;
    if (priceCol == null) continue;
    final inRial = priceCol == consumer ? consumerInRial : factoryInRial;
    final priceLabel = priceCol == consumer
        ? 'قیمت مصرف‌کننده'
        : 'قیمت کارخانه';

    for (final cells in rows) {
      if (cells.length <= priceCol) continue;
      final raw = cells[priceCol].replaceAll(',', '').replaceAll('٬', '');
      // Persian/Arabic-Indic digits too — khodro45's tables write ۲۴٬۷۰۲…,
      // where Dart's \d matches nothing.
      final numMatch = RegExp(r'[0-9۰-۹٠-٩][0-9۰-۹٠-٩،٫\s]*')
          .firstMatch(raw);
      if (numMatch == null) continue; // header row or an empty cell
      var toman = parseIntLoose(numMatch.group(0));
      if (toman == null) continue;
      if (inRial) toman = irrToToman(toman);
      if (!plausibleToman(toman)) continue;

      final name = nameCol != null && nameCol < cells.length
          ? cells[nameCol]
          : cells.take(priceCol).join(' ').trim();
      if (name.isEmpty || !_covers(_tokens(name), mustMatch)) continue;

      out.add(PriceQuote(
        sourceName: 'خودرو۴۵',
        sourceUrl: pageUrl.toString(),
        toman: toman,
        modelLabel: '$name · $priceLabel',
        kind: PriceKind.newCar,
        listingId: 'k45-${_foldKey(name)}',
      ));
    }
  }
  return out;
}

/// ---------------------------------------------------------------------------
/// z4car (زدفورکار)
/// ---------------------------------------------------------------------------
///
/// z4car is a WordPress site with a `carprice` post type: `/price/<brand>/…`
/// pages carry two tables — «قيمت بازار (تومان)» per trim and a monthly
/// «custom-tr-carprice-company» factory table. Model pages are found via the
/// site's own search (`/?s=<query>&post_type=carprice`), so this is a
/// two-stage source: stage 1 lists the matching price pages, stage 2 reads
/// the tables off each one.
Uri z4carSearchUri(String query) {
  // WP search is a literal word-AND: z4car's own titles spell Grand Vitara as
  // «گراند», while the catalog says «گرند». Normalise that one difference so
  // the search can hit.
  final q = query.replaceAll('\u200c', ' ').replaceAll('گرند', 'گراند');
  return Uri.https('z4car.com', '/', {
    's': q.trim(),
    'post_type': 'carprice',
  });
}

/// Stage-1 links: `/price/<brand>/<slug>` anchors whose text names the model.
List<Uri> _z4carLinks(String body, Uri listingUrl, List<String> mustMatch) {
  final anchors = RegExp(
    r'<a[^>]*href="(https://z4car\.com/price/[^"]+)"[^>]*>(.*?)</a>',
    dotAll: true,
  ).allMatches(body);

  final seen = <String>{};
  final out = <Uri>[];
  for (final m in anchors) {
    final url = Uri.tryParse(m.group(1)!);
    if (url == null) continue;
    final text = _stripTags(m.group(2) ?? '').trim();
    if (text.isEmpty) continue;
    if (!_covers(_tokens(text), mustMatch)) continue;
    if (!seen.add(url.toString())) continue;
    out.add(url);
    if (out.length >= 3) break;
  }
  return out;
}

/// Parses one z4car price page: its market-table trims plus the latest
/// factory-table row.
List<PriceQuote> _parseZ4carPage(String body, Uri pageUrl, List<String> mustMatch) {
  final out = <PriceQuote>[];

  // The page's own model name, e.g. «قیمت تارا توربو اتومات» in a <strong>.
  final pageTitle = RegExp(
    r'<strong>\s*(قیمت[^<]{3,80})</strong>',
  ).firstMatch(body)?.group(1)?.trim() ??
      '';
  // The page was already picked by the model-gated search links, so the
  // title carries the model words; rows only have to not contradict it.
  bool relevant(String text) =>
      mustMatch.isEmpty || _covers(_tokens('$pageTitle $text'), mustMatch);

  // Market table: rows of (tip name, بازار price, change) under a `td-head`.
  for (final table in RegExp(
    r'<table[^>]*class="custom-tr-carprice"[^>]*>(.*?)</table>',
    dotAll: true,
  ).allMatches(body)) {
    final rows = RegExp(r'<tr[^>]*>(.*?)</tr>', dotAll: true)
        .allMatches(table.group(1) ?? '')
        .map((r) => _rowCells(r.group(1)!))
        .toList(growable: false);
    for (final cells in rows) {
      if (cells.length < 2) continue;
      final tip = cells[0];
      final toman = parseIntLoose(cells[1].replaceAll(',', ''));
      if (tip.isEmpty || tip.contains('قيمت') || tip.contains('قیمت')) {
        continue; // header row
      }
      if (toman == null || !plausibleToman(toman)) continue;
      if (!relevant(tip)) continue;
      out.add(PriceQuote(
        sourceName: 'Z4Car',
        sourceUrl: pageUrl.toString(),
        toman: toman,
        modelLabel: [
          if (pageTitle.isNotEmpty) pageTitle.replaceFirst('قیمت', '').trim(),
          if (tip.isNotEmpty) tip,
          'قیمت بازار',
        ].join(' · '),
        kind: PriceKind.used,
        listingId: 'z4-mkt-${_foldKey('$pageTitle $tip')}',
      ));
    }
  }

  // Company (factory) table: month × trim columns, latest month first row.
  final company = RegExp(
    r'<table[^>]*class="custom-tr-carprice[^"]*company[^>]*>(.*?)</table>',
    dotAll: true,
  ).firstMatch(body);
  if (company != null) {
    final rows = RegExp(r'<tr[^>]*>(.*?)</tr>', dotAll: true)
        .allMatches(company.group(1) ?? '')
        .map((r) => _rowCells(r.group(1)!))
        .where((c) => c.isNotEmpty)
        .toList(growable: false);
    if (rows.length >= 2) {
      final header = rows.first;
      final latest = rows[1];
      for (var i = 1; i < header.length && i < latest.length; i++) {
        final toman = parseIntLoose(latest[i].replaceAll(',', ''));
        final trim = header[i];
        if (toman == null || !plausibleToman(toman)) continue;
        if (trim.isEmpty) continue;
        if (!relevant(trim)) continue;
        out.add(PriceQuote(
          sourceName: 'Z4Car',
          sourceUrl: pageUrl.toString(),
          toman: toman,
          modelLabel: [
            if (pageTitle.isNotEmpty) pageTitle.replaceFirst('قیمت', '').trim(),
            if (trim.isNotEmpty) trim,
            'قیمت کارخانه ${latest[0]}'.trim(),
          ].join(' · '),
          kind: PriceKind.newCar,
          listingId: 'z4-fac-${_foldKey('$pageTitle $trim ${latest[0]}')}',
        ));
      }
    }
  }
  return out;
}

/// The sources queried on every detail open, in priority order.
final List<PriceSource> runtimePriceSources = [
  // Divar is the only source that returns per-ad, per-model listings with a
  // working deep link, so it leads.
  PriceSource(
    id: 'divar',
    label: 'دیوار',
    method: 'POST',
    buildUri: (q) => Uri.parse('https://api.divar.ir/v8/postlist/w/search'),
    body: _divarBody,
    headers: const {'Content-Type': 'application/json'},
    parse: _parseDivar,
  ),
  PriceSource(
    id: 'bama',
    label: 'باما',
    buildUri: (q) => Uri.parse('https://bama.ir/car/$q'),
    parse: _parseBamaListing,
    follow: _parseBamaDetail,
    argKind: SourceArgKind.bamaSlug,
  ),
  PriceSource(
    id: 'karnameh',
    label: 'کارنامه',
    buildUri: (q) => Uri.parse('https://www.karnameh.com/car-price/$q'),
    parse: _parseKarnameh,
    argKind: SourceArgKind.karnamehSlug,
  ),
  PriceSource(
    id: 'carir',
    label: 'کار.آی‌آر',
    buildUri: (q) => Uri.parse('https://car.ir/prices/$q'),
    parse: _reject,
    parseScoped: _parseCarir,
    argKind: SourceArgKind.carirSlug,
  ),
  PriceSource(
    id: 'sheypoor',
    label: 'شیپور',
    buildUri: (q) => Uri.parse('https://www.sheypoor.com/s/iran/car/$q'),
    parse: _reject,
    parseScoped: _parseSheypoor,
    argKind: SourceArgKind.sheypoorSlug,
  ),
  PriceSource(
    id: 'hamrah',
    label: 'همراه مکانیک',
    buildUri: (q) => Uri.parse('https://hamrah-mechanic.com/carprice/$q/'),
    parse: _reject,
    parseScoped: _parseHamrah,
    argKind: SourceArgKind.hamrahSlug,
  ),
  PriceSource(
    id: 'khodroshop',
    label: 'خودروشاپ',
    buildUri: (q) => Uri.parse('https://khodroshop.ir/prices'),
    parse: _reject,
    parseScoped: _parseKhodroshop,
    argKind: SourceArgKind.none,
  ),
  // khodro45's mag section is WordPress: its REST search resolves a model name
  // to factory-price posts, each carrying a real price table. Two hops.
  PriceSource(
    id: 'khodro45',
    label: 'خودرو۴۵',
    buildUri: khodro45SearchUri,
    parse: _reject,
    links: _khodro45Links,
    follow: _parseKhodro45Article,
  ),
  // z4car publishes a per-model price page (market trims + factory history);
  // the site's own search over the `carprice` post type finds them.
  PriceSource(
    id: 'z4car',
    label: 'زدفورکار',
    buildUri: z4carSearchUri,
    parse: _reject,
    links: _z4carLinks,
    follow: _parseZ4carPage,
  ),
];

/// Fallback parser for sources whose [PriceSource.parseScoped] carries the
/// real logic; the crawler never reaches this.
List<PriceQuote> _reject(String body, Uri sourceUrl, String query) => const [];
