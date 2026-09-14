"""Karnameh /car-price/details/<slug> is likely the per-model page.

Also test /car-price/car-price-widget, which sounds like a lightweight JSON
endpoint — ideal for a mobile crawler.
"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "application/json, text/html;q=0.9,*/*;q=0.8",
}

SLUGS = ["peugeot-207", "tara", "saipa-quick", "shahin", "207"]


def dump(url):
    try:
        r = requests.get(url, headers=H, timeout=25, allow_redirects=True)
    except Exception as e:
        print(f"\n  {url}\n    ERR {type(e).__name__} {str(e)[:60]}")
        return
    print(f"\n  {url}\n    {r.status_code} len={len(r.text)} final={r.url}")
    m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
    if not m:
        return
    data = json.loads(m.group(1))
    queries = data.get("props", {}).get("pageProps", {}).get("dehydratedState", {}).get("queries", [])
    for q in queries:
        qk = str(q.get("queryKey"))[:90]
        d = q.get("state", {}).get("data")
        n = len(d) if isinstance(d, (list, dict)) else "-"
        print(f"      {qk} -> {type(d).__name__}[{n}]")
        if isinstance(d, list) and d and isinstance(d[0], dict):
            print(f"         keys: {list(d[0].keys())[:18]}")
            print(f"         item0: {json.dumps(d[0], ensure_ascii=False)[:320]}")
        elif isinstance(d, dict):
            print(f"         keys: {list(d.keys())[:18]}")
            print(f"         vals: {json.dumps(d, ensure_ascii=False)[:320]}")


print("=== /car-price/details/<slug> ===")
for s in SLUGS:
    dump(f"https://www.karnameh.com/car-price/details/{s}")

print("\n\n=== widget / json endpoints ===")
for url in [
    "https://www.karnameh.com/car-price-widget",
    "https://www.karnameh.com/car-price-widget/",
    "https://www.karnameh.com/car-price/car-price-widget",
]:
    try:
        r = requests.get(url, headers=H, timeout=20)
        print(f"  {r.status_code} ct={r.headers.get('content-type','')[:28]:<28} {url} len={len(r.text)}")
        if r.status_code == 200 and "json" in r.headers.get("content-type", ""):
            print(f"      {r.text[:250]}")
    except Exception as e:
        print(f"  ERR {type(e).__name__} {url}")
