"""Check which divar endpoints survive repeated on-device-style access.

divar's JSON POST API worked when probed once, but the device will hit it on
every detail open. This checks whether it rate-limits, and whether the public
HTML page (which carries __NEXT_DATA__) is a more durable fallback.
"""
import json
import re
import time

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

MODELS = ["پژو ۲۰۷", "تارا", "شاهین", "کوییک", "دنا"]


def api_post(model):
    r = requests.post(
        "https://api.divar.ir/v8/postlist/w/search",
        headers={**H, "Content-Type": "application/json"},
        json={"city_ids": ["1"], "search_data": {"query": model}},
        timeout=25,
    )
    if r.status_code != 200:
        return r.status_code, 0, 0
    try:
        data = r.json()
    except Exception:
        return r.status_code, 0, 0
    listings = (data.get("seo_details") or {}).get("linked_data") or []
    priced = [x for x in listings if (x.get("offers") or {}).get("price")]
    return r.status_code, len(listings), len(priced)


def html_next(model):
    """divar's public web page embeds its state in __NEXT_DATA__."""
    url = f"https://divar.ir/s/tehran/car?q={requests.utils.quote(model)}"
    r = requests.get(url, headers=H, timeout=30)
    if r.status_code != 200:
        return r.status_code, 0, 0
    m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
    if not m:
        return r.status_code, 0, 0
    try:
        data = json.loads(m.group(1))
    except Exception:
        return r.status_code, 0, 0
    blob = json.dumps(data)
    # count price-shaped tombans in the serialized state
    prices = re.findall(r'"(?:price|amount)"\s*:\s*"?(\d{8,14})', blob)
    return r.status_code, len(blob), len(prices)


print("=== divar JSON POST API ===")
for model in MODELS:
    try:
        code, total, priced = api_post(model)
        print(f"  {model:<12} {code}  listings={total:<4} priced={priced}")
    except Exception as e:
        print(f"  {model:<12} ERR {type(e).__name__} {str(e)[:60]}")
    time.sleep(2)

print("\n=== divar public HTML (__NEXT_DATA__) ===")
for model in MODELS[:3]:
    try:
        code, size, prices = html_next(model)
        print(f"  {model:<12} {code}  nextdata_len={size:<8} price_fields={prices}")
    except Exception as e:
        print(f"  {model:<12} ERR {type(e).__name__} {str(e)[:60]}")
    time.sleep(2)
