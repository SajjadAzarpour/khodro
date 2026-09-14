"""karnameh.com/car-price/used-car -- classifies listings, likely per-model."""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "text/html,application/json;q=0.9,*/*;q=0.8",
}

MODELS = ["pژو ۲۰۷", "پژو ۲۰۷", "تارا"]

print("=== karnameh used-car ===")
r = requests.get("https://www.karnameh.com/car-price/used-car", headers=H, timeout=30)
print(f"  status={r.status_code} len={len(r.text)}")
m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
if m:
    data = json.loads(m.group(1))
    qs = data.get("props", {}).get("pageProps", {}).get("dehydratedState", {}).get("queries", [])
    for q in qs:
        qk = str(q.get("queryKey"))[:95]
        d = q.get("state", {}).get("data")
        n = len(d) if isinstance(d, (list, dict)) else "-"
        print(f"  {qk} -> {type(d).__name__}[{n}]")
        if isinstance(d, list) and d and isinstance(d[0], dict):
            print(f"     keys: {list(d[0].keys())[:22]}")
            print(f"     item0: {json.dumps(d[0], ensure_ascii=False)[:500]}")
        elif isinstance(d, dict):
            print(f"     keys: {list(d.keys())[:22]}")
            print(f"     {json.dumps(d, ensure_ascii=False)[:500]}")

print("\n=== does a model page exist under the tree? try common real slugs ===")
for slug in ["207", "peugeot-207", "tara", "iran-khodro-tara", "quick", "shahin"]:
    for pattern in [f"https://www.karnameh.com/car-price/{slug}"]:
        try:
            rr = requests.get(pattern, headers=H, timeout=20, allow_redirects=True)
            ok = "/404" not in rr.url and rr.status_code == 200
            has_price = "percent_of_price" in rr.text
            print(f"  {slug:<20} {rr.status_code} {'OK ' if ok else '404'} "
                  f"pricefields={has_price} len={len(rr.text)}")
        except Exception as e:
            print(f"  {slug:<20} ERR {type(e).__name__}")
