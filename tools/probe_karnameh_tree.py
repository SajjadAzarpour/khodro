"""Follow karnameh's model tree to a leaf and find the price payload.

getSearchCar on /car-price/<Brand> returns one brand node. Drilling into a
child slug should return the models, and a leaf should carry the price.
"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}


def queries(url):
    r = requests.get(url, headers=H, timeout=30)
    m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
    if not m:
        return r.status_code, None, r.text
    data = json.loads(m.group(1))
    return r.status_code, data, r.text


def show(url, label):
    code, data, html = queries(url)
    print(f"\n=== {label}\n    {url}\n    {code}")
    if data is None:
        print("    no NEXT_DATA")
        return []
    qs = data.get("props", {}).get("pageProps", {}).get("dehydratedState", {}).get("queries", [])
    kids = []
    for q in qs:
        qk = str(q.get("queryKey"))[:90]
        d = q.get("state", {}).get("data")
        n = len(d) if isinstance(d, (list, dict)) else "-"
        print(f"    {qk} -> {type(d).__name__}[{n}]")
        if isinstance(d, list):
            for it in d[:6]:
                if isinstance(it, dict):
                    print(f"       slug={it.get('slug')!r} fa_model={it.get('fa_model')!r} "
                          f"full_title={it.get('full_title')!r} last={it.get('is_last_level')}")
                    for k in it:
                        if "price" in k.lower() and it[k] is not None:
                            print(f"       PRICE {k} = {it[k]}")
                    if it.get("slug") and it.get("is_last_level") is False:
                        kids.append(it["slug"])
    # raw price search
    prices = re.findall(r'"(average_\d+_percent_of_price|price|base_price)"\s*:\s*(\d{8,14})', html)
    if prices:
        print(f"    raw price fields: {prices[:6]}")
    return kids


kids = show("https://www.karnameh.com/car-price/Peugeot", "brand: Peugeot")
print(f"\nkids: {kids[:5]}")

for slug in kids[:2]:
    more = show(f"https://www.karnameh.com/car-price/{slug}", f"child: {slug}")
    print(f"    grandchildren: {more[:5]}")
