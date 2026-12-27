# Khodorokh development notes

> These notes document the original asset pipeline. The current app bundles WebP files under `assets/images/cars_webp/`. The source `Cars/` archive is local to the author. See [pubspec.yaml](../pubspec.yaml) for the shipping assets.

A Flutter catalog of car models available in the Iranian market. Browse by
Iranian/foreign origin, body type, fuel or manufacturer; every model carries a
Persian description, its market status, a photo, and where available a set of
live price estimates from Iranian price sites.

The entire UI is Persian and right-to-left.

## What's here

```
Cars/                      source data — one folder per model
  <Slug>/
    description_fa.txt       name, brand, body class, market status, notes
    <Slug>.png               1254x1254 RGBA cutout, transparent background

assets/                    app assets
  data/cars.json             built from Cars/ by tools/build_cars_json.py
  data/price_feed.json       scraped by tools/fetch_prices.py
  images/cars/<Slug>.jpg     built from Cars/ by tools/build_images.py
  visuals/car_backdrops/*.png  generated editorial plates used by the image build
  fonts/Vazirmatn-*.ttf      Persian typeface (7 weights, OFL)

lib/
  main.dart                  app entry; loads catalog + price feed, locks RTL
  theme/app_theme.dart       colours and type scale
  models/
    car.dart                 Car model + CarRepository
    origin.dart              Iranian/foreign classification
    price.dart               PriceQuote / PriceReport
    price_format.dart        Persian numeral + تومان formatting
    price_repository.dart    price feed loading and lookup
  services/price_feed_service.dart   refresh + open-source side effects
  state/catalog_controller.dart   filter / brand / origin / search / sort state
  screens/home_screen.dart   the catalog screen
  widgets/
    car_grid.dart            staggered two-column masonry grid, lazily paged
    filter_chip_bar.dart     chip row with inline expanding search
    brand_picker_sheet.dart  brand browser
    car_detail_sheet.dart    draggable detail view
    car_price_section.dart   price estimates, links and refresh

tools/                     build + verification scripts (see below)
```

## Running it

```bash
flutter pub get
flutter run
```

## Regenerating the catalog

The catalog data and car images are derived from `Cars/`. **Re-run both scripts
whenever `Cars/` changes** — the catalog is still being populated, so model and
image counts drift between runs. Both are idempotent. The image builder also
uses the optional plates in `assets/visuals/car_backdrops/` to rotate the
context behind the cutouts; if those plates are absent it falls back to the
procedural studio gradient.

```bash
python tools/build_images.py      # Cars/<Slug>/<Slug>.png -> assets/images/cars/<Slug>.jpg
python tools/build_cars_json.py   # Cars/<Slug>/description_fa.txt -> assets/data/cars.json
```

`build_images.py` needs Pillow:

```bash
python -m venv .venv && .venv/bin/pip install pillow
```

### Why the images are composited, not converted

The source PNGs are **cutouts** — the car sits on a fully transparent
background. Flattening RGBA to RGB turns a white car into a white car on
black. `build_images.py` therefore composites each cutout onto one of the
editorial plates in `assets/visuals/car_backdrops/`, which gives the grid the
contextual variety shown in the design concepts while keeping the car itself
unchanged. A generated diagonal gradient with a soft radial glow remains the
fallback when no plate is available.

They are additionally downscaled to 720px and saved as JPEG: 274 images at
source resolution are ~291 MB, versus ~24 MB bundled.

### Why the data is normalised

`description_fa.txt` is free-form Persian prose with a loose key/value layout.
`build_cars_json.py` parses it and derives machine-readable fields for
filtering (`brand`, `body`, `market`, `fuel`) while keeping the original text
alongside each one (`brandRaw`, `bodyRaw`, `statusRaw`).

Two parsing traps are handled explicitly and are load-bearing:

- The source mixes `ایران‌خودرو` (with ZWNJ) and `ایرانخودرو`, and uses
  `Škoda` with a diacritic. Brand matching runs folded-to-folded, stripping
  ZWNJ, harakat, Latin diacritics and whitespace — otherwise those brands are
  silently dropped.
- `هیبریدی` (hybrid) **contains** `برقی` (electric) as a substring, so a naive
  electric check tags every hybrid as an EV. Hybrid is tested first, and the
  body-class field is authoritative; the prose description is only consulted
  when the body class is silent.

## Regenerating the price feed

`assets/data/price_feed.json` holds live price estimates per model, scraped
from Iranian price sites:

```bash
python tools/fetch_prices.py                 # all sources
python tools/fetch_prices.py --only carir    # one source
python tools/fetch_prices.py --limit 5       # first 5 brands (dev)
python tools/fetch_prices.py --refresh       # ignore the 6-hour HTML cache
```

Needs `requests`, `beautifulsoup4` and `lxml`:

```bash
python -m venv .venv && .venv/bin/pip install requests beautifulsoup4 lxml
```

### Sources

