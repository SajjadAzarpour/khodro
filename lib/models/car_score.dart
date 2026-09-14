import 'car.dart';

/// One axis of the car's report card: a Persian label plus a 0–100 score.
class ScoreAxis {
  const ScoreAxis(this.label, this.score);

  final String label;
  final int score;
}

/// A five-axis "report card" (کارنامه) derived deterministically from the
/// catalog itself — body class, fuel, market status and the description's
/// keywords. There are no numeric specs in the dataset, so instead of fake
/// horsepower figures the app scores what the data actually says: where the
/// car is good (city, family, off-road), how economical it is, and how much
/// performance its powertrain implies.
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

    // Powertrain nudges: electric is instant-quiet-efficient, hybrid saves
    // fuel, plain petrol is the neutral baseline.
    switch (car.fuel) {
      case Fuel.electric:
        base[0] += 15;
        base[1] += 30;
      case Fuel.hybrid:
        base[0] += 5;
        base[1] += 18;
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
    int bump(List<String> words, int axis, int amount) {
      var add = 0;
      for (final w in words) {
        if (text.contains(w)) add = amount;
      }
      base[axis] += add;
      return add;
    }

    bump(['توربو', 'قدرتمند', 'سنگین'], 0, 10);
    bump(['کم‌مصرف', 'کم مصرف', 'اقتصاد', 'بهینه'], 1, 10);
    bump(['آفرود', 'چهار‌چرخ', 'چهار چرخ', 'دو دیسک', 'دفاعی', 'شنی'], 2, 15);
    bump(['خانوادگی', 'سرنشین', 'جای'], 3, 10);
    bump(['شهری', 'جمع‌وجور', 'جمع و جور', 'کوچک', 'پارک'], 4, 12);

    return [
      for (var i = 0; i < axisLabels.length; i++)
        ScoreAxis(axisLabels[i], _clamp(base[i])),
    ];
  }

  static int _clamp(int v) => v < 10 ? 10 : (v > 95 ? 95 : v);
}
