"""Karnameh /car-price/<Brand> is the real brand page. Check if its
__NEXT_DATA__ hydrates per-model price rows (not just the brand rollup).
"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

for brand in ["Peugeot", "Saina", "Saipa", "IranKhodro"]:
    url = f"https://www.karnameh.com/car-price/{brand}"
    try:
        r = requests.get(url, headers=H, timeout=30)
    except Exception as e:
        print(f"\n{brand}: ERR {type(e).__name__}")
        continue

    m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
    print(f"\n=== {brand} :: {r.status_code} len={len(r.text)} nextdata={'yes' if m else 'no'}")
    if not m:
        continue

    data = json.loads(m.group(1))
    qs = data.get("props", {}).get("pageProps", {}).get("dehydratedState", {}).get("queries", [])
    for q in qs:
        qk = str(q.get("queryKey"))[:95]
        d = q.get("state", {}).get("data")
        n = len(d) if isinstance(d, (list, dict)) else "-"
        print(f"  {qk}")
        print(f"     -> {type(d).__name__}[{n}]")
        if isinstance(d, list) and d and isinstance(d[0], dict):
            print(f"     item0 keys: {list(d[0].keys())[:20]}")
            print(f"     item0: {json.dumps(d[0], ensure_ascii=False)[:450]}")

    # Any price-bearing links on the page?
    links = set(re.findall(r'href="(/car-price/[^"?#]+)"', r.text))
    deeper = [l for l in links if l.count("/") > 2]
    print(f"  deeper links: {len(deeper)} sample={deeper[:6]}")
