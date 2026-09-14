"""Second pass: test more Iranian sites specifically for *per-model* runtime data.

The first pass found that most sites either 404 the search path or render
prices client-side. This pass targets sites whose data model is likely to be
per-model and server-rendered, and reports the exact evidence needed to write
a parser: status, size, whether the model name appears, and price-shaped
numbers grouped by magnitude band.
"""
import re
import time

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8",
}

FA = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩", "01234567890123456789")
MODEL = "پژو ۲۰۷"

CANDIDATES = [
    # Iranian car marketplaces / price publishers not covered yet
    ("divar-bama", "باما", "https://bama.ir/car/{q}"),
    ("bama-price", "باما قیمت", "https://bama.ir/car-price"),
    ("iranecar-price", "ایران‌ای‌کار قیمت", "https://iranecar.com/car-price/"),
    ("khodrobank-price", "خودروبانک قیمت", "https://www.khodrobank.com/Cars"),
    ("karnameh-price", "کارنامه", "https://www.karnameh.com/car-price"),
    ("karnameh-s", "کارنامه جست‌وجو", "https://www.karnameh.com/search?q={q}"),
    ("hamrah-price", "همراه مکانیک", "https://www.hamrah-mechanic.com/car-price/"),
    ("digi-mag", "دیجی‌کالا مگ", "https://www.digikala.com/mag/?s={q}"),
    ("hamshahri", "همشهری قیمت", "https://www.hamshahrionline.ir/?s={q}+قیمت"),
    ("donya", "دنیای اقتصاد", "https://donya-e-eqtesad.com/search?q={q}"),
    ("eghtesad", "اقتصاد آنلاین", "https://www.eghtesadonline.com/search?q={q}"),
    ("fararu", "فرارو", "https://fararu.com/fa/search?q={q}"),
    ("tabnak", "تابناک", "https://www.tabnak.ir/fa/search?q={q}"),
    ("khabaronline", "خبرآنلاین", "https://www.khabaronline.ir/search?q={q}"),
    ("shahrekhabar", "شهرخبر", "https://shahrekhabar.com/search?q={q}"),
    ("zoomit-price", "زومیت قیمت", "https://www.zoomit.ir/car-price/"),
    ("pelak-search", "پلاک", "https://pelak.io/"),
    ("bazar-iran", "بازار ایران", "https://www.bazariran.com/search?q={q}"),
    ("khodro45-s", "خودرو ۴۵", "https://khodro45.com/?s={q}"),
    ("autoshop", "اتوشاپ", "https://autoshop.ir/search?q={q}"),
]


def band(v):
    """Classify a number by the currency scale it looks like."""
    if 10_000_000 <= v <= 90_000_000_000:
        return "toman"
    if 100_000_000 <= v <= 900_000_000_000:
        return "rial?"
    return "other"


def probe(cid, label, template):
    url = template.replace("{q}", requests.utils.quote(MODEL))
    try:
        r = requests.get(url, headers=H, timeout=25, allow_redirects=True)
    except Exception as e:
        print(f"  [{cid:<16}] ERR {type(e).__name__} {str(e)[:45]}")
        return None

    body = r.text
    body_n = body.translate(FA)
    model_n = MODEL.replace(" ", "")
    present = model_n in body_n.replace(" ", "") or "207" in body_n

    bands = {"toman": 0, "rial?": 0, "other": 0}
    samples = []
    for m in re.finditer(r"([\d][\d,٬\s]{7,18})", body_n):
        digits = re.sub(r"[^\d]", "", m.group(1))
        if not digits:
            continue
        v = int(digits)
        b = band(v)
        bands[b] += 1
        if b != "other" and len(samples) < 3:
            samples.append(f"{v:,}")

    ok = r.status_code == 200 and bands["toman"] > 0
    mark = "** OK **" if ok else "        "
    print(f"  [{cid:<16}] {mark} {r.status_code} len={len(body):<8} model={str(present):<5} "
          f"toman={bands['toman']:<4} rial={bands['rial?']:<4}")
    if samples:
        print(f"       samples: {samples}")
    return {"id": cid, "ok": ok, "toman": bands["toman"], "model": present,
            "status": r.status_code}


if __name__ == "__main__":
    print(f"second pass for '{MODEL}'\n")
    results = []
    for cid, label, template in CANDIDATES:
        r = probe(cid, label, template)
        if r:
            results.append(r)
        time.sleep(1)

    print("\n=== QUALIFIED (200 + تومان-scale numbers present) ===")
    for r in results:
        if r["ok"]:
            print(f"  {r['id']:<18} toman_fields={r['toman']:<5} model_present={r['model']}")
