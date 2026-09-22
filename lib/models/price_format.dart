/// Formats Persian money amounts for display.
///
/// Iranian prices are quoted in تومان but the useful unit for a car is
/// میلیون (million) or میلیارد (billion) تومان, so the compact form is what
/// users actually read. The exact figure is kept for the detail row.
///
/// Everything is emitted with Persian-Indic digits and the Persian decimal
/// and thousands separators, so the numerals match the rest of the UI instead
/// of rendering as Latin digits inside RTL Persian text.
library;

/// U+066B ARABIC DECIMAL SEPARATOR — the "." of Persian numerics.
const String _decimalSep = '٫';

/// U+066C ARABIC THOUSANDS SEPARATOR — the "," of Persian numerics.
const String _thousandsSep = '٬';

const List<String> _faDigits = [
  '۰',
  '۱',
  '۲',
  '۳',
  '۴',
  '۵',
  '۶',
  '۷',
  '۸',
  '۹',
];

/// Converts every ASCII digit in [input] to its Persian-Indic counterpart.
String toPersianDigits(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.write(_faDigits[rune - 0x30]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

class PriceFormat {
  const PriceFormat._();

  /// Compact form: "۲٫۵ میلیارد تومان" / "۴۵۰ میلیون تومان".
  ///
  /// Returns a bare number for amounts under a million, which only happens if
  /// a source publishes a partial figure.
  static String compact(int toman) {
    if (toman <= 0) return '—';
    if (toman >= 1_000_000_000) {
      return '${persianNumber(toman / 1_000_000_000)} میلیارد تومان';
    }
    if (toman >= 1_000_000) {
      return '${persianNumber(toman / 1_000_000)} میلیون تومان';
    }
    if (toman >= 1_000) {
      return '${persianNumber(toman / 1_000)} هزار تومان';
    }
    return '${group(toman)} تومان';
  }

  /// Full figure with separators, e.g. "۱٬۲۵۰٬۰۰۰٬۰۰۰ تومان".
  static String exact(int toman) {
    if (toman <= 0) return '—';
    return '${group(toman)} تومان';
  }

  /// Groups digits in threes and converts to Persian-Indic numerals.
  static String group(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(_thousandsSep);
      buffer.write(digits[i]);
    }
    final sign = value < 0 ? '-' : '';
    return toPersianDigits('$sign$buffer');
  }

  /// A ratio rendered with at most one decimal, in Persian.
  ///
  /// 2.5 stays 2.5, 4.0 becomes 4, and ≥100 drops the fraction entirely since
  /// the precision is noise at that scale.
  static String persianNumber(double value) {
    late String text;
    if (value >= 100) {
      text = value.round().toString();
    } else {
      final rounded = (value * 10).round() / 10;
      if (rounded == rounded.roundToDouble()) {
        text = rounded.round().toString();
      } else {
        text = rounded.toStringAsFixed(1).replaceAll('.', _decimalSep);
      }
    }
    return toPersianDigits(text);
  }

  /// Relative age of a scrape, e.g. "۳ ساعت پیش".
  static String age(DateTime? when, {DateTime? now}) {
    if (when == null) return 'نامشخص';
    final diff = (now ?? DateTime.now()).difference(when);
    // A device clock can be behind the feed timestamp. Do not present a
    // future scrape as if it were fresh; that makes a stale clock look like a
    // successful update.
    if (diff.isNegative) return 'زمان نامعتبر';
    if (diff.inMinutes < 2) return 'همین حالا';
    if (diff.inHours < 1) return '${group(diff.inMinutes)} دقیقه پیش';
    if (diff.inHours < 24) return '${group(diff.inHours)} ساعت پیش';
    if (diff.inDays < 30) return '${group(diff.inDays)} روز پیش';
    return '${group(diff.inDays ~/ 30)} ماه پیش';
  }
}
