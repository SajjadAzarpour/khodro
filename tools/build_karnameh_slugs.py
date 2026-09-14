"""Build a slug map from karnameh's own index instead of guessing slugs.

/car-price lists 71 brand links. Visiting each brand page's children gives the
model-level slugs. This builds the mapping once; the Dart side then needs only
a lookup, no guessing.
"""
import json
import re
import time

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}


def next_data(url):
    r = requests.get(url, headers=H, timeout=30, allow_redirects=True)
    if r.status_code != 200 or "/404" in r.url:
        return None
    m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
    return json.loads(m.group(1)) if m else None


def slugs_on(url):
    """Every /car-price/<slug> link on a page."""
    r = requests.get(url, headers=H, timeout=30, allow_redirects=True)
    if r.status_code != 200:
        return []
    links = set(re.findall(r'href="(/car-price/[^"?#]+)"', r.text))
    out = []
    for l in links:
        parts = [p for p in l.split("/") if p]
        if len(parts) == 2 and parts[0] == "car-price":
            out.append(parts[1])
    return sorted(out)


print("=== top-level brand index ===")
top = slugs_on("https://www.karnameh.com/car-price")
print(f"  {len(top)} entries: {top[:12]} ...")

# Sample a few brand pages to learn the child-slug convention
print("\n=== children of sample brand pages ===")
all_slugs = {}
for brand in ["Peugeot", "IranKhodro", "Saipa", "Kia", "Hyundai", "Chery", "Toyota"]:
    kids = slugs_on(f"https://www.karnameh.com/car-price/{brand}")
    kids = [k for k in kids if k != brand]
    all_slugs[brand] = kids
    print(f"  {brand:<12} -> {len(kids):<3} {kids[:8]}")
    time.sleep(1)

print("\n=== probing a sample child slug for a price ===")
for brand, kids in all_slugs.items():
    for k in kids[:3]:
        url = f"https://www.karnameh.com/car-price/{k}"
        d = next_data(url)
        if not d:
            continue
        qs = d.get("props", {}).get("pageProps", {}).get("dehydratedState", {}).get("queries", [])
        for q in qs:
            data = q.get("state", {}).get("data")
            if isinstance(data, list) and data and isinstance(data[0], dict) and "average_60_percent_of_price" in data[0]:
                it = data[0]
                print(f"  {brand:<12} {k:<24} {it.get('brand_fa')}  "
                      f"{it.get('average_60_percent_of_price'):,} .. {it.get('average_140_percent_of_price'):,}")
                break
        time.sleep(0.8)
        break

with open("tools/karnameh_slugs.json", "w", encoding="utf-8") as f:
    json.dump(all_slugs, f, ensure_ascii=False, indent=2)
print("\nwrote tools/karnameh_slugs.json")
