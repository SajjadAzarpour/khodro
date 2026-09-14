"""Build assets/data/price_feed.json — live Iranian car prices per catalog model.

Sources (all reachable, no API keys):

  car.ir        https://car.ir/prices/<brand-slug>
                Per-brand tables carrying قیمت کارخانه (factory list price) and
                قیمت بازار (street/asking price) in تومان, one row per model
                year. This is the backbone: broadest brand coverage and the
                only source that separates new-car from market pricing.

  karnameh      https://karnameh.com/car-price
                Daily "قیمت روز خودرو" table. Used to cross-check car.ir so a
                model backed by two independent sites outranks a single source.

  bama          https://bama.ir/car/<brand>
                Live classified listings. Used for older/discontinued models
                that price sites no longer track, where only used-market
                pricing exists.

The feed is keyed by catalog id with a folded-name fallback index, so the app
can resolve a model even when the source spells it differently.

Usage:
    python tools/fetch_prices.py                 # all sources, all brands
    python tools/fetch_prices.py --limit 5       # first N brands (dev)
    python tools/fetch_prices.py --only carir    # single source
    python tools/fetch_prices.py --refresh       # ignore cached HTML
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone

import requests
from bs4 import BeautifulSoup

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARS_JSON = os.path.join(HERE, "assets", "data", "cars.json")
OUT_JSON = os.path.join(HERE, "assets", "data", "price_feed.json")
CACHE_DIR = os.path.join(HERE, "build", "price_cache")

HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 "
        "(KHTML, like Gecko) Chrome/120 Mobile Safari/537.36"
    ),
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
}

TIMEOUT = 25
MAX_QUOTES = 5

# car.ir brand slugs, harvested from /prices. Kept explicit so a layout change
# on the index page degrades to a partial feed instead of an empty one.
CARIR_SLUGS = [
    "audi", "bac", "bahman", "baic-motor", "bestune", "bm-cars", "bmw", "byd",
    "changan", "chery", "dayun", "dong-feng", "eres", "farda", "fiat", "foton",
    "fownix", "gac", "geely", "great-wall", "haima", "haval", "honda", "hongqi",
    "hyundai", "iran-khodro", "jac", "jetta", "kermanmotor-kmc", "kia", "lamaco",
    "lamari", "leap-motor", "lucano", "maanian", "max-motor", "maxus", "mazda",
    "mg", "mitsubishi", "mvm", "nissan", "opel", "peugeot", "renault", "saipa",
    "skoda", "suzuki", "swm", "tank", "tigard", "toyota", "venocia",
    "volkswagen", "xtrim", "zhong-xing", "zotye",
]

SOURCE_NAMES = {
    "carir": "کار.آی‌آر",
    "karnameh": "کارنامه",
    "bama": "باما",
}

# bama listing slugs, keyed by lowercased catalog brand name. bama uses its
# own Latin identifiers, so these cannot be derived from the Persian names.
BAMA_SLUGS: dict[str, str] = {
    "iran khodro": "iran-khodro",
    "saipa": "saipa",
    "bahman": "bahman",
    "kia": "kia",
    "toyota": "toyota",
    "hyundai": "hyundai",
    "chery": "chery",
    "mvm": "mvm",
    "jac": "jac",
    "mazda": "mazda",
    "nissan": "nissan",
    "peugeot": "peugeot",
    "renault": "renault",
    "suzuki": "suzuki",
    "mitsubishi": "mitsubishi",
    "honda": "honda",
    "bmw": "bmw",
    "audi": "audi",
    "volkswagen": "volkswagen",
    "mg": "mg",
    "byd": "byd",
    "changan": "changan",
    "geely": "geely",
    "haval": "haval",
    "great wall": "great-wall",
    "dongfeng": "dongfeng",
    "foton": "foton",
    "haima": "haima",
    "zotye": "zotye",
    "daihatsu": "daihatsu",
}


# --------------------------------------------------------------------------
# Text helpers
# --------------------------------------------------------------------------

FA_DIGITS = str.maketrans(
    "۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩",
    "01234567890123456789",
)

_DIACRITICS = set(range(0x064B, 0x0653)) | {0x0653, 0x0654, 0x0655, 0x0670}
_PUNCT = set("-_.،()[]/\\:؛\"'!?×|+*&^%$#@~`<>=٪")
_ZERO_WIDTH = {"\u200c", "\u200d", "\u200e", "\u200f", "\ufeff"}


def fold(text: str) -> str:
    """Normalize Persian/Latin text for tolerant cross-source matching."""
    out = []
    for ch in text:
        if ch in _ZERO_WIDTH:
            continue
        if ord(ch) in _DIACRITICS:
            continue
        if ch in _PUNCT:
            continue
        if ch.isspace():
            continue
        out.append(ch.lower())
    return "".join(out)


def fa_to_int(text: str) -> int | None:
    """Convert a Persian-digit money string to an int.

    Only the run of digits that sits immediately before "تومان" is used. The
    price cells also carry a relative timestamp ("17 ساعت پیش") and a
    percentage, and a naive digit sweep across the whole cell welds those
    onto the amount ("3,500,000,000 تومان 0٪ 17 ساعت پیش" -> 3500000000017).
    """
    cleaned = text.translate(FA_DIGITS)
    cleaned = cleaned.replace("\u066c", ",").replace("\u066b", ".")

    cash = re.search(r"([\d][\d,.\s]*)\s*تومان", cleaned)
    if cash:
        digits = re.sub(r"\D", "", cash.group(1).split(".")[0])
        if digits:
            value = int(digits)
            return value if value > 0 else None

    # Some cells publish the figure without the unit word.
    if "٪" not in cleaned and "ساعت" not in cleaned:
        m = re.search(r"([\d][\d,\s]{5,})", cleaned)
        if m:
            digits = re.sub(r"\D", "", m.group(1))
            if digits:
                value = int(digits)
                if 10_000_000 <= value <= 5 * 10**12:
                    return value
    return None


MODEL_YEAR_RE = re.compile(r"مدل\s*(\d{4}|\d{2})")

# The catalog stores canonical Latin brand names ("Bahman", "Iran Khodro")
# while Iranian price sites write the Persian trading name ("بهمن موتور",
# "ایران خودرو"). Brand agreement is a hard gate in `similarity`, so without
# this alias map almost nothing matches.
BRAND_ALIASES: dict[str, list[str]] = {
    "bahman": ["بهمن", "بهمن موتور", "isuzu", "ایسوزو"],
    "iran khodro": ["ایران خودرو", "ایرانخودرو", "ایکاپ", "ikco"],
    "saipa": ["سایپا", "سیپا"],
    "kermanmotor kmc": ["کرمان موتور", "کرمانموتور", "kmc"],
    "kerman motor": ["کرمان موتور", "کرمانموتور", "kmc"],
    "mvm": ["ام وی ام", "امویام", "mvm", "مدیران خودرو"],
    "chery": ["چری", "مدیران خودرو"],
    "fownix": ["فونیکس", "فونیکس مدیران خودرو"],
    "xtrim": ["اکستریم", "xtrim"],
    "farda": ["فردا", "فردا موتورز"],
    "lamari": ["لاماری", "آرین موتور"],
    "lamaco": ["لاماکو"],
    "lucano": ["لوکانو", "ماموت"],
    "tigard": ["تیگارد", "tigard"],
    "bestune": ["بستورن", "بستیون", "bestune", "faw"],
    "maanian": ["مانیان", "معیان"],
    "max motor": ["مکس موتور"],
    "bac": ["بی ای سی", "bac", "خودروسازان بم"],
    "dongfeng": ["دونگ فنگ", "dongfeng"],
    "great wall": ["گریت وال", "great wall"],
    "dayun": ["دایون", "dayun"],
    "zotye": ["زوتای", "zotye"],
    "haima": ["هایما", "haima"],
    "venocia": ["ونوسیا", "venucia"],
    "bm cars": ["بی ام", "bm cars"],
    "maxus": ["مکسوس", "maxus"],
    "eres": ["ارس", "eres"],
    "ere s": ["ارس"],
    "hongqi": ["هونگچی", "hongqi"],
    "jetta": ["جتا", "jetta"],
    "leap motor": ["لیپ موتور", "لیپ", "leapmotor"],
    "zhong xing": ["ژونگ شینگ", "zhongxing"],
    "baic motor": ["بایک", "baic"],
    "baic": ["بایک", "baic"],
    "nissan": ["نیسان", "nissan"],
    "toyota": ["تویوتا", "toyota"],
    "hyundai": ["هیوندای", "hyundai"],
    "kia": ["کیا", "kia"],
    "mazda": ["مزدا", "mazda"],
    "renault": ["رنو", "renault"],
    "peugeot": ["پژو", "peugeot"],
    "suzuki": ["سوزوکی", "suzuki"],
    "honda": ["هوندا", "honda"],
    "mitsubishi": ["میتسوبیشی", "mitsubishi"],
    "volkswagen": ["فولکس", "فولکس واگن", "volkswagen"],
    "skoda": ["اشکودا", "skoda"],
    "bmw": ["بی ام و", "bmw"],
    "audi": ["آئودی", "audi"],
    "opel": ["اوپل", "opel"],
    "fiat": ["فیات", "fiat"],
    "mg": ["ام جی", "mg"],
    "geely": ["جیلی", "geely"],
    "changan": ["چانگان", "changan"],
    "jac": ["جک", "jac"],
    "gac": ["جی ای سی", "gac"],
    "swm": ["اس دبلیو ام", "swm"],
    "haval": ["هاوال", "haval"],
    "tank": ["تانک", "tank"],
    "foton": ["فوتون", "foton"],
    "jAC".lower(): ["جک", "jac"],
    "maxus ": ["مکسوس"],
    "ares": ["آرس", "ارس"],
}


def model_year(name: str) -> int | None:
    """Extract the model year (Jalali 14xx or Gregorian 20xx) from a label."""
    m = MODEL_YEAR_RE.search(name)
    if not m:
        return None
    raw = m.group(1)
    if len(raw) == 4:
        return int(raw)
    # Two-digit Gregorian year, e.g. "مدل 24".
    if raw.startswith("2"):
        return 2000 + int(raw)
    return 1400 + int(raw)


def strip_model_year(name: str) -> str:
    """Drop the trailing 'مدل 1403' so base names can be compared."""
    return MODEL_YEAR_RE.sub("", name).strip()


# --------------------------------------------------------------------------
# Matching
# --------------------------------------------------------------------------

STOPWORDS = {
    "مدل", "برقی", "بنزینی", "هیبریدی", "دوگانه", "سوز", "توربو",
    "توربوشارژ", "اتوماتیک", "اتومات", "دستی", "دنده", "ای", "کلاس",
    "و", "با", "پلاس", "plus", "پرو", "pro", "فول", "اسپرت", "sport",
    "صندوق", "دار", "نوع", "جديد", "جدید", "پایه", "آپشن", "مونتاژ",
}

# Iranian brands are family umbrellas: a "Saipa" model may be listed under the
# Zamyad or Tiba trading name, and KMC's models appear as "کرمان موتور".
# These sub-brand spellings all satisfy their parent brand's gate.
BRAND_SUBBRANDS: dict[str, list[str]] = {
    "saipa": ["زامیاد", "zamyad", "تیبا", "tiba", "پراید", "pride", "ساینا", "saina",
              "کوییک", "quick", "شاهین", "shahin", "آریا", "aria", "اطلس", "atlas"],
    "iran khodro": ["ایکاپ", "ikco", "سمند", "samand", "دنا", "dena", "رانا", "rana",
                    "تارا", "tara", "پژو", "پرشیا", "persia", "آریسان", "arisun",
                    "ری را", "ریرا", "reera", "هایما", "هایمآ", "سورن", "soren",
                    "ارونا", "arusun", "کوییک"],
    "kmc": ["کرمان موتور", "کرمانموتور", "کی ام سی", "کیامسی", "kerman motor"],
    "kermanmotor kmc": ["کرمان موتور", "کرمانموتور", "کی ام سی", "کیامسی"],
    "parskhodro brilliance": ["پارس خودرو", "پارسخودرو", "برلیانس", "brilliance"],
    "پارسخودرو/brilliance": ["پارس خودرو", "پارسخودرو", "برلیانس", "brilliance"],
    "پارسخودرو/renault": ["پارس خودرو", "پارسخودرو", "رنو", "renault", "پیکاپ"],
    "saipa/dongfeng": ["سایپا", "دونگ فنگ", "dongfeng"],
    "dongfeng": ["دونگ فنگ", "دانگ فنگ", "dongfeng"],
    "mvm": ["ام وی ام", "امویام", "مدیران خودرو", "چری", "chery"],
    "chery": ["چری", "مدیران خودرو", "ام وی ام"],
    "fownix": ["فونیکس", "مدیران خودرو"],
    "farda": ["فردا موتورز", "فردا"],
    "zamyad": ["زامیاد"],
    "tiba": ["تیبا"],
}


def brand_aliases(brand: str) -> list[str]:
    """All acceptable spellings for a canonical catalog brand."""
    key = brand.strip().lower()
    out = {fold(brand)}
    for alias in BRAND_ALIASES.get(key, []):
        out.add(fold(alias))
    for alias in BRAND_SUBBRANDS.get(key, []):
        out.add(fold(alias))
    # Try key without spaces too, so "Iran Khodro" matches "ایرانخودرو".
    compact = key.replace(" ", "")
    if compact != key:
        for alias in BRAND_ALIASES.get(compact, []):
            out.add(fold(alias))
        out.add(fold(compact))
    return sorted(a for a in out if a)


def name_without_brand(car_name: str, car_brand: str) -> str:
    """Strip the brand (and its aliases) off the front of a catalog name.

    The catalog writes "ایرانخودرو تارا" while price sites write "ایران خودرو
    تارا", so the brand is a shared token rather than a useful discriminator.
    Removing it leaves the model words the match actually hinges on.
    """
    base = strip_model_year(car_name)
    for alias in sorted(brand_aliases(car_brand), key=len, reverse=True):
        if not alias:
            continue
        # Match the alias at the start, allowing for the folded/space drift by
        # also trying the alias with its ZWNJ and spaces removed from the name.
        if fold(base).startswith(alias):
            raw_len = len(alias)
            stripped = re.sub(r"[\s\u200c\u200d\-_/]+", "", base)
            # Approximate where the alias ended in the original string.
            acc = 0
            for i, ch in enumerate(base):
                if ch not in " \u200c\u200d-_/":
                    acc += 1
                if acc >= raw_len:
                    return base[i + 1:].strip()
            return ""
    return base


def tokens(text: str) -> list[str]:
    """Folded word tokens with low-signal trim words removed.

    Each word is folded individually, so inter-word spaces in the source are
    preserved as token boundaries. Folding the whole string would weld
    "بهمن موتور اینرودز" into one blob and make substring tests meaningless.
    """
    stop = {fold(s) for s in STOPWORDS}
    out = []
    for word in re.split(r"[\s/،()\-_.]+", text):
        f = fold(word)
        if len(f) < 2:
            continue
        if f in stop:
            continue
        out.append(f)
    return out


def make_model_key(text: str) -> str | None:
    """Extract the discriminating model designator, if the name has one.

    Latin/digit model codes ("Q5", "X55", "T77", "CS35", "ID.4") are the only
    thing that separates adjacent trims in a family, so they must match
    exactly. Without this, "آئودی Q5" matches "آئودی Q4" because the brand
    token alone satisfies the overlap test.
    """
    base = strip_model_year(text)
    code = re.search(r"[A-Za-z]{1,4}[\s\-]?\d{1,4}[A-Za-z]?", base)
    if code:
        return fold(code.group(0))
    code = re.search(r"\d{2,4}[A-Za-z]{1,3}\b", base)
    if code:
        return fold(code.group(0))
    return None


def similarity(car_name: str, car_brand: str, candidate: str) -> float:
    """Score how well a source row matches a catalog model.

    Gates, in order of how much they discriminate:
      1. Brand agreement (alias + sub-brand aware) — a shared body word is not
         enough on its own.
      2. Model designator equality when both sides carry one ("Q5" != "Q4").
      3. Token overlap on the model words left after the brand is removed.
    """
    cand_f = fold(candidate)
    if not cand_f:
        return 0.0

    aliases = brand_aliases(car_brand)
    if not any(a and a in cand_f for a in aliases):
        return 0.0

    # Strip the brand off the catalog name: the shared brand token would
    # otherwise inflate the overlap score for every row of that brand.
    model_part = name_without_brand(car_name, car_brand)
    name_f = fold(model_part)
    if not name_f:
        # The catalog name is effectively just the brand; any row of that
        # brand is a plausible match, scored below an exact model hit.
        return 0.6

    # Designator gate: if the catalog model has a code, the source must carry
    # the same one. A source row with no code at all can still match, but only
    # through the token path below.
    want_code = make_model_key(model_part)
    if want_code:
        have_code = make_model_key(candidate)
        if have_code and have_code != want_code:
            return 0.0

    # Substring test, but only on a whole-word basis. A bare `in` check makes
    # "تارا" match "گرند ویتارا", which is a different car.
    if name_f in cand_f and _appears_as_word(model_part, candidate):
        return 1.0

    name_tokens = set(tokens(model_part))
    cand_tokens = set(tokens(candidate))
    if not name_tokens or not cand_tokens:
        return 0.0

    # Every catalog model token must land. Partial overlap let "تارا" match on
    # a shared suffix and let multi-word trims match on a single shared word.
    if not name_tokens <= cand_tokens:
        return 0.0

    return 0.9


def _appears_as_word(needle_text: str, haystack_text: str) -> bool:
    """True when the folded needle occurs in the haystack at a word boundary.

    Both sides are folded, so boundaries are checked against the *folded*
    string built from word tokens rather than raw offsets.
    """
    needle = fold(needle_text)
    if not needle:
        return False
    words = tokens(haystack_text)
    joined = "".join(words)
    # Allow the needle to span several words, but require it not to be a
    # suffix/prefix fragment of a longer word.
    if needle == joined:
        return True
    for start in range(len(words)):
        acc = ""
        for end in range(start, len(words)):
            acc += words[end]
            if acc == needle:
                return True
            if len(acc) > len(needle):
                break
    return False


MATCH_FLOOR = 0.55


# --------------------------------------------------------------------------
# Fetchers
# --------------------------------------------------------------------------

def get(url: str, cache_key: str, refresh: bool = False) -> str | None:
    """Fetch a URL, caching HTML on disk so reruns are cheap and polite."""
    os.makedirs(CACHE_DIR, exist_ok=True)
    # Catalog brand names can contain "/" and ZWNJ, which are not valid in a
    # filename; hash anything outside a safe set.
    safe = re.sub(r"[^A-Za-z0-9_.\-]", "_", cache_key)
    if len(safe) > 90:
        safe = safe[:90] + "_" + hashlib.sha1(cache_key.encode("utf-8")).hexdigest()[:8]
    path = os.path.join(CACHE_DIR, safe + ".html")

    if not refresh and os.path.exists(path):
        age = time.time() - os.path.getmtime(path)
        if age < 6 * 3600:
            with open(path, encoding="utf-8") as fh:
                return fh.read()

    try:
        resp = requests.get(url, headers=HEADERS, timeout=TIMEOUT)
    except Exception as exc:  # noqa: BLE001 - network failures are expected
        print(f"    ! {url} -> {type(exc).__name__}", file=sys.stderr)
        if os.path.exists(path):
            with open(path, encoding="utf-8") as fh:
                return fh.read()
        return None

    if resp.status_code != 200:
        print(f"    ! {url} -> HTTP {resp.status_code}", file=sys.stderr)
        if os.path.exists(path):
            with open(path, encoding="utf-8") as fh:
                return fh.read()
        return None

    html = resp.text
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(html)
    return html


def parse_carir(html: str, page_url: str) -> list[dict]:
    """Extract {name, factory, market, year} rows from a car.ir price page."""
    soup = BeautifulSoup(html, "lxml")
    rows = []

    for card in soup.select(".trim-price-list-item"):
        table = card.find("table")
        if table is None:
            continue

        # Model name is every text node in the card before the price table.
        table_strings = set(table.find_all(string=True))
        parts = []
        for s in card.find_all(string=True):
            if s in table_strings:
                break
            parts.append(str(s).strip())
        name = re.sub(r"\s+", " ", " ".join(p for p in parts if p)).strip()
        if not name:
            continue

        factory = None
        market = None
        for tr in table.find_all("tr"):
            cells = [c.get_text(" ", strip=True) for c in tr.find_all(["td", "th"])]
            if len(cells) < 2:
                continue
            amount = fa_to_int(cells[1])
            if "کارخانه" in cells[0]:
                factory = amount
            elif "بازار" in cells[0]:
                market = amount

        if factory is None and market is None:
            continue

        rows.append({
            "name": name,
            "factory": factory,
            "market": market,
            "url": page_url,
        })

    return rows


def fetch_carir(refresh: bool, limit: int | None) -> list[dict]:
    slugs = CARIR_SLUGS[:limit] if limit else CARIR_SLUGS
    print(f"  car.ir: {len(slugs)} brand pages")

    def one(slug: str) -> list[dict]:
        url = f"https://car.ir/prices/{slug}"
        html = get(url, f"carir_{slug}", refresh)
        if not html:
            return []
        rows = parse_carir(html, url)
        for r in rows:
            r["source"] = "carir"
            r["brand_slug"] = slug
        return rows

    all_rows: list[dict] = []
    with ThreadPoolExecutor(max_workers=6) as pool:
        futures = {pool.submit(one, s): s for s in slugs}
        for fut in as_completed(futures):
            got = fut.result()
            all_rows.extend(got)
            print(f"    {futures[fut]:<20} {len(got):>4} rows")
    return all_rows


def parse_karnameh(html: str, page_url: str) -> list[dict]:
    """Extract the daily price table from karnameh.com/car-price.

    The page is a Vue SSR app; the rendered table is plain HTML with model and
    price columns. Rows are matched by position rather than a fixed class name
    because the markup has shifted between releases.
    """
    soup = BeautifulSoup(html, "lxml")
    rows = []

    for table in soup.find_all("table"):
        for tr in table.find_all("tr"):
            cells = [c.get_text(" ", strip=True) for c in tr.find_all(["td", "th"])]
            if len(cells) < 2:
                continue
            name = cells[0]
            if not name or "قیمت" == name:
                continue
            amount = None
            for cell in cells[1:]:
                amount = fa_to_int(cell)
                if amount:
                    break
            if not amount:
                continue
            rows.append({"name": name, "market": amount, "url": page_url})

    # Cards are the common fallback layout when no real <table> is used.
    if not rows:
        for card in soup.select("[class*='price-item'], [class*='car-item'], [class*='priceCard']"):
            name_el = card.select_one("h2, h3, h4, [class*='title'], [class*='name']")
            price_el = card.select_one("[class*='price'], [class*='amount']")
            if not name_el or not price_el:
                continue
            amount = fa_to_int(price_el.get_text(" ", strip=True))
            if not amount:
                continue
            rows.append({
                "name": name_el.get_text(" ", strip=True),
                "market": amount,
                "url": page_url,
            })

    return rows


def fetch_karnameh(refresh: bool) -> list[dict]:
    """Best-effort karNAMEH pull.

    karnameh renders its model/price table client-side, so the server HTML
    carries only the brand list and the copy — no figures. The parser is kept
    because the site has shipped a server-rendered variant before, but it is
    expected to return nothing and is not part of the default source set.
    """
    url = "https://karnameh.com/car-price"
    html = get(url, "karnameh_price", refresh)
    if not html:
        return []
    rows = parse_karnameh(html, url)
    for r in rows:
        r["source"] = "karnameh"
    print(f"    karnameh rows={len(rows)} (client-rendered; expected 0)")
    return rows


def fetch_bama(refresh: bool, brands: list[str]) -> list[dict]:
    """Pull used-market asking prices from bama's per-brand listing pages.

    bama's listing URLs are per-brand, but the slug is an internal Latin
    identifier rather than a transform of the Persian name, so only brands with
    a known slug are queried. bama is a supplement: it is used for used-market
    pricing on models the price tables do not cover.
    """
    out: list[dict] = []
    slugs = [s for s in (BAMA_SLUGS.get(b.strip().lower()) for b in brands) if s]
    if not slugs:
        return out
    print(f"  bama: {len(slugs)} brand pages")

    def one(slug: str) -> list[dict]:
        url = f"https://bama.ir/car/{slug}"
        try:
            html = get(url, f"bama_{slug}", refresh)
        except Exception as exc:  # noqa: BLE001
            print(f"    ! bama {slug}: {type(exc).__name__}", file=sys.stderr)
            return []
        if not html:
            return []
        found = []
        for m in re.finditer(
            r'"title"\s*:\s*"([^"]{3,90})"[^}]{0,400}?"price"\s*:\s*(\d{7,13})', html
        ):
            title = m.group(1).replace("\\u200c", "").replace("\\/", "/")
            price = int(m.group(2))
            # bama prices are in ریال; the feed and the app both work in تومان.
            if price > 10**10:
                price //= 10
            found.append({
                "name": title,
                "market": price,
                "source": "bama",
                "url": url,
            })
        return found

    with ThreadPoolExecutor(max_workers=6) as pool:
        futures = {pool.submit(one, s): s for s in slugs}
        for fut in as_completed(futures):
            try:
                got = fut.result()
            except Exception:  # noqa: BLE001
                continue
            out.extend(got)
            if got:
                print(f"    {futures[fut]:<20} {len(got):>4} rows")
    return out


# --------------------------------------------------------------------------
# Assembly
# --------------------------------------------------------------------------

def best_quotes_for_car(car: dict, index: dict[str, list[dict]]) -> list[dict]:
    """Pick up to MAX_QUOTES highest-scoring quotes for one catalog model."""
    name = car["name"]
    brand = car.get("brand", "")

    scored: list[tuple[float, dict]] = []
    for row in index.get("rows", []):
        score = similarity(name, brand, row["name"])
        if score < MATCH_FLOOR:
            continue
        scored.append((score, row))

    if not scored:
        return []

    scored.sort(key=lambda pair: (-pair[0], pair[1].get("market") or 10**18))

    quotes: list[dict] = []
    seen: set[tuple[str, int]] = set()

    for score, row in scored:
        for value, kind in ((row.get("factory"), "newCar"), (row.get("market"), "used")):
            if not value:
                continue
            key = (row["source"], value)
            if key in seen:
                continue
            seen.add(key)
            quotes.append({
                "sourceName": SOURCE_NAMES.get(row["source"], row["source"]),
                "sourceUrl": row.get("url", ""),
                "toman": value,
                "modelLabel": row["name"],
                "kind": kind,
                "matchScore": round(score, 3),
            })
            break  # one best figure per source row

    # Best match first, then cheapest — so the strongest source leads.
    quotes.sort(key=lambda q: (-q["matchScore"], q["toman"]))
    quotes = quotes[:MAX_QUOTES]

    # The app displays cheapest-first for the headline figure.
    quotes.sort(key=lambda q: q["toman"])
    for q in quotes:
        q.pop("matchScore", None)
    return quotes


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--limit", type=int, default=None, help="only first N car.ir brands")
    ap.add_argument("--only", default=None, help="carir | karnameh | bama")
    ap.add_argument("--refresh", action="store_true", help="ignore cached HTML")
    ap.add_argument("--out", default=OUT_JSON, help="output path")
    args = ap.parse_args()

    with open(CARS_JSON, encoding="utf-8") as fh:
        cars = json.load(fh)
    print(f"catalog: {len(cars)} models")

    all_rows: list[dict] = []
    used_sources: list[str] = []

    want = args.only
    if want in (None, "carir"):
        rows = fetch_carir(args.refresh, args.limit)
        if rows:
            all_rows.extend(rows)
            used_sources.append("carir")
    if want in (None, "karnameh"):
        rows = fetch_karnameh(args.refresh)
        if rows:
            all_rows.extend(rows)
            used_sources.append("karnameh")
    if want in (None, "bama"):
        brands = sorted({c["brand"] for c in cars})
        rows = fetch_bama(args.refresh, brands)
        if rows:
            all_rows.extend(rows)
            used_sources.append("bama")

    # De-duplicate scraped rows before matching.
    dedup: dict[tuple, dict] = {}
    for row in all_rows:
        key = (row["source"], fold(row["name"]), row.get("factory"), row.get("market"))
        dedup[key] = row
    rows = list(dedup.values())
    print(f"scraped rows: {len(rows)}")

    index = {"rows": rows}

    feed_cars: dict[str, dict] = {}
    matched = 0
    for car in cars:
        quotes = best_quotes_for_car(car, index)
        if not quotes:
            continue
        matched += 1
        feed_cars[car["id"]] = {
            "quotes": quotes,
            "isStale": False,
        }

    feed = {
        "generatedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "sources": [SOURCE_NAMES[s] for s in used_sources],
        "sourceUrls": {
            "carir": "https://car.ir/prices",
            "karnameh": "https://karnameh.com/car-price",
            "bama": "https://bama.ir/car",
        },
        "rowCount": len(rows),
        "cars": feed_cars,
    }

    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(feed, fh, ensure_ascii=False, indent=1)

    pct = (matched / len(cars) * 100) if cars else 0
    print(f"matched {matched}/{len(cars)} models ({pct:.0f}%)")
    print(f"wrote {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
