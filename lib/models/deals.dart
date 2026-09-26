/// Scoring for the «فرصت‌های زیر بازار» feature: which classified quotes are
/// genuinely below the market, and which are bait.
///
/// The cheapest ad on Divar is usually cheap *for a reason* — below-market
/// pricing is the classic scam pattern, alongside مشکل مدارک, تصادفی and
/// mislabeled trims. This engine therefore never outputs a flat "cheapest"
/// list; every quote is compared against a *reference median of its own kind
/// and model year*, then screened for suspicion signals, and every result
/// carries a human-readable reason. A confidently wrong "deal" is worse than
/// no deal — the app's whole value is prices you can believe.
///
/// Pure logic, no Flutter imports: the UI is a thin shell over [scoreQuotes],
/// which keeps the future paywall trivial (free tier can blur the output
/// without touching the engine).
library;

import 'price.dart';
import 'price_format.dart';

/// Named thresholds, kept in one place with their rationale so they can be
/// tuned from real data later — and so the tuning itself can become part of
/// the premium story.
abstract final class DealThresholds {
  /// A quote at or below this percentile of its reference group counts as
  /// below-market. P15 keeps "cheap but plausible" out; the classifieds floor
  /// is noisy and P15 trims most of the noise.
  static const int belowMarketPercentile = 15;

  /// Quotes below this fraction of the reference median are almost certainly
  /// bait (scam, مشکل مدارک, wrong car). They are labelled «مشکوک», never
  /// «فرصت», regardless of how attractive the number looks.
  static const double suspiciousRatio = 0.55;

  /// Minimum number of priced quotes in a reference group before its median
  /// is trusted. Below this, the band is too thin to call anything a deal —
  /// better to say nothing than to be confidently wrong.
  static const int minGroupSize = 5;

  /// Ad-title words that raise the suspicion score. Persian classifieds are
  /// extremely consistent about these markers.
  static const List<String> riskWords = [
    'فوری',
    'قسطی',
    'معاوضه',
    'تصادف',
    'تصادفی',
    'رنگ‌شدگی',
    'رنگ شدگی',
    'رنگ‌شده',
    'مصارف',
    'خط و خش',
  ];

  /// Words that actively discount the risk: the ad declares its flaw, which
  /// is what an honest seller looks like compared to silence.
  static const List<String> honestWords = [
    'بیمه کامل',
    'بدون رنگ',
    'صفر کیلومتر',
    'کارخانه',
    'مواظبت شده',
    'در حد نو',
  ];

  /// How many risk signals an ad may carry before a below-market price stops
  /// being a «فرصت» even above the bait floor.
  static const int maxRiskSignals = 1;
}

/// The verdict for one cheap quote.
enum DealVerdict {
  /// Below market, plausible, worth contacting.
  deal('فرصت'),

  /// Cheap but the signals say walk away — shown, but labelled.
  suspicious('مشکوک'),

  /// Within the normal market — the deals section does not list it.
  normal('معمولی');

  const DealVerdict(this.label);

  final String label;
}

/// A classified quote scored against the used-car market band.
class ScoredDeal {
  const ScoredDeal({
    required this.quote,
    required this.verdict,
    required this.percentBelowMedian,
    required this.referenceMedian,
    required this.reasons,
  });

  final PriceQuote quote;

  final DealVerdict verdict;

  /// How far below the reference median, as 0–100. 12 means 12% below.
  final int percentBelowMedian;

  /// The median this quote was compared against, in تومان.
  final int referenceMedian;

  /// Short Persian reason lines, shown verbatim under the price. Always
  /// present for deals and suspicious rows.
  final List<String> reasons;
}

/// The reference group used to judge one quote: same price kind, same model
/// year when the ad states one. Year-grouping matters more than anything
/// else here — without it, every 1389 ad reads as a steal against a 1405
/// median.
abstract final class DealGrouper {
  /// Extracts the model year from a listing label, as a 4-digit Solar Hijri
  /// year (13xx/14xx). Handles both Latin and Persian digits, and the
  /// «مدل ۱۴۰۲» / «مدل: 1402» / «، ۱۳۹۶» shapes seen in the wild.
  static int? modelYearOf(String label) {
    if (label.isEmpty) return null;
    final normalized = _toLatinDigits(label);
    final matches = RegExp(r'\b(1[34]\d{2})\b').allMatches(normalized);
    return matches.isEmpty ? null : int.parse(matches.last.group(1)!);
  }

  /// Folds Persian/Arabic-Indic digits to Latin so the year regex is simple.
  static String _toLatinDigits(String input) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final fi = fa.indexOf(ch);
      final ai = ar.indexOf(ch);
      if (fi >= 0) {
        buffer.write(fi);
      } else if (ai >= 0) {
        buffer.write(ai);
      } else {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }

