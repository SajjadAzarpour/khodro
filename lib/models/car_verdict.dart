import 'car.dart';
import 'car_score.dart';
import 'origin.dart';

/// One "مناسب چه کسی است؟" tag. The key decides which signal opens it, so the
/// logic stays in [CarVerdict]; the UI maps each tag to its own icon.
enum SuitTag {
  city('مناسب استفاده شهری'),
  family('مناسب خانواده'),
  trip('مناسب سفرهای طولانی'),
  offroad('مناسب آفرود'),
  beginner('مناسب راننده تازه‌کار'),
  economy('مناسب کم‌مصرف‌ها'),
  tech('مناسب علاقه‌مندان به امکانات');

  const SuitTag(this.label);

  final String label;
}

/// The purchase-oriented reading of one catalog record: a buy summary, who
/// the car actually suits, and its honest pros and cons.
///
/// Everything here is *derived* from data the app already has — the same
/// signals behind [CarScore], plus the market status and the catalog note.
/// Nothing invents specs the dataset doesn't carry; where the catalog is
/// silent (parts prices, real fuel consumption), the verdict says so instead
/// of guessing, per the product rule that estimates and unknowns must stay
/// distinguishable from facts.
class CarVerdict {
  CarVerdict.of(Car car) : _car = car {
    final score = CarScore.of(car);
    pros = _pros(car, score);
    cons = _cons(car, score);
    suits = _suits(car, score);
    summary = _summary(car, score);
  }

  final Car _car;

  /// Short "جمع‌بندی خرید" paragraph: overall verdict, best trait, weakest
  /// trait, and the market caveats a buyer must know.
  late final String summary;

  late final List<String> pros;
  late final List<String> cons;
  late final List<SuitTag> suits;

  /// A short caution line when the catalog itself flags open questions (the
  /// `note` field), so its "این مشخصه ممکن است بین تیپ‌ها فرق کند" caveats
  /// surface in the decision block rather than only in the long intro.
  String? get caution {
    final note = _car.note.trim();
    return note.isEmpty ? null : note;
  }

  /// The axis the summary leads with: the strongest evidence-backed one, or
  /// the best body-class estimate when the text carries no keyword at all.
  static ScoreAxis _strength(CarScore score) {
    final evidenced = score.evidenced;
    if (evidenced.isNotEmpty) return evidenced.first;
    return score.axes.reduce((a, b) => b.score > a.score ? b : a);
  }

  String _summary(Car car, CarScore score) {
    final strength = _strength(score);
    final weakness = score.weakest;

    final use = switch (strength.label) {
      'شهری' => 'استفاده شهری و روزمره',
      'خانوادگی' => 'کاربرد خانوادگی',
      'آفرود' => 'مسیرهای سخت و آفرود',
      'اقتصاد' => 'رانندگی اقتصادی',
      _ => 'قدرت و عملکرد',
    };

    final parts = <String>[
      if (strength.estimated)
        'برآورد بر اساس کلاس ${car.body.label}: ${car.name} احتمالاً برای $use مناسب است'
      else
        '${car.name} بیش از هر چیز برای $use مناسب است',
      if (!strength.estimated)
        '؛ معرفی یا مشخصات ثبت‌شده روی همین نقطه تأکید دارد',
      '. ',
      if (weakness.score < 40) ...[
        if (weakness.estimated)
          'در برآورد کلاسی، ${weakness.label} پایین‌تر است؛ این مورد برای خود مدل تأیید نشده است. '
        else
          'نقطه‌ضعف آن در این ارزیابی ${weakness.label} است. ',
      ],
      if (car.market == Market.discontinued)
        'تولید این مدل متوقف شده، پس عملاً گزینه‌ی بازار کارکرده است و وضعیت '
            'خدمات و قطعاتش را پیش از خرید جداگانه بررسی کنید. ',
      if (CarOrigin.of(car) == CarOrigin.foreign &&
          car.market != Market.discontinued)
        'وارداتی بودن یعنی حساسیت قیمت و قطعات به نوسان ارز؛ برای خرید نو، '
            'گارانتی و خدمات واردکننده را ببینید. ',
    ];

    return parts.join().trim();
  }

