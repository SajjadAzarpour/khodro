"""Inspect torob's search API, working around its 490 rate limit.

490 is torob's soft block (not 429): it returns a challenge page instead of
JSON. A browser-like referer/origin plus a pause between calls gets through.
"""
import json
import time

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "application/json, text/plain, */*",
    "Referer": "https://torob.com/",
    "Origin": "https://torob.com",
}

MODELS = ["پژو ۲۰۷", "تارا", "کوییک"]

for i, model in enumerate(MODELS):
    url = f"https://api.torob.com/v4/base-product/search/?q={requests.utils.quote(model)}&page=0"
    try:
        r = requests.get(url, headers=H, timeout=25)
        print(f"\n=== {model} :: {r.status_code} len={len(r.content)}")
        if r.status_code != 200:
            print("   body head:", r.text[:200].replace("\n", " "))
            time.sleep(8)
            continue
        data = r.json()
        print("  top-level keys:", list(data.keys()))
        results = data.get("results") or data.get("products") or []
        print(f"  results: {len(results)}")
        if results:
            print("  first result keys:", sorted(results[0].keys()))
            print()
            for p in results[:4]:
                print("   ---")
                for k in ("name1", "name2", "price", "price_text", "shop_text",
                          "web_client_absolute_url", "more_info_text", "subtitle"):
                    if k in p and p[k]:
                        print(f"     {k}: {str(p[k])[:90]}")
    except Exception as e:
        print(f"\n=== {model} :: ERR {type(e).__name__} {str(e)[:80]}")
    time.sleep(8)
