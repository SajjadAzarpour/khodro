"""Extract bama's NUXT payload and ItemList JSON-LD, which is where prices live."""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

FA = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩", "01234567890123456789")

for slug in ["peugeot-207", "tara"]:
    url = f"https://bama.ir/car/{slug}"
    r = requests.get(url, headers=H, timeout=30)
    print(f"\n{'='*72}\n{url} :: {r.status_code}")

    # --- JSON-LD ItemList ---
    for h in re.findall(r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', r.text, re.S):
        try:
            ld = json.loads(h)
        except Exception:
            continue
        if ld.get("@type") == "ItemList":
            items = ld.get("itemListElement") or []
            print(f"\n  JSON-LD ItemList: {len(items)} items")
            for it in items[:6]:
                print(f"    {json.dumps(it, ensure_ascii=False)[:300]}")

    # --- NUXT payload: find price-bearing objects ---
    m = re.search(r'window\.__NUXT__\s*=\s*(.*?);?\s*</script>', r.text, re.S)
    if not m:
        m = re.search(r'window\.__NUXT__\s*=\s*(.*)', r.text, re.S)
    if m:
        blob = m.group(1)
        print(f"\n  NUXT blob len={len(blob)}")
        # Pull key/value pairs that look like product entries
        for key in ["price", "basePrice", "priceText", "price_text", "amount", "title", "name"]:
            hits = re.findall(rf'"{key}"\s*:\s*("(?:[^"\\]|\\.)*"|\d+)', blob)
            if hits:
                print(f"    {key}: {len(hits)} -> {hits[:4]}")

        # Find the biggest array of objects in the payload
        arrays = re.findall(r'\[\{.{0,600}?\}\]', blob)
        if arrays:
            biggest = max(arrays, key=len)
            try:
                parsed = json.loads(biggest)
                print(f"\n  largest array: {len(parsed)} objects, keys={list(parsed[0].keys())[:20]}")
                print(f"    item0: {json.dumps(parsed[0], ensure_ascii=False)[:400]}")
            except Exception:
                print(f"\n  largest array (raw, {len(biggest)} chars): {biggest[:300]}")
