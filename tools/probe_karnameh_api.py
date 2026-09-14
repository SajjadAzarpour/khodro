"""Grep the karnameh JS bundles for the API base and the getSearchCar path."""
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

r = requests.get("https://www.karnameh.com/car-price", headers=H, timeout=30)
scripts = re.findall(r'src="(/_next/static/[^"]+\.js)"', r.text)
print(f"scanning {len(scripts)} bundles for API bases...\n")

bases = set()
paths = set()
for i, s in enumerate(scripts):
    url = "https://www.karnameh.com" + s
    try:
        js = requests.get(url, headers=H, timeout=25).text
    except Exception:
        continue
    for m in re.finditer(r'https?://[a-zA-Z0-9._\-]+(?:/[a-zA-Z0-9._\-/]*)?', js):
        u = m.group(0)
        if "karnameh" in u or "clutch" in u:
            bases.add(u[:100])
    for m in re.finditer(r'["\'`]([a-zA-Z0-9._\-/]*(?:search|price|car)[a-zA-Z0-9._\-/]*)["\'`]', js):
        p = m.group(1)
        if "/" in p and len(p) > 6 and " " not in p:
            paths.add(p)
    if i % 10 == 0:
        print(f"  ...{i}/{len(scripts)}")

print(f"\n=== hosts/urls ({len(bases)}) ===")
for b in sorted(bases)[:30]:
    print(f"   {b}")

print(f"\n=== path-like strings mentioning search/price/car ({len(paths)}) ===")
for p in sorted(paths)[:60]:
    print(f"   {p}")
