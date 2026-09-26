/// Builds the plain-text summary a user copies out of the detail sheet.
///
/// The car decision in Iran is a family/group-chat negotiation, so the share
/// text is written to be pasted into a conversation: name, one price figure,
/// which band that figure came from, how fresh it is and where it came from.
/// Plain text on purpose — no image, no link shortener, nothing that needs a
/// package or a network round-trip.
library;

import 'car.dart';
import 'price.dart';
import 'price_format.dart';

/// Assembles the share text.
///
/// [report] is the price data the sheet is already showing; pass null (or an
/// empty report) when no quote is known and the text degrades to the model
/// summary alone.
String buildCarShareText(Car car, {PriceReport? report}) {
  final buffer = StringBuffer();

  final r = report;
  final usedOnly =
      r != null &&
      !r.isEmpty &&
      r.newCarRange == null &&
      r.usedRange != null;

  // Title line: flag the band when the headline figure is a used average, so
  // pasting it into a chat cannot be read as a صفر price.
  buffer.write(usedOnly ? '${car.name} (کارکرده)' : car.name);

  final startFrom = r?.startingFrom;
  if (startFrom != null) {
    buffer.write('\nشروع از: ${PriceFormat.compact(startFrom)}');
    buffer.write('\n${PriceFormat.exact(startFrom)} — ${r!.startingFromLabel}');

    final newRange = r.newCarRange;
    final usedRange = r.usedRange;
    if (newRange != null) {
      buffer.write(
        '\nقیمت نو: ${PriceFormat.compact(newRange.$1)} تا '
        '${PriceFormat.compact(newRange.$2)}',
      );
    }
    if (usedRange != null) {
      buffer.write(
        '\nکارکرده: ${PriceFormat.compact(usedRange.$1)} تا '
        '${PriceFormat.compact(usedRange.$2)}',
      );
    }

    final sources = <String>[];
    for (final q in r.quotes) {
      if (q.sourceName.isNotEmpty && !sources.contains(q.sourceName)) {
        sources.add(q.sourceName);
      }
    }
    final updated = PriceFormat.age(r.fetchedAt);
    buffer.write(
      '\nبه‌روزرسانی: $updated'
      '${sources.isEmpty ? '' : ' · منبع: ${sources.join('، ')}'}',
    );
  } else {
    buffer.write('\nقیمت: هنوز قیمتی ثبت نشده است');
  }

  buffer.write('\nاز اپ «خودرُخ»');
  return buffer.toString();
}
