/// The used-car inspection checklist for the detail sheet.
///
/// Static, curated content — deliberately not per-model data. The product
/// direction asks for trust-building, decision-focused content; the same
/// physical checks apply to any used car in Iran, and per-model nuances are
/// already covered by the note and analysis sections.
library;

/// One checklist entry: what to inspect and why it matters.
class InspectionCheck {
  const InspectionCheck({required this.title, required this.detail});

  /// The check itself, as a short imperative line.
  final String title;

  /// Why it matters / what a bad result means, one sentence.
  final String detail;
}

/// A curated inspection checklist for used-car buyers.
///
/// [forCar] exists so the copy can adapt slightly to the model — today it
/// only needs to know the car to phrase the intro — and so a future per-model
/// override has a place to land without changing call sites.
class InspectionChecklist {
  const InspectionChecklist._();

  /// The checklist shown when a car has کارکرده quotes. Ordered by how
  /// expensive it is to get wrong, cheapest discovery last.
  static const List<InspectionCheck> checks = [
    InspectionCheck(
      title: 'رنگ و بدنه',
      detail:
          'ضخامت رنگ هر قطعه را با دستگاه بگیرید؛ اختلاف زیاد بین قطعات یعنی '
          'تصادف یا رنگ‌شدگی کامل.',
    ),
    InspectionCheck(
      title: 'شاسی و ستون‌ها',
      detail:
          'زیر خودرو و لبه‌های درها را ببینید؛ هرگونه جوش، رنگ مجدد یا '
          'چرخش نداشتن خطوط شاسی، ریسک جدی تصادف سنگین است.',
    ),
    InspectionCheck(
      title: 'کارکرد و مدارک',
      detail:
          'واقعی‌بودن کارکرد را از سرویس‌های دوره‌ای و استعلام شماره شاسی '
          'بررسی کنید؛ بین قیمت مدل‌های سالم و مدارک ناقص فاصله زیادی است.',
    ),
    InspectionCheck(
      title: 'موتور و گیربکس',
      detail:
          'روشن سرد، صدای موتور در دور آرام و تعویض دنده در حرکت را امتحان '
          'کنید؛ دود آبی یا دنده‌های دیر جا دادن، یعنی هزینه تعمیر سنگین.',
    ),
    InspectionCheck(
      title: 'برق و تجهیزات',
      detail:
          'کولر، برف‌پاک‌کن، چراغ‌ها و صفحه نمایش را تک‌تک تست کنید؛ '
          'تعمیر تجهیزات الکتریکی در بازار ایران کند و پرهزینه است.',
    ),
    InspectionCheck(
      title: 'آپشن‌ها و تنظیمات',
      detail:
          'برای مدل‌های پرتیپ، تیپ دقیق را با شماره شاسی بسنجید؛ '
          'اختلاف قیمت بین تیپ‌های یک مدل گاهی از قیمت یک خودرو کامل است.',
    ),
  ];
}
