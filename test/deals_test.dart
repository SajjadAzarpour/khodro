import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/deals.dart';
import 'package:khodro/models/price.dart';
import 'package:khodro/services/price_crawler.dart';

/// Fixture builder: a used quote with the given price and label.
PriceQuote usedQuote(
  int toman, {
  String label = 'تارا مدل 1402',
  String source = 'دیوار',
  String id = '',
  String url = 'https://divar.ir/v/x',
}) => PriceQuote(
  sourceName: source,
  sourceUrl: id.isEmpty ? '$url/$toman' : url,
  toman: toman,
  modelLabel: label,
  kind: PriceKind.used,
  listingId: id,
);

/// A believable 1402 used market: median 2,000,000,000 across 8 ads.
List<PriceQuote> tightMarket() => [
  usedQuote(1900000000),
  usedQuote(1950000000),
  usedQuote(2000000000),
  usedQuote(2000000000),
  usedQuote(2050000000),
  usedQuote(2100000000),
  usedQuote(2150000000),
  usedQuote(2200000000),
];

void main() {
  group('DealGrouper.modelYearOf', () {
    test('reads Latin and Persian years from wild labels', () {
      expect(DealGrouper.modelYearOf('تارا مدل 1402 اتومات'), 1402);
      expect(DealGrouper.modelYearOf('تارا مدل ۱۴۰۲'), 1402);
      expect(DealGrouper.modelYearOf('سراتو، مدل: 1396، فول'), 1396);
    });

    test('returns null when no year appears', () {
      expect(DealGrouper.modelYearOf('تارا فول آپشن'), isNull);
    });
  });

  group('DealScorer.scoreQuotes', () {
    test('flags a clearly cheap ad as a deal with a reason', () {
      final quotes = [...tightMarket(), usedQuote(1700000000)];

      final deals = DealScorer.scoreQuotes(quotes);
      expect(deals, hasLength(1));
      expect(deals.single.verdict, DealVerdict.deal);
      expect(deals.single.quote.toman, 1700000000);
      expect(deals.single.percentBelowMedian, greaterThan(10));
      expect(deals.single.reasons, isNotEmpty);
    });

    test('never sells bait: below-floor quotes become suspicious', () {
      final quotes = [...tightMarket(), usedQuote(800000000)];

      final deals = DealScorer.scoreQuotes(quotes);
      final bait = deals.singleWhere((d) => d.quote.toman == 800000000);
      expect(bait.verdict, DealVerdict.suspicious);
      expect(bait.reasons.join(' '), contains('غیرعادی'));
    });

    test('risk words push a moderately cheap ad to suspicious', () {
      final quotes = [
        ...tightMarket(),
        usedQuote(1700000000, label: 'فوری تارا مدل 1402 تصادفی'),
      ];

      final deals = DealScorer.scoreQuotes(quotes);
      expect(deals.single.verdict, DealVerdict.suspicious);
    });

    test('an honest disclosure rescues a flagged ad', () {
      final quotes = [
        ...tightMarket(),
        usedQuote(1700000000, label: 'تارا مدل 1402 بیمه کامل بدون رنگ'),
      ];

      final deals = DealScorer.scoreQuotes(quotes);
      expect(deals.single.verdict, DealVerdict.deal);
    });

    test('normal-priced ads are not listed', () {
      final deals = DealScorer.scoreQuotes(tightMarket());
      expect(deals, isEmpty);
    });

    test('a thin market yields no verdicts at all', () {
      final deals = DealScorer.scoreQuotes([
        usedQuote(2000000000),
        usedQuote(1000000000),
      ]);
      expect(deals, isEmpty);
    });

    test('year grouping keeps an old cheap model from looking like a deal',
        () {
      // Eight 1402 ads plus one lone cheap 1389 ad: with year grouping the
      // 1389 ad has no valid same-year band, so it must not be scored as a
      // deal against the 1402 median.
      final quotes = [
        ...tightMarket(),
        usedQuote(400000000, label: 'پراید مدل 1389'),
      ];

      final deals = DealScorer.scoreQuotes(quotes);
      expect(deals, isEmpty);
    });

    test('installment rows are excluded from scoring', () {
      final quotes = [
        ...tightMarket(),
        PriceQuote(
          sourceName: 'دیوار',
          sourceUrl: 'https://divar.ir/v/q',
          toman: 300000000,
          modelLabel: 'تارا اقساطی مدل 1402',
          kind: PriceKind.installment,
        ),
      ];

      expect(DealScorer.scoreQuotes(quotes), isEmpty);
    });

    test('duplicate ads (same listing id) are scored once', () {
      final quotes = [
        ...tightMarket(),
        usedQuote(1700000000, id: 'abc'),
        usedQuote(1700000000, id: 'abc'),
      ];

      final deals = DealScorer.scoreQuotes(quotes);
      expect(deals, hasLength(1));
    });

    test('deals sort deepest-first and trail suspicious rows', () {
      final quotes = [
        ...tightMarket(),
        usedQuote(1700000000, url: 'https://divar.ir/v/deal'),
        usedQuote(800000000, url: 'https://divar.ir/v/bait'),
      ];

      final deals = DealScorer.scoreQuotes(quotes);
      expect(deals.first.verdict, DealVerdict.deal);
      expect(deals.last.verdict, DealVerdict.suspicious);
    });
  });

  group('PriceCrawler.fetchDeals plumbing', () {
    test('the deals source filter keeps classifieds only', () {
      expect(PriceCrawler.dealSourceIds, {'divar', 'bama', 'sheypoor'});
      // The valuation/factory tables must never contribute "cheap" rows:
      // they define the market, they don't undercut it.
      expect(PriceCrawler.dealSourceIds.contains('karnameh'), isFalse);
      expect(PriceCrawler.dealSourceIds.contains('carir'), isFalse);
    });
  });
}
