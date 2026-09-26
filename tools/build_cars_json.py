#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Parse Cars/<slug>/description_fa.txt into assets/data/cars.json.

Each description file uses a stable Persian key/value layout:

    نام خودرو: ...
    برند/سازنده: ...
    کلاس بدنه: ...
    وضعیت در بازار ایران: ...
    توضیح: ...
    نکته: ...        (or یادداشت: ...)
    منبع: <url>      (or منابع آنلاین: followed by "- <url>" lines)

We normalise brand and market origin into short machine-readable keys so the
Flutter UI can group and filter without re-parsing Persian prose.
"""

import json
import os
import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CARS_DIR = ROOT / "Cars"
OUT_FILE = ROOT / "assets" / "data" / "cars.json"

# Arabic/Persian variants that make dict keys look different when they aren't.
AR_NORMALISE = {
    "\u064a": "\u06cc",  # ARABIC YEH      -> FARSI YEH
    "\u0643": "\u06a9",  # ARABIC KAF      -> KEHEH
    "\u0629": "\u0647",  # TEH MARBUTA     -> HEH
    "\u0640": "",        # TATWEEL
    # Latin diacritics that appear in brand strings such as "Škoda".
    "\u0160": "S", "\u0161": "s",
    "\u00e9": "e", "\u00e8": "e", "\u00ea": "e",
    "\u00e4": "a", "\u00f6": "o", "\u00fc": "u",
}

ZWNJ = "\u200c"


def norm(s: str) -> str:
    """Normalise Persian text for comparison / keying (not for display)."""
    for a, b in AR_NORMALISE.items():
        s = s.replace(a, b)
    s = unicodedata.normalize("NFC", s)
    return s.strip()


def fold(s: str) -> str:
    """Aggressive fold for substring matching.

    "ایران‌خودرو" (with ZWNJ) and "ایرانخودرو" must compare equal, because the
    source files mix both spellings. We also strip harakat and lower-case.
    """
    s = norm(s)
    s = s.replace(ZWNJ, "").replace(" ", "").replace("\u00a0", "")
    s = re.sub(r"[\u064b-\u0652]", "", s)
    return s.lower()


def slug_key(s: str) -> str:
    """Fold a Persian label into a stable ASCII-ish comparison key."""
    s = norm(s)
    s = s.replace(ZWNJ, " ")
    s = re.sub(r"[\u064b-\u0652]", "", s)   # strip harakat
    s = re.sub(r"[^\w\s]+", " ", s, flags=re.UNICODE)
    s = re.sub(r"\s+", " ", s).strip().lower()
    return s


# --- Field keys, normalised once so "برند/سازنده:" etc. match reliably --------

KEY_MAP = {
    "نام خودرو": "name",
    "برند/سازنده": "brand_raw",
    "برند سازنده": "brand_raw",
    "کلاس بدنه": "body_raw",
    "وضعیت در بازار ایران": "status_raw",
    # 66 source files use this shorter spelling; without it the status line is
    # silently dropped, which breaks market/origin classification downstream.
    "وضعیت در ایران": "status_raw",
    "وضعیت": "status_raw",
    "توضیح": "description",
    "یادداشت": "note",
    "نکته": "note",
    "منبع": "sources",
    "منابع آنلاین": "sources",
}


# --- Brand normalisation -----------------------------------------------------
# Persian brand spellings -> canonical English brand name used by the UI.
BRAND_EN = {
    "سایپا": "Saipa",
    "ایران خودرو": "Iran Khodro",
    "ایرانخودرو": "Iran Khodro",
    "گروه بهمن": "Bahman",
    "بهمن": "Bahman",
    "بایک": "BAIC",
    "بیسو": "Bisu",
    "دانگ فنگ": "Dongfeng",
    "فیات": "Fiat",
    "گریت وال": "Great Wall",
    "ریگان": "Rigan",
    "زوتی": "Zotye",
    "پژو": "Peugeot",
    "هایما": "Haima",
    "فونیکس": "Fownix",
    "فردا موتورز": "Farda",
    "فردا": "Farda",
    "زامیاد": "Zamyad",
    "تویوتا": "Toyota",
    "کیا": "Kia",
    "دوو": "Daewoo",
    "هیوندای": "Hyundai",
    "لیفان": "Lifan",
    "نیسان": "Nissan",
    "مزدا": "Mazda",
    "سوزوکی": "Suzuki",
    "رنو": "Renault",
    "سانگ یانگ": "SsangYong",
    "هافی": "Hafei",
    "بورگوارد": "Borgward",
    "جیپ": "Jeep",
    "شورولت": "Chevrolet",
    "بیوک": "Buick",
    "کادیلاک": "Cadillac",
    "کیش خودرو": "Kish Khodro",
    "لوکانو": "Lucano",
    "لاماکو": "Lamaco",
    "لاماری": "Lamari",
    "چری": "Chery",
    "آرین پارس موتور": "Lamari",
    "آرس": "Ares",
    "خودروسازان بم": "BAC",
    "مدیران خودرو": "MVM",
    "کرمان موتور": "KMC",
    "مکث موتور": "KMC",
    "ایلیا خودرو": "KMC",
    "فولکس واگن": "Volkswagen",
    "اشکودا": "Skoda",
    "بنز": "Mercedes-Benz",
    "مرسدس": "Mercedes-Benz",
    "لندروور": "Land Rover",
    "جک": "JAC",
}

# Canonical Latin brand tokens for the Latin-script brand strings.
LATIN_BRANDS = [
    "Mercedes-Benz", "Great Wall", "Volkswagen", "Mitsubishi", "Hyundai",
    "Daewoo", "Lifan", "Rigan", "Bisu",
    "Leapmotor", "Bestune", "Chevrolet", "Land Rover", "Hongqi", "Dongfeng",
    "Changan", "Toyota", "Nissan", "Renault", "Peugeot", "Suzuki", "Subaru",
    "Skoda", "Foton", "Geely", "Haval", "Honda", "Jetta", "KMC", "Lada", "Maxus",
    "Mazda", "Tank", "Audi", "BMW", "BYD", "GAC", "JAC", "Jinbei", "Kia", "Kish Khodro", "MVM",
    "SWM", "Xtrim", "BAIC", "Chery", "Dayun", "Fiat", "Manyan", "MG",
    "Opel", "Saipa", "Tigard", "Venucia", "Zotye", "Ares", "BAC", "Lucano",
    "Lamaco", "Lamari", "Iran Khodro", "Bahman", "Zamyad", "Ital", "Volvo",
    "SsangYong", "Borgward", "Hafei", "Jeep", "Buick", "Cadillac", "Proton",
]


def canonical_brand(raw: str) -> str:
    """Map a free-text brand string to one canonical brand for grouping."""
    # Fold first: this strips diacritics ("Škoda" -> "Skoda"), unifies Persian
    # letter variants, and removes ZWNJ/whitespace. Matching folded-to-folded
    # is the only reliable way, since the source mixes spellings freely.
    folded = fold(raw)
    for b in LATIN_BRANDS:
        if folded.startswith(fold(b)):
            return b
    if fold("Mercedes-Benz") in folded:
        return "Mercedes-Benz"

    # Persian brand name anywhere in the (already folded) string.
    for fa, en in BRAND_EN.items():
        if fold(fa) in folded:
            return en

    # Fall back to the first segment before ';' or '،', transliterated as-is.
    head = re.split(r"[;،]", norm(raw))[0].strip()
    return head or raw


# --- Market origin -----------------------------------------------------------
# Boolean-ish classification of "وضعیت در بازار ایران". The source prose is
# free-form, so we match on folded substrings. `domestic` means the car is/was
# built or assembled in Iran; `imported` means it reaches the market via import.
DOMESTIC_MARKERS = [
    "عرضه داخلی", "تولید و عرضه داخلی", "داخلی", "مونتاژ",
    "مونتاژ و عرضه ایران خودرو", "مونتاژ و عرضه پارس خودرو",
    "عرضه با برند kmc", "عرضه توسط خودروسازان بم",
    "مونتاژ و عرضه با برند kmc",
]
DISCONTINUED_MARKERS = ["تولید متوقف", "متوقف‌شده", "متوقف شده", "تولید محدود"]
IMPORT_MARKERS = ["واردات", "وارداتی"]


def market_type(status_raw: str) -> str:
    """Classify market status into domestic / imported / both / discontinued / other.

    Precedence: the strongest signal wins. A discontinued Iranian-built car is
    still a domestic-market car, but `discontinued` is more useful to the UI,
    so it takes precedence when present alongside other markers.
    """
    n = fold(status_raw)
    domestic = any(fold(m) in n for m in DOMESTIC_MARKERS)
    imported = any(fold(m) in n for m in IMPORT_MARKERS)
    discontinued = any(fold(m) in n for m in DISCONTINUED_MARKERS)

    if discontinued:
        return "discontinued"
    if domestic and imported:
        return "both"
    if domestic:
        return "domestic"
    if imported:
        return "imported"
    return "other"


# --- Body class -> coarse category ------------------------------------------
# Ordered: first match wins, so put the more specific rules first.
BODY_RULES = [
    ("pickup",   ["پیکاپ", "وانت"]),
    ("van",      ["ون ", "ون‌", "مسافربری", "کار"]),
    ("suv",      ["شاسی‌بلند", "شاسی بلند", "آفرودی"]),
    ("crossover", ["کراس‌اوور", "کراس اوور", "چندمنظوره"]),
    ("hatchback", ["هاچ‌بک", "هاچ بک"]),
    ("sedan",    ["سدان"]),
]


def body_category(body_raw: str) -> str:
    n = norm(body_raw)
    for cat, markers in BODY_RULES:
        for m in markers:
            if norm(m) in n:
                return cat
    return "other"


# --- Fuel / drivetrain inference from the body class text --------------------
# Order matters and is load-bearing: "هیبریدی" (hybrid) contains "برقی"
# (electric) as a substring, so a naive search for electric matches every
# hybrid. Hybrid is therefore tested *first*.
#
# We also avoid classifying a car from its prose description alone, because
# descriptions mention electrification incidentally ("...in hybrid and petrol
# versions"). Only the body-class field, which states the model's own category,
# is used unless it is silent -- hence body text is checked before description.
FUEL_RULES = [
    ("hybrid",   ["هیبرید", "HEV", "پلاگین"]),      # includes پلاگین‌هیبریدی
    ("electric", ["تمام‌برقی", "تمام برقی", "برقی"]),
    ("petrol",   ["بنزینی"]),
]


def fuel_type(body_raw: str, description: str = "") -> str:
    """Infer fuel from the body class, falling back to the description.

    The body class is authoritative when it names a powertrain. Only if it is
    silent do we look at the description -- and even then we require an
    unambiguous phrase, because prose routinely mentions electrified variants
    of an otherwise petrol model ("offered in petrol and hybrid versions").
    A bare mention of "هیبرید" is not enough to relabel a Corolla.
    """
    body = norm(body_raw)
    for fuel, markers in FUEL_RULES:
        for m in markers:
            if norm(m) in body:
                return fuel

    prose = norm(description)
    # Unambiguous, model-level phrasings only.
    if norm("تمام‌برقی") in prose or norm("تمام برقی") in prose:
        return "electric"
    if norm("هیبریدی") in prose and norm("بنزینی") not in prose:
        return "hybrid"
    return "petrol"


FIELD_RE = re.compile(r"^([^:]{1,40}):\s*(.*)$")


def parse_file(path: Path) -> dict | None:
    fields: dict[str, object] = {}
    current = None
    bullet_sources: list[str] = []

    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.rstrip()
        if not line.strip():
            continue

        # Source lines come as "- https://..." under "منابع آنلاین:".
        stripped = line.strip()
        if stripped.startswith("-"):
            url = stripped.lstrip("-").strip()
            if url.startswith("http"):
                bullet_sources.append(url)
                continue

        m = FIELD_RE.match(stripped)
        if not m:
            # Continuation of the previous value.
            if current:
                fields[current] = str(fields.get(current, "")) + " " + stripped
            continue

        label, value = m.group(1).strip(), m.group(2).strip()
        key = KEY_MAP.get(norm(label)) or KEY_MAP.get(slug_key(label))
        if not key:
            continue
        current = key
        if key == "sources":
            if value.startswith("http"):
                bullet_sources.append(value)
            continue
        fields[key] = value

    if "name" not in fields:
        return None

    sources = [s for s in bullet_sources if s.startswith("http")]
    if fields.get("sources"):
        s = str(fields["sources"])
        if s.startswith("http"):
            sources.insert(0, s)

    return {
        "name": str(fields.get("name", "")).strip(),
        "brandRaw": str(fields.get("brand_raw", "")).strip(),
        "bodyRaw": str(fields.get("body_raw", "")).strip(),
        "statusRaw": str(fields.get("status_raw", "")).strip(),
        "description": str(fields.get("description", "")).strip(),
        "note": str(fields.get("note", "")).strip(),
        "sources": list(dict.fromkeys(sources)),
    }


def main() -> int:
    if not CARS_DIR.is_dir():
        print(f"missing Cars dir: {CARS_DIR}", file=sys.stderr)
        return 1

    cars = []
    skipped = []

    for folder in sorted(CARS_DIR.iterdir()):
        if not folder.is_dir():
            continue
        desc = folder / "description_fa.txt"
        if not desc.is_file():
            skipped.append(folder.name)
            continue

        parsed = parse_file(desc)
        if not parsed:
            skipped.append(folder.name)
            continue

        slug = folder.name
        # The bundled asset is a 640px JPEG produced by tools/build_images.py;
        # the source PNG in Cars/ is 1254px and far too heavy to ship.
        asset = ROOT / "assets" / "images" / "cars" / f"{slug}.jpg"
        has_image = asset.is_file()

        record = {
            "id": slug,
            "name": parsed["name"],
            "brand": canonical_brand(parsed["brandRaw"]),
            "brandRaw": parsed["brandRaw"],
            "body": body_category(parsed["bodyRaw"]),
            "bodyRaw": parsed["bodyRaw"],
            "market": market_type(parsed["statusRaw"]),
            "statusRaw": parsed["statusRaw"],
            "fuel": fuel_type(parsed["bodyRaw"], parsed["description"]),
            "description": parsed["description"],
            "note": parsed["note"],
            "sources": parsed["sources"],
            "image": f"assets/images/cars/{slug}.jpg" if has_image else None,
        }
        cars.append(record)

    cars.sort(key=lambda c: norm(c["name"]))

    OUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    with OUT_FILE.open("w", encoding="utf-8") as fh:
        json.dump(cars, fh, ensure_ascii=False, indent=2)
        fh.write("\n")

    with_img = sum(1 for c in cars if c["image"])
    brands = sorted({c["brand"] for c in cars})
    bodies: dict[str, int] = {}
    markets: dict[str, int] = {}
    fuels: dict[str, int] = {}
    for c in cars:
        bodies[c["body"]] = bodies.get(c["body"], 0) + 1
        markets[c["market"]] = markets.get(c["market"], 0) + 1
        fuels[c["fuel"]] = fuels.get(c["fuel"], 0) + 1

    print(f"wrote {OUT_FILE.relative_to(ROOT)}")
    print(f"  cars        : {len(cars)}")
    print(f"  with image  : {with_img}  (missing: {len(cars) - with_img})")
    print(f"  brands      : {len(brands)}")
    print(f"  body cats   : {bodies}")
    print(f"  market      : {markets}")
    print(f"  fuel        : {fuels}")
    if skipped:
        print(f"  skipped     : {skipped}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
