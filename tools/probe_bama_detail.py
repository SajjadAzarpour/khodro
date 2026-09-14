"""Bama detail pages: do they carry a price on the server-rendered HTML?"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

FA = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩", "01234567890123456789")

urls = [
    "https://bama.ir/car/detail-m0nyuxk4-tara-automaticv4-lx-1404",
    "https://bama.ir/car/detail-5yrlgz34-peugeot-207-automaticmc-1401",
]

for url in urls:
    r = requests.get(url, headers=H, timeout=30)
    body = r.text.translate(FA)
    print(f"\n{'='*72}\n{url}\n  {r.status_code} len={len(body)}")

    # JSON-LD
    for h in re.findall(r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', body, re.S):
        try:
            ld = json.loads(h)
        except Exception:
            continue
        t = ld.get("@type")
        if t in ("Product", "Car", "Offer", "Vehicle"):
            print(f"  LD {t}: {json.dumps(ld, ensure_ascii=False)[:500]}")
        elif "offers" in ld:
            print(f"  LD {t} offers: {json.dumps(ld['offers'], ensure_ascii=False)[:300]}")

    # تومان in text
    hits = []
    for m in re.finditer(r'([\d][\d,٬\s]{7,18})\s*(?:تومان|تومن)', body):
        d = re.sub(r"[^\d]", "", m.group(1))
        if d and 10_000_000 <= int(d) <= 90_000_000_000:
            hits.append(int(d))
    print(f"  تومان figures: {len(hits)} {[f'{v:,}' for v in hits[:6]]}")

    # meta tags (og:price, product:price)
    for m in re.finditer(r'<meta[^>]+(?:price|amount)[^>]*>', body, re.I):
        print(f"  META: {m.group(0)[:180]}")

    # nuxt state
    m = re.search(r'window\.__NUXT__\s*=\s*(.*?);?\s*</script>', body, re.S)
    if m:
        blob = m.group(1)
        print(f"  NUXT len={len(blob)}")
        for key in ["price", "base_price", "basePrice", "amount", "priceText"]:
            vals = re.findall(rf'"{key}"\s*:\s*("(?:[^"\\]|\\.)*"|\d+)', blob)
            if vals:
                print(f"     {key}: {vals[:6]}")
