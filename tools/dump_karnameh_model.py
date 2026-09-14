"""karnameh /car-price/<model-slug> is the per-model page (140 KB, carries prices).
Dump exactly what it gives so a Dart parser can be written against it.
"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

for slug in ["tara", "quick", "shahin", "dena"]:
    url = f"https://www.karnameh.com/car-price/{slug}"
    try:
        r = requests.get(url, headers=H, timeout=30, allow_redirects=True)
    except Exception as e:
        print(f"\n{slug}: ERR {type(e).__name__}")
        continue

    m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
    print(f"\n{'='*68}\n{slug} :: {r.status_code} len={len(r.text)} nextdata={'yes' if m else 'no'}")
    if not m:
        continue

    data = json.loads(m.group(1))
    qs = data.get("props", {}).get("pageProps", {}).get("dehydratedState", {}).get("queries", [])
    for q in qs:
        qk = str(q.get("queryKey"))[:95]
        d = q.get("state", {}).get("data")
        n = len(d) if isinstance(d, (list, dict)) else "-"
        print(f"  {qk} -> {type(d).__name__}[{n}]")
        if isinstance(d, list):
            for it in d[:5]:
                if isinstance(it, dict):
                    payload = {k: v for k, v in it.items()
                               if not isinstance(v, (dict, list)) or "price" in k.lower()}
                    print(f"     {json.dumps(payload, ensure_ascii=False)[:400]}")
        elif isinstance(d, dict):
            print(f"     keys: {list(d.keys())[:25]}")
            print(f"     {json.dumps(d, ensure_ascii=False)[:600]}")

    # All price-named fields anywhere, with values
    print("  --- all *price* numeric fields in nextdata ---")
    blob = m.group(1)
    hits = re.findall(r'"(\w*price\w*)"\s*:\s*"?(\d{7,14})"?', blob, re.I)
    print(f"     count={len(hits)}")
    for k, v in hits[:10]:
        print(f"     {k} = {int(v):,}")
