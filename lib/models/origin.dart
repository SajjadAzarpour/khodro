import 'car.dart';

/// Where a model comes from, as a browsing axis.
///
/// The catalog's `market` field describes *how* a car reaches the Iranian
/// market (produced here, imported, discontinued), which is not the split the
/// user browses by. This derives the simpler question: is the car Iranian or
/// foreign?
///
/// The mapping is deliberately data-driven rather than hard-coded per model:
/// local assembly is the norm in Iran, so a car that is *produced* here counts
/// as Iranian even when the badge is foreign (Saipa's Toyota-era platforms,
/// Kerman Motor's JAC, MVM's Chery). Everything represented only through
/// import or a market listing is foreign.
enum CarOrigin {
  iranian('ایرانی', 'ساخت یا مونتاژ داخل'),
  foreign('خارجی', 'وارداتی یا برند غیرایرانی');

  const CarOrigin(this.label, this.description);

  final String label;
  final String description;

  /// Classifies one record.
  ///
  /// `Market.domestic` is authoritative. `Market.discontinued` is decided by
  /// the source text: a car that was *made* here stays Iranian after it stops
  /// being made, so only the wording separates a retired Paykan from a retired
  /// import.
  static CarOrigin of(Car car) {
    switch (car.market) {
      case Market.domestic:
        return CarOrigin.iranian;
      case Market.imported:
        return CarOrigin.foreign;
      case Market.discontinued:
        return _looksLocallyBuilt(car) ? CarOrigin.iranian : CarOrigin.foreign;
      case Market.both:
        return CarOrigin.iranian;
      case Market.other:
        return _looksLocallyBuilt(car) ? CarOrigin.iranian : CarOrigin.foreign;
    }
  }

  static bool _looksLocallyBuilt(Car car) {
    final s = car.statusRaw;
    return s.contains('تولید') || s.contains('ساخت') || s.contains('مونتاژ');
  }
}