  /// The reference group for [quote]: priced quotes of the same kind, scoped
  /// to the quote's own model year when it carries one.
  ///
  /// A quote with no stated year is judged against its whole price kind. A
  /// quote WITH a stated year is judged only against that year — and when
  /// the same-year group is too thin, this returns nothing rather than
  /// falling back, so a lone «مدل 1389» ad is never graded against a 1402
  /// median (it would always look like bait, or worse, like a deal).
  static List<PriceQuote> referenceGroup(
    PriceQuote quote,
    List<PriceQuote> allPriced,
  ) {
    final pool = allPriced
        .where((q) => q.toman > 0 && q.kind == quote.kind)
        .toList();
    final year = modelYearOf(quote.modelLabel);
    if (year == null) return pool;

    final sameYear = pool
        .where((q) => modelYearOf(q.modelLabel) == year)
        .toList();
    return sameYear.length >= DealThresholds.minGroupSize ? sameYear : const [];
  }
}

/// Scores classified quotes against their own reference groups.
abstract final class DealScorer {
  /// Scores every quote against its reference group and returns only the
  /// rows worth showing: deals first (deepest first), then suspicious rows.
  ///
  /// [quotes] is the full quote set for the car (all kinds); the engine
  /// filters to priced, used-market rows itself. Returns an empty list when
  /// the market has no trustworthy band at all — the caller shows a
  /// «قیمت مرجع کافی نیست» state rather than inventing verdicts.
  static List<ScoredDeal> scoreQuotes(List<PriceQuote> quotes) {
    final priced = quotes
        .where((q) => q.toman > 0 && q.kind != PriceKind.installment)
        .toList();
    if (priced.length < DealThresholds.minGroupSize) return const [];

    final scored = <ScoredDeal>[];
    final seen = <String>{};
    for (final quote in priced) {
      // De-duplicate on the same key the price section uses, so the same ad
      // resurfacing under two query strings is not scored twice.
      final key = quote.listingId.isNotEmpty
          ? quote.listingId
          : '${quote.sourceUrl}|${quote.toman}';
      if (!seen.add(key)) continue;

      final group = DealGrouper.referenceGroup(quote, priced);
      if (group.length < DealThresholds.minGroupSize) continue;

      final median = _median(group.map((q) => q.toman).toList());
      if (median <= 0) continue;

      final ratio = quote.toman / median;
      // At/above the median is definitionally not a deal; skip early.
      if (ratio >= 1.0) continue;

      final percentBelow = ((1 - ratio) * 100).round();
      final signals = _riskSignals(quote);
      final honestDiscount = _honestDiscount(quote);

      final DealVerdict verdict;
      final reasons = <String>[];
      if (ratio <= DealThresholds.suspiciousRatio) {
        verdict = DealVerdict.suspicious;
        reasons.add('قیمت به‌شدت غیرعادی است (${_pct(percentBelow)} زیر میانه)');
        if (signals.isNotEmpty) reasons.add('نشانه‌ها: ${signals.join('، ')}');
      } else if (percentBelow >= 100 - DealThresholds.belowMarketPercentile ||
          ratio <= 1 - DealThresholds.belowMarketPercentile / 100) {
        // Both expressions are the same cut written two ways; keep the ratio
        // form as the authority.
        if (signals.length > DealThresholds.maxRiskSignals && !honestDiscount) {
          verdict = DealVerdict.suspicious;
          reasons.add('نشانه‌های خطر: ${signals.join('، ')}');
        } else {
          verdict = DealVerdict.deal;
          final year = DealGrouper.modelYearOf(quote.modelLabel);
          if (year != null) {
            reasons.add('${_pct(percentBelow)} زیر میانه · مدل ${_fa(year)}');
          } else {
            reasons.add('${_pct(percentBelow)} زیر میانه بازار');
          }
          if (signals.isNotEmpty) {
            reasons.add('با احتیاط: ${signals.join('، ')}');
          }
        }
      } else {
        verdict = DealVerdict.normal;
      }

      if (verdict == DealVerdict.normal) continue;
      scored.add(
        ScoredDeal(
          quote: quote,
          verdict: verdict,
          percentBelowMedian: percentBelow,
          referenceMedian: median,
          reasons: reasons,
        ),
      );
    }

    scored.sort((a, b) {
      // Deals first, deepest below median first; suspicious rows trail.
      if (a.verdict != b.verdict) {
        return a.verdict == DealVerdict.deal ? -1 : 1;
      }
      return b.percentBelowMedian.compareTo(a.percentBelowMedian);
    });
    return scored;
  }

  /// Risk words found in the ad title.
  static List<String> _riskSignals(PriceQuote quote) => [
    for (final word in DealThresholds.riskWords)
      if (quote.modelLabel.contains(word)) word,
  ];

  /// True when the ad declares its condition honestly enough to forgive a
  /// risk word (e.g. «رنگ‌شدگی» disclosed alongside «بیمه کامل»).
  static bool _honestDiscount(PriceQuote quote) => DealThresholds
      .honestWords
      .any(quote.modelLabel.contains);

  static int _median(List<int> values) {
    values.sort();
    final mid = values.length ~/ 2;
    if (values.length.isOdd) return values[mid];
    return ((values[mid - 1] + values[mid]) / 2).round();
  }

  static String _pct(int value) => '${PriceFormat.group(value)}٪';

  static String _fa(int value) => PriceFormat.group(value);
}
