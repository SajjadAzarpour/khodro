"""Find per-model search endpoints on divar and bama for runtime queries."""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

MODEL = "پژو ۲۰۷"


def probe_divar():
    """divar has a public JSON search API used by its own web app."""
    print("=== divar ===")
    urls = [
        ("web-search-json", f"https://api.divar.ir/v8/web-search/tehran/car?q={requests.utils.quote(MODEL)}"),
        ("post-search", f"https://api.divar.ir/v8/postlist/w/search"),
    ]
    for name, url in urls:
        try:
            if url.endswith("/search"):
                r = requests.post(
                    url,
                    headers={**H, "Content-Type": "application/json"},
                    json={"city_ids": ["1"], "search_data": {"query": MODEL}},
                    timeout=15,
                )
            else:
                r = requests.get(url, headers=H, timeout=15)
            print(f"  {name}: {r.status_code} len={len(r.content)} ct={r.headers.get('content-type','')[:40]}")
            print("   ", r.text[:300].replace("\n", " "))
        except Exception as e:
            print(f"  {name}: ERR {type(e).__name__} {str(e)[:60]}")


def probe_bama():
    """bama exposes search results in embedded JSON on /search?q=."""
    print("\n=== bama ===")
    urls = [
        ("search-q", f"https://bama.ir/search?q={requests.utils.quote(MODEL)}"),
        ("car-search", f"https://bama.ir/car/search?q={requests.utils.quote(MODEL)}"),
        ("api", f"https://bama.ir/api/search?q={requests.utils.quote(MODEL)}"),
    ]
    for name, url in urls:
        try:
            r = requests.get(url, headers=H, timeout=15)
            print(f"  {name}: {r.status_code} len={len(r.content)} ct={r.headers.get('content-type','')[:40]}")
            body = r.text
            # look for price-bearing json
            hits = re.findall(r'"(?:price|amount|basePrice|priceValue)"\s*:\s*"?(\d{6,13})', body)
            print(f"    price-like numbers: {len(hits)} sample={hits[:5]}")
            titles = re.findall(r'"title"\s*:\s*"([^"]{4,70})"', body)
            print(f"    titles: {len(titles)} sample={titles[:3]}")
        except Exception as e:
            print(f"  {name}: ERR {type(e).__name__} {str(e)[:60]}")


def probe_carir_search():
    """car.ir may expose a search that can be queried per model name."""
    print("\n=== car.ir search ===")
    for name, url in [
        ("prices-search", f"https://car.ir/prices?q={requests.utils.quote('پژو')}"),
        ("api-prices", "https://car.ir/api/prices"),
    ]:
        try:
            r = requests.get(url, headers=H, timeout=15)
            print(f"  {name}: {r.status_code} len={len(r.content)}")
            hits = re.findall(r"([\d,]{9,})\s*تومان", r.text)
            print(f"    تومان amounts: {len(hits)} sample={hits[:4]}")
        except Exception as e:
            print(f"  {name}: ERR {type(e).__name__}")


if __name__ == "__main__":
    probe_divar()
    probe_bama()
    probe_carir_search()
