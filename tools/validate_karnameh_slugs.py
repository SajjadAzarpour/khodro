"""Test karnameh's 63 top-level slugs directly as model pages.

The /car-price index lists 63 slugs that are a mix of brands and popular
models (Peugeot, Tara, Quick, Dena...). Since each /car-price/<slug> page
carries a price payload, the slug space IS the index — no tree walk needed.
"""
import json
import re
import time

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

r = requests.get("https://www.karnameh.com/car-price", headers=H, timeout=30)
slugs = sorted({p.split("/")[2] for p in re.findall(r'href="(/car-price/[^"?#]+)"', r.text)
                if len(p.split("/")) == 3})
print(f"testing {len(slugs)} slugs\n")

rows = []
for i, slug in enumerate(slugs):
    try:
        rr = requests.get(f"https://www.karnameh.com/car-price/{slug}", headers=H,
                          timeout=20, allow_redirects=True)
        if rr.status_code != 200 or "/404" in rr.url:
            continue
        m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', rr.text, re.S)
        if not m:
            continue
        blob = m.group(1)
        lo = re.search(r'"average_60_percent_of_price"\s*:\s*(\d+)', blob)
        hi = re.search(r'"average_140_percent_of_price"\s*:\s*(\d+)', blob)
        fa = re.search(r'"brand_fa"\s*:\s*"([^"]+)"', blob)
        en = re.search(r'"brand_en"\s*:\s*"([^"]+)"', blob)
        cnt = re.search(r'"count"\s*:\s*(\d+)', blob)
        if lo and hi:
            rows.append({
                "slug": slug,
                "fa": fa.group(1) if fa else "",
                "en": en.group(1) if en else "",
                "count": int(cnt.group(1)) if cnt else 0,
                "lo": int(lo.group(1)),
                "hi": int(hi.group(1)),
            })
    except Exception:
        pass
    if i % 15 == 0:
        print(f"  ...{i}/{len(slugs)}  resolved={len(rows)}")
    time.sleep(0.4)

print(f"\n{'slug':<22} {'fa':<18} {'count':>6} {'60%':>16} {'140%':>16}")
print("-" * 84)
for x in rows:
    print(f"{x['slug']:<22} {x['fa']:<18} {x['count']:>6} {x['lo']:>16,} {x['hi']:>16,}")

with open("tools/karnameh_slugs.json", "w", encoding="utf-8") as f:
    json.dump(rows, f, ensure_ascii=False, indent=2)
print(f"\n{len(rows)}/{len(slugs)} slugs carry a price payload -> tools/karnameh_slugs.json")