  List<String> _pros(Car car, CarScore score) {
    final out = <String>[];

    // Keyword/fuel-backed axes that actually rate well are the real strengths.
    for (final axis in score.evidenced) {
      if (axis.score >= 65) out.add('${axis.label}: ${axis.reason}');
    }

    // The powertrain fact is only worth its own line when the economy axis
    // didn't already surface it above.
    final economyShown =
        out.any((l) => l.startsWith('اقتصاد')) || car.fuel == Fuel.petrol;
    if (!economyShown) {
      if (car.fuel == Fuel.electric) {
        out.add('بدون مصرف سوخت فسیلی؛ هزینه هر کیلومتر در شهر پایین است');
      } else if (car.fuel == Fuel.hybrid) {
        out.add('مصرف سوخت پایین‌تر از نسخه بنزینی هم‌کلاس');
      }
    }

    if (CarOrigin.of(car) == CarOrigin.iranian) {
      out.add('ساخت یا مونتاژ داخل؛ دسترسی به قطعه و خدمات معمولاً آسان‌تر از وارداتی');
    }

    return out.take(5).toList(growable: false);
  }

  List<String> _cons(Car car, CarScore score) {
    final out = <String>[];

    final weakest = score.weakest;
    if (weakest.score < 40) {
      out.add(weakest.estimated
          ? 'برآورد بر اساس کلاس ${car.body.label}: ${weakest.label} احتمالاً پایین است؛ برای خود مدل تأیید نشده است'
          : '${weakest.label} پایین: ${weakest.reason}');
    }

    if (car.market == Market.discontinued) {
      out.add('تولید متوقف شده؛ آینده‌ی خدمات و تأمین قطعه نامشخص است');
    }
    if (CarOrigin.of(car) == CarOrigin.foreign) {
      out.add('وابسته به واردات؛ قیمت و قطعات به نوسان ارز حساس است');
    }
    if (car.fuel == Fuel.electric) {
      out.add('زیرساخت شارژ در ایران محدود است؛ برای سفرهای بین‌شهری ریسک دارد');
    }

    // Honest unknown: the dataset carries no maintenance, real-consumption or
    // resale figures for any model, so say it once rather than let silence
    // read as "fine".
    out.add('هزینه نگهداری، مصرف واقعی و نقدشوندگی در داده‌های این برنامه ثبت '
        'نشده؛ این‌ها را از بازار و کارشناس بپرسید');

    return out.take(5).toList(growable: false);
  }

  List<SuitTag> _suits(Car car, CarScore score) {
    ScoreAxis a(String label) => score.axis(label);
    bool supported(String label, int minimum) =>
        !a(label).estimated && a(label).score >= minimum;
    final out = <SuitTag>[];

    if (supported('شهری', 65)) out.add(SuitTag.city);
    if (supported('خانوادگی', 65)) out.add(SuitTag.family);
    if (supported('اقتصاد', 65)) out.add(SuitTag.economy);
    if (supported('آفرود', 60)) out.add(SuitTag.offroad);
    // Road trips want a car that is both livable for people and not crippled
    // off the city, but the off-road tag above already claims the rugged ones.
    if (supported('شهری', 60) && supported('خانوادگی', 55) &&
        a('آفرود').score < 60) {
      out.add(SuitTag.trip);
    }
    if (supported('شهری', 60) &&
        (car.body == BodyType.hatchback || car.body == BodyType.sedan)) {
      out.add(SuitTag.beginner);
    }
    if (car.fuel != Fuel.petrol || car.market == Market.imported) {
      out.add(SuitTag.tech);
    }

    return out.take(5).toList(growable: false);
  }
}
