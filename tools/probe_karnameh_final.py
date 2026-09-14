"""Confirm karnameh's two usable surfaces:

  1. /car-price/manufacturer/<brand>  -- brand page whose __NEXT_DATA__ may
     hydrate the model rows (not just the brand list).
  2. api-gw.karnameh.com + /api/v1/...  -- the gateway the web app calls.

If (1) hydrates model rows, no gateway probing is needed: plain HTML + a JSON
blob is the most robust thing to parse on-device.
"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "application/json, text/html;q=0.9,*/*;q=0.8",
}

print("=== 1. manufacturer pages ===")
for brand in ["saipa", "IranKhodro", "peugeot", "bahman"]:
    url = f"https://www.karnameh.com/car-price/manufacturer/{brand}"
    try:
        r = requests.get(url, headers=H, timeout=25)
        m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
        if not m:
            print(f"\n  {brand}: {r.status_code} no NEXT_DATA len={len(r.text)}")
            continue
        data = json.loads(m.group(1))
        queries = data["props"]["pageProps"]["dehydratedState"]["queries"]
        print(f"\n  {brand}: {r.status_code} queries={len(queries)}")
        for q in queries:
            qk = str(q.get("queryKey"))[:80]
            d = q.get("state", {}).get("data")
            n = len(d) if isinstance(d, (list, dict)) else "-"
            print(f"    {qk} -> {type(d).__name__}[{n}]")
            if isinstance(d, list) and d and isinstance(d[0], dict):
                print(f"       keys: {list(d[0].keys())[:16]}")
                print(f"       item0: {json.dumps(d[0], ensure_ascii=False)[:280]}")
    except Exception as e:
        print(f"  {brand}: ERR {type(e).__name__} {str(e)[:60]}")

print("\n\n=== 2. api-gw probe ===")
GW = "https://api-gw.karnameh.com"
for path in [
    "/api/v1/brand-model/search/",
    "/api/v1/brand-model/search/?brand=saipa",
    "/api/v1/cars/full-name-details/",
    "/clutch/api/v1/search-car/?brand=saipa",
    "/api/v1/zero-price-list/",
]:
    try:
        r = requests.get(GW + path, headers=H, timeout=20)
        ct = r.headers.get("content-type", "")[:30]
        print(f"  {r.status_code} {ct:<28} {path}")
        if r.status_code == 200:
            print(f"      {r.text[:250]}")
    except Exception as e:
        print(f"  ERR {type(e).__name__} {path}")
