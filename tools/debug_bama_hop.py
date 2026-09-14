"""Why does bama report 'answered' but return no quotes?

The crawler marks a source reachable when the model page returns 200, then
fans out to up to 6 detail links. If those detail fetches fail or their
JSON-LD doesn't parse, the result is silently empty. Check each hop.
"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8",
}

DETAIL = re.compile(r'href="(https?://[^"]*?/car/detail-[^"]+)"')

for slug in ["tara", "saipa-quick", "peugeot-207", "kia-cerato"]:
    url = f"https://bama.ir/car/{slug}"
    r = requests.get(url, headers=H, timeout=25)
    print(f"\n=== /car/{slug} :: {r.status_code} len={len(r.text)}")

    links = list(dict.fromkeys(DETAIL.findall(r.text)))
    print(f"    detail links found: {len(links)}")
    for l in links[:3]:
        print(f"      {l}")

    if not links:
        continue

    for l in links[:3]:
        try:
            d = requests.get(l, headers=H, timeout=25)
        except Exception as e:
            print(f"      ERR {type(e).__name__} {l[:70]}")
            continue

        blocks = re.findall(
            r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', d.text, re.S)
        found = False
        for b in blocks:
            try:
                parsed = json.loads(b)
            except Exception:
                continue
            nodes = parsed if isinstance(parsed, list) else [parsed]
            for n in nodes:
                offers = n.get("offers") if isinstance(n, dict) else None
                if isinstance(offers, dict) and offers.get("price"):
                    print(f"      OK {d.status_code} price(raw)={offers['price']} "
                          f"cur={offers.get('priceCurrency')}")
                    found = True
        if not found:
            print(f"      -- {d.status_code} no priced JSON-LD ({len(blocks)} ld blocks)")
