"""The car-price-widget page is small (26 KB) and likely JS-driven but may embed data.
Also try the slug format karnameh actually uses on its live site by scraping the
car-price listing page for real detail links.
"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

print("=== real detail links on the car-price page ===")
r = requests.get("https://www.karnameh.com/car-price", headers=H, timeout=30)
links = set(re.findall(r'href="(/car-price/[^"?#]+)"', r.text))
for l in sorted(links)[:40]:
    print(f"   {l}")
print(f"  total: {len(links)}")

print("\n=== widget page content ===")
w = requests.get("https://www.karnameh.com/car-price/car-price-widget", headers=H, timeout=30)
print(f"  status={w.status_code} len={len(w.text)}")
m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', w.text, re.S)
if m:
    data = json.loads(m.group(1))
    qs = data.get("props", {}).get("pageProps", {}).get("dehydratedState", {}).get("queries", [])
    for q in qs:
        qk = str(q.get("queryKey"))[:80]
        d = q.get("state", {}).get("data")
        n = len(d) if isinstance(d, (list, dict)) else "-"
        print(f"    {qk} -> {type(d).__name__}[{n}]")
        if isinstance(d, list) and d and isinstance(d[0], dict):
            print(f"       keys: {list(d[0].keys())[:20]}")
            print(f"       item0: {json.dumps(d[0], ensure_ascii=False)[:400]}")
        elif isinstance(d, dict):
            print(f"       keys: {list(d.keys())[:20]}")
            print(f"       {json.dumps(d, ensure_ascii=False)[:400]}")
else:
    print("  no NEXT_DATA")
