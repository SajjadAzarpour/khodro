import 'car.dart';

/// The four qualitative grades the report card shows.
///
/// Raw 0–100 numbers would read like measured test results, which this data
/// is not — the catalog carries no specs. So the UI only ever shows one of
/// these four words, chosen from the underlying score.
enum ScoreLevel {
  weak('ضعیف'),
  fair('متوسط'),
  good('خوب'),
  excellent('بسیار خوب');

  const ScoreLevel(this.label);

  final String label;

  static ScoreLevel of(int score) {
    if (score < 40) return ScoreLevel.weak;
    if (score < 60) return ScoreLevel.fair;
    if (score < 75) return ScoreLevel.good;
    return ScoreLevel.excellent;
  }
}

/// One axis of the car's report card: a Persian label, the underlying 0–100
/// score (used only to pick the level and draw the radar), a one-line reason,
/// and whether the catalog text actually supports that reason.
class ScoreAxis {
  const ScoreAxis(
    this.label,
    this.score, {
    this.reason = '',
    this.estimated = true,
  });

  final String label;
  final int score;

  /// The justification shown beside the level. Always non-empty for axes
  /// produced by [CarScore]; the default exists for hand-built fixtures.
  final String reason;

  /// False when the catalog description or a hard fact (fuel type) backs the
  /// rating; true when only the body class does.
  final bool estimated;

  ScoreLevel get level => ScoreLevel.of(score);
}

/// A five-axis "report card" (کارنامه) derived deterministically from the
/// catalog itself — body class, fuel, market status and the description's
/// keywords. There are no numeric specs in the dataset, so instead of fake
/// horsepower figures the app grades what the data actually says: where the
/// car is good (city, family, off-road), how economical it is, and how much
/// performance its powertrain implies.
///
/// Every axis carries its evidence. A keyword hit in the catalog text or a
/// powertrain fact is data-backed; a pure body-class default is flagged as an
/// estimate, and the UI must say which is which rather than presenting the
/// whole radar as measured.
///
/// Same car in ⇒ same scores out; nothing is random, so the radar never
/// shifts between sheet opens.
class CarScore {
  CarScore.of(Car car) : axes = _compute(car);

  final List<ScoreAxis> axes;

  /// Axes in radar order (clockwise from the top).
  static const List<String> axisLabels = [
    'قدرت',
    'اقتصاد',
    'آفرود',
    'خانوادگی',
    'شهری',
  ];

  ScoreAxis axis(String label) => axes.firstWhere((a) => a.label == label);

  /// Axes the catalog text itself supports, strongest first.
  List<ScoreAxis> get evidenced => [
        for (final a in axes)
          if (!a.estimated) a,
      ]..sort((x, y) => y.score.compareTo(x.score));

  /// The weakest axis — the honest counterpart to the highlights.
  ScoreAxis get weakest =>
      axes.reduce((a, b) => b.score < a.score ? b : a);

  static List<ScoreAxis> _compute(Car car) {
    // Base profile per body class, in axis order above.
    final base = switch (car.body) {
      BodyType.sedan => [60, 55, 20, 75, 55],
      BodyType.crossover => [55, 60, 40, 70, 75],
      BodyType.suv => [65, 45, 75, 65, 45],
      BodyType.hatchback => [50, 65, 15, 45, 85],
      BodyType.pickup => [62, 40, 80, 50, 30],
      BodyType.van => [55, 45, 55, 60, 35],
      BodyType.other => [50, 55, 45, 55, 55],
    }.toList();

    // Per-axis evidence; null means the body-class estimate is all there is.
    final evidence = List<String?>.filled(axisLabels.length, null);
    void note(int axis, String reason) => evidence[axis] = reason;

    // Powertrain facts are hard data in the catalog, so an axis lifted by them
    // counts as evidence-backed rather than estimated.
    switch (car.fuel) {
      case Fuel.electric:
        base[0] += 15;
        base[1] += 30;
        note(0, 'موتور برقی گشتاور و شتاب آنی دارد');
        note(1, 'رانندگی برقی هزینه هر کیلومتر را پایین می‌آورد');
      case Fuel.hybrid:
        base[0] += 5;
        base[1] += 18;
        note(1, 'سیستم هیبریدی مصرف سوخت را کاهش می‌دهد');
      case Fuel.petrol:
        break;
    }

    // Imported models in this catalog skew larger/more powerful.
    if (car.market == Market.imported || car.market == Market.both) {
      base[0] += 8;
    }

    // Keyword evidence from the description and body text — the only place
    // the dataset talks about capability at all.
    final text = '${car.description} ${car.bodyRaw} ${car.note}';
    void bump(List<String> words, int axis, int amount, String reason) {
      var add = 0;
      for (final w in words) {
        if (_hasKeyword(text, w)) add = amount;
      }
      base[axis] += add;
      if (add > 0) note(axis, reason);
    }

    bump(['توربو', 'قدرتمند', 'سنگین'], 0, 10,
        'در معرفی خودرو به موتور توربو یا قدرت آن اشاره شده است');
    bump(['کم‌مصرف', 'کم مصرف', 'اقتصاد', 'بهینه'], 1, 10,
        'معرفی این مدل را کم‌مصرف یا اقتصادی می‌داند');
    bump(['آفرود', 'چهار‌چرخ', 'چهار چرخ', 'دو دیسک', 'دفاعی', 'شنی', 'خاکی'], 2, 15,
        'متن معرفی به آفرود یا حرکت در مسیرهای سخت اشاره می‌کند');
    bump(['خانوادگی', 'سرنشین', 'جای', 'فضای'], 3, 10,
        'معرفی بر کاربرد خانوادگی یا فضای سرنشینان تأکید دارد');
    bump(['شهری', 'جمع‌وجور', 'جمع و جور', 'کوچک', 'پارک'], 4, 12,
        'ابعاد جمع‌وجور و کاربرد شهری در معرفی آمده است');

    return [
      for (var i = 0; i < axisLabels.length; i++)
        ScoreAxis(
          axisLabels[i],
          _clamp(base[i]),
          reason: evidence[i] ?? 'بر اساس کلاس ${car.body.label}',
          estimated: evidence[i] == null,
        ),
    ];
  }

  static final Map<String, RegExp> _keywords = {};

  static bool _hasKeyword(String text, String word) =>
      _keywords.putIfAbsent(word, () {
        final suffix = switch (word) {
          'اقتصاد' => '(?:ی(?:‌?تر|‌?ترین)?)?',
          'آفرود' || 'جمع‌وجور' || 'جمع و جور' => '(?:ی)?',
          'سرنشین' => '(?:ان|انش|‌?ها|‌?های)?',
          'کوچک' || 'قدرتمند' || 'بهینه' => '(?:‌?تر|‌?ترین)?',
          _ => '',
        };
        return RegExp(
          r'(^|[^\p{L}\p{M}\p{N}_\u200c\u200d])'
          '${RegExp.escape(word)}$suffix'
          r'(?![\p{L}\p{M}\p{N}_\u200c\u200d])',
          unicode: true,
        );
      }).hasMatch(text);

  static int _clamp(int v) => v < 10 ? 10 : (v > 95 ? 95 : v);
}
