"""Check karnameh for per-model price data and its underlying api endpoint."""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "application/json, text/html;q=0.9,*/*;q=0.8",
}

print("=== brand page: does it carry models? ===")
for slug in ["iran-khodro", "saipa", "peugeot"]:
    for url in [
        f"https://www.karnameh.com/car-price/{slug}",
        f"https://www.karnameh.com/car-price?brand={slug}",
    ]:
        try:
            r = requests.get(url, headers=H, timeout=25)
            m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
            if not m:
                print(f"  {url} :: {r.status_code} no NEXT_DATA")
                continue
            data = json.loads(m.group(1))
            queries = data["props"]["pageProps"]["dehydratedState"]["queries"]
            print(f"\n  {url} :: {r.status_code}")
            for q in queries:
                d = q.get("state", {}).get("data")
                qk = str(q.get("queryKey"))[:70]
                if isinstance(d, list):
                    print(f"    {qk} -> list[{len(d)}]")
                    if d and isinstance(d[0], dict):
                        print(f"       keys: {list(d[0].keys())[:18]}")
                        print(f"       item0: {json.dumps(d[0], ensure_ascii=False)[:250]}")
                elif isinstance(d, dict):
                    print(f"    {qk} -> dict {list(d.keys())[:12]}")
            break
        except Exception as e:
            print(f"  {url} :: ERR {type(e).__name__} {str(e)[:50]}")

print("\n\n=== try the api host directly ===")
for path in [
    "https://api.karnameh.com/clutch/api/v1/zero-price-list/",
    "https://www.karnameh.com/clutch/api/v1/zero-price-list/",
]:
    try:
        r = requests.get(path, headers=H, timeout=25)
        print(f"  {path} :: {r.status_code} len={len(r.content)} ct={r.headers.get('content-type','')[:30]}")
        print(f"    head: {r.text[:200]}")
    except Exception as e:
        print(f"  {path} :: ERR {type(e).__name__}")
