/// Similar models to a given car, ranked by market price proximity.
///
/// The product direction's third question is «با این قیمت، چه گزینه‌های بهتری
/// برای مقایسه وجود دارد؟». This answers it with data the catalog already
/// holds: candidates are same-body-class models, and the price comparison is
/// against the bundled price snapshot ([PriceRepository]), so the suggestion
/// works offline and never depends on the live crawl succeeding.
///
/// Precision over recall, matching the price feed's own stance: a confidently
/// wrong rival is worse than no rival row.
library;

import 'car.dart';
import 'price_repository.dart';

/// One suggested rival: the car plus the price basis it was ranked on.
class RivalCar {
  const RivalCar({required this.car, required this.basis, required this.kind});

  final Car car;

  /// The reference price in تومان that placed this car next to the anchor.
  final int basis;

  /// Which price band [basis] came from — shown as the row's footnote so the
  /// number is never ambiguous.
  final RivalBasis kind;
}

/// Why a candidate carries the price it does.
enum RivalBasis {
  /// The candidate's reference price is a صفر/نو quote.
  newCar('قیمت نو'),

  /// The candidate only has کارکرده quotes; its reference price is the used
  /// average, which must be read as such when compared to a صفر price.
  used('میانگین کارکرده');

  const RivalBasis(this.label);

  final String label;
}

/// Picks up to [limit] rivals for [anchor].
///
/// Ranking: same body class first, then the smallest relative price gap
/// `|candidate − anchor| / anchor`. Same-brand candidates win ties, because
/// a buyer cross-shopping a Tara is more often looking at a Dena+ than at a
/// foreign sedan in the same band.
class RivalFinder {
  const RivalFinder({this.limit = 3});

  /// How many suggestions the sheet shows at most.
  final int limit;

  /// Candidates must come from the same catalog [allCars]; prices from
  /// [prices]. Returns an empty list when nothing comparable exists — the
  /// section then hides itself entirely.
  List<RivalCar> find(Car anchor, List<Car> allCars, PriceRepository prices) {
    final anchorPrice = _referencePrice(anchor, prices);
    if (anchorPrice == null || anchorPrice <= 0) return const [];

    final candidates = <(Car, int, RivalBasis)>[];
    for (final car in allCars) {
      if (car.id == anchor.id) continue;
      if (car.body != anchor.body) continue;
      final price = _referencePrice(car, prices);
      if (price == null || price <= 0) continue;
      final basis = _basisFor(car, prices);
      candidates.add((car, price, basis));
    }

    // Same-brand candidates win ties: equal relative gaps order by brand
    // first, so the suggestion reads as "the model people actually cross-shop"
    // rather than an alphabetical accident.
    int tiebreak(Car c) => c.brand == anchor.brand ? 0 : 1;

    candidates.sort((a, b) {
      final gapA = (a.$2 - anchorPrice).abs() / anchorPrice;
      final gapB = (b.$2 - anchorPrice).abs() / anchorPrice;
      final byGap = gapA.compareTo(gapB);
      if (byGap != 0) return byGap;
      final byBrand = tiebreak(a.$1).compareTo(tiebreak(b.$1));
      if (byBrand != 0) return byBrand;
      return a.$1.name.compareTo(b.$1.name);
    });

    return [
      for (final (car, price, kind) in candidates.take(limit))
        RivalCar(car: car, basis: price, kind: kind),
    ];
  }

  /// The anchor's own reference price: cheapest صفر quote, else the used
  /// average — mirroring `PriceReport.startingFrom`'s preference order.
  int? _referencePrice(Car car, PriceRepository prices) =>
      prices.reportFor(car).startingFrom;

  /// Labels which band [car]'s reference price came from.
  RivalBasis _basisFor(Car car, PriceRepository prices) =>
      prices.reportFor(car).newCarRange != null
      ? RivalBasis.newCar
      : RivalBasis.used;
}