| Source | What it gives | Status |
| --- | --- | --- |
| `car.ir/prices/<brand>` | Per-brand table with **قیمت کارخانه** (factory list) and **قیمت بازار** (market) in تومان, one row per model year | Backbone — ~47 brands |
| `karnameh.com/car-price` | Daily price table | Client-rendered; parser kept but returns nothing |
| `bama.ir/car/<brand>` | Classified asking prices | Supplemental slug map, used-market only |

`car.ir` is the only source that separates factory from market pricing, which
is what lets the app label each estimate **نو** or **کارکرده**. It is also
already one of the catalog's own `sources` entries.

### Matching is the hard part

Source rows and catalog names disagree constantly — `ایرانخودرو تارا` vs
`ایران خودرو تارا اتوماتیک V4 مدل 1405`. Three gates run in order, and the
order matters:

1. **Brand agreement**, alias-aware. The catalog stores Latin canonical names
   (`Bahman`) while sites use Persian trading names (`بهمن موتور`), so
   `BRAND_ALIASES` and `BRAND_SUBBRANDS` map them. Sub-brands are required
   because Iranian brands are umbrellas: a Saipa model may be listed as
   `زامیاد` or `تیبا`.
2. **Model designator equality.** Latin/digit codes (`Q5`, `X55`, `CS77`) are
   the only thing separating adjacent trims, so they must match exactly.
   Without this `آئودی Q5` matches `آئودی Q4`.
3. **Whole-word token containment.** Every remaining model token must land, and
   the substring test runs at word boundaries. A bare `in` check makes `تارا`
   match `گرند ویتارا`, which is a different car.

`fa_to_int` has its own trap: price cells carry a relative timestamp and a
percentage (`3,500,000,000 تومان 0٪ 17 ساعت پیش`). A naive digit sweep welds
those on and yields `3500000000017`. Only the run immediately before `تومان`
is read.

Precision is preferred over recall: strict gates match **~83 of 263 models**.
The sourced sites simply do not list every model, and a confidently wrong price
is worse than no price.

### Why a refresh is offline-first

The app ships the scraped snapshot as an asset, so prices work with no network.
The refresh control re-resolves against the bundle rather than shipping
site-specific scrapers in the binary — scrapers break silently, and a broken
one in a release build is worse than a snapshot labelled with its age. Wiring
it to a live endpoint later means replacing one method body in
`lib/services/price_feed_service.dart`.

## Design verification

`tools/preview_layout.py` renders a static PNG of the home screen to
`build/preview/`. It is a **verification aid, not part of the app** — it
mirrors the geometry in `lib/widgets/car_grid.dart` using the real
`cars.json`, the real JPEGs and the real font. Useful for eyeballing layout
changes without a device.

```bash
python tools/preview_layout.py    # needs pillow, arabic-reshaper, python-bidi
```

Note: pass `direction="rtl"` to Pillow and do **not** also pre-shape the text
with `arabic_reshaper` + `python-bidi` — that double-reverses and produces
mirror writing.

## Tests

```bash
flutter test
```

45 tests covering model parsing (including unknown/missing field fallbacks),
search, brand grouping, every filter, origin classification, sort ordering,
listener notification, Persian numeral formatting, price parsing (string
amounts, Persian digits, unknown kinds), price repository lookup, and
integrity of both real bundled assets.

If `flutter test` fails with
`WebSocketException: Invalid WebSocket upgrade request`, the environment is
exporting an HTTP proxy that Dart applies to loopback traffic as well. Exempt
localhost:

```bash
NO_PROXY="127.0.0.1,localhost" no_proxy="127.0.0.1,localhost" flutter test
```

## Building

```bash
flutter build apk --debug
```

### If Gradle cannot resolve dependencies

This project has a `local-maven-repo/` — a file-based Maven mirror. It exists
because some build environments return empty bodies for `dl.google.com`, so
Gradle cannot download normally, even though everything needed is already in
the local Gradle cache. The mirror makes that cache resolvable.

`tools/seed_from_build.sh` fills the mirror from the Gradle cache:

```bash
bash tools/seed_from_build.sh --bulk   # mirror whole Kotlin artifact trees up front
bash tools/seed_from_build.sh          # incremental: build, parse missing coords, retry
```

Run `--bulk` first on a fresh machine. The incremental mode alone **cannot
converge** on variant-resolution failures: Gradle sometimes reports a missing
*capability* rather than an artifact coordinate (for example
`kotlin-gradle-plugin-api-gradle76`), so the artifact is in the cache but never
appears in an error message and is therefore never seeded. `--bulk` copies the
whole `org.jetbrains.kotlin` tree, which covers it. The incremental mode assumes
a POSIX shell (`mapfile`, process substitution).

If a Gradle daemon holds a lock, stop the project daemon with `gradlew --stop` from the Android directory before retrying.

## Attribution

- Car descriptions are compiled from public Iranian automotive sources. Each
  record in `cars.json` carries its own `sources` list.
- Vazirmatn font — SIL Open Font License, see `assets/fonts/Vazirmatn-OFL.txt`.
