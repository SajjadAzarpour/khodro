<img src="docs/portfolio/cover.png" width="100%" alt="Khodorokh | خودرُخ • Flutter and Dart">

**Khodorokh** helps buyers compare cars on the Iranian market. Browse **452 models** by brand, body style or fuel, then open a model to see price estimates, alternatives and a used-car inspection checklist.

<p dir="rtl" align="right"><strong>خودرُخ</strong> کمک می‌کنه برای خرید ماشین از بین مدل‌های بازار ایران انتخاب کنی. قیمت‌های موجود رو ببین، گزینه‌های هم‌قیمت رو مقایسه کن و موقع بازدید از چک‌لیست خودرو استفاده کن.</p>

<p align="center">
  <a href="store_screenshots_device_2026-09-25/01_فهرست_خودروها.png"><img src="store_screenshots_device_2026-09-25/01_فهرست_خودروها.png" width="31%" alt="Persian catalog with filters and vehicle cards"></a>
  <a href="store_screenshots_device_2026-09-25/03_انتخاب_آگاهانه.png"><img src="store_screenshots_device_2026-09-25/03_انتخاب_آگاهانه.png" width="31%" alt="Buying notes for a selected car"></a>
  <a href="store_screenshots_device_2026-09-25/04_کارنامه_و_مشخصات.png"><img src="store_screenshots_device_2026-09-25/04_کارنامه_و_مشخصات.png" width="31%" alt="Qualitative report card and specifications"></a>
</p>

<p align="center"><a href="store_screenshots_device_2026-09-25">View all screenshots</a></p>

## What else fits this budget?

The [comparison engine](lib/models/rivals.dart) finds cars of the same body type and ranks them by relative price difference. A tie favors the same brand. When a model lacks a usable reference price, the app hides the comparison instead of inventing a match.

| Feature | Where to look |
| --- | --- |
| Browse offline | The [bundled catalog](assets/data/cars.json) and [price snapshot](assets/data/price_feed.json) keep filtering and comparisons available without a connection. |
| Check the market | The [price crawler](lib/services/price_crawler.dart) requests updated estimates. The [price panel](lib/widgets/car_price_section.dart) lets users inspect the sources. Quotes depend on availability and can change. |
| Evaluate a car | The [report card](lib/models/car_score.dart) uses qualitative grades. The [buying guide](lib/models/car_verdict.dart) explains who a model suits, and the [checklist](lib/models/inspection_checklist.dart) covers an in-person inspection. |

## Run the Flutter project

Use Flutter with Dart 3.8.1 or a compatible Dart 3 release. The catalog is included, so the original photo archive is optional for running the app.

```sh
flutter pub get
flutter test test/car_score_test.dart test/car_verdict_test.dart
flutter run
```

[Catalog and build notes](docs/DEVELOPMENT.md) · [Flutter widgets](lib/widgets) · [Test suite](test) · [Vazirmatn font license](assets/fonts/Vazirmatn-OFL.txt)

---

Flutter · Android · Persian RTL · [Sajjad Azarpour](https://github.com/SajjadAzarpour)
