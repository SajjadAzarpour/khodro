"""Hunt for additional Iranian car-market sites that expose *runtime-parseable*
per-model prices, so the on-device crawler has more than three sources.

A candidate qualifies only if:
  1. a plain GET/POST for a model name returns 200 with a body we can parse,
  2. the body contains price-shaped numbers near the model name,
  3. the numbers are تومان-scale (10^7..10^11) once normalised.

Sites that render prices only via client-side JS are useless here — the device
has no headless browser — so an HTML response with no numbers is a fail, not a
partial.
"""
import json
import re
import sys

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "application/json, text/html;q=0.9, */*;q=0.8",
}

MODEL = "پژو ۲۰۷"
MODEL2 = "تارا"

FA_DIGITS = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩", "01234567890123456789")


def norm(text):
    return text.translate(FA_DIGITS)


def price_numbers(body):
    """Pull تومان-scale numbers out of a page, tolerant of Persian digits."""
    body = norm(body)
    out = []
    for m in re.finditer(r"([\d][\d,٬٫\s]{7,20})\s*(?:تومان|تومن)", body):
        digits = re.sub(r"[^\d]", "", m.group(1))
        if not digits:
            continue
        v = int(digits)
        # Reject the relative-timestamp weld: "... تومان 17 ساعت پیش".
        if 10_000_000 <= v <= 200_000_000_000:
            out.append(v)
    return out


def json_numbers(body):
    """Pull price-shaped values out of embedded JSON."""
    out = []
    for m in re.finditer(r'"(?:price|amount|basePrice|priceValue|minPrice|maxPrice|value)"\s*:\s*"?(\d{6,14})', body):
        v = int(m.group(1))
        if 10_000_000 <= v <= 200_000_000_000:
            out.append(v)
        elif 100_000_000 <= v <= 2_000_000_000_000:
            out.append(v)  # likely ريال
    return out


CANDIDATES = [
    # (id, label, url template, note)
    ("karnameh", "کارنامه", "https://www.karnameh.com/car-price", "published price table"),
    ("karnameh-search", "کارنامه جست‌وجو", "https://www.karnameh.com/search?q={q}", "search"),
    ("khodrobank", "خودروبانک", "https://www.khodrobank.com/Cars/Price", "price list"),
    ("khodrobank-s", "خودروبانک جست‌وجو", "https://www.khodrobank.com/search?q={q}", "search"),
    ("hamrah", "همراه مکانیک", "https://www.hamrah-mechanic.com/mag/car-price/", "mag price"),
    ("pedal", "پدال", "https://www.pedal.ir/search?q={q}", "search"),
    ("iranecar", "ایران‌ای‌کار", "https://iranecar.com/?s={q}", "wp search"),
    ("digikala", "دیجی‌کالا", "https://api.digikala.com/v1/search/?q={q}&category=car", "json api"),
    ("torob", "ترب", "https://api.torob.com/v4/base-product/search/?q={q}&page=0", "json api"),
    ("bama-api", "باما API", "https://bama.ir/api/v1/search?q={q}", "json api"),
    ("divar-html", "دیوار HTML", "https://divar.ir/s/tehran/car?q={q}", "html"),
    ("mashin", "ماشین", "https://mashin.ir/search?q={q}", "search"),
    ("car", "کار.آی‌آر جست‌وجو", "https://car.ir/search?q={q}", "site search"),
    ("asbe", "اسب بخار", "https://www.asbe-bokhar.com/search?q={q}", "search"),
    ("zoomit", "زومیت", "https://www.zoomit.ir/search/?q={q}", "search"),
    ("khodro45", "خودرو ۴۵", "https://khodro45.com/?s={q}&post_type=product", "woo search"),
    ("pelak", "پلاک", "https://pelak.io/search?q={q}", "search"),
    ("autokhabar", "خودروکار", "https://khodrocar.com/?s={q}", "wp search"),
]


def probe(cid, label, template, note):
    q = requests.utils.quote(MODEL)
    url = template.replace("{q}", q)
    try:
        r = requests.get(url, headers=H, timeout=20, allow_redirects=True)
    except Exception as e:
        print(f"  [{cid:<16}] ERR {type(e).__name__}: {str(e)[:50]}")
        return None

    body = r.text
    ct = r.headers.get("content-type", "")[:30]
    toman = price_numbers(body)
    js = json_numbers(body)
    model_hit = MODEL.replace(" ", "") in norm(body).replace(" ", "") or "207" in norm(body)

    status = "OK " if (toman or js) and r.status_code == 200 else "no "
    print(f"  [{cid:<16}] {status} {r.status_code} len={len(body):<7} ct={ct}")
    print(f"       تومان: {len(toman)} sample={[f'{v:,}' for v in toman[:3]]}")
    print(f"       json : {len(js)} sample={[f'{v:,}' for v in js[:3]]}")
    print(f"       model present: {model_hit} | {note}")

    return {"id": cid, "toman": len(toman), "json": len(js), "model": model_hit,
            "status": r.status_code, "len": len(body)}


if __name__ == "__main__":
    print(f"probing candidates for '{MODEL}'\n")
    results = []
    for cid, label, template, note in CANDIDATES:
        r = probe(cid, label, template, note)
        if r:
            results.append(r)
        print()

    print("\n=== viable (responded 200 with price-shaped numbers) ===")
    for r in results:
        if r["status"] == 200 and (r["toman"] or r["json"]):
            print(f"  {r['id']:<16} toman={r['toman']:<4} json={r['json']:<4} model={r['model']}")
