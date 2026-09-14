"""Inspect bama.ir/car/<slug> for per-model price data.

Pass 2 showed 72 تومان-scale numbers on bama.ir/car/peugeot-207, but the
structure is unclear. Find the pairing of model name and price.
"""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

FA = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩", "01234567890123456789")

for slug in ["peugeot-207", "tara", "saipa-quick"]:
    url = f"https://bama.ir/car/{slug}"
    r = requests.get(url, headers=H, timeout=30)
    body = r.text.translate(FA)
    print(f"\n{'='*70}\n{url} :: {r.status_code} len={len(body)}")

    # Find all price-ish JSON fields and their context
    print("  --- price json fields ---")
    for m in re.finditer(r'"(\w*[Pp]rice\w*)"\s*:\s*"?(\d{6,15})"?', body):
        print(f"     {m.group(1)} = {int(m.group(2)):,}")

    # تومان-adjacent text with the model name near it
    print("  --- تومان occurrences with context ---")
    shown = 0
    for m in re.finditer(r'.{90}تومان', body):
        chunk = m.group(0)
        chunk = re.sub(r"<[^>]*>", " ", chunk)
        chunk = re.sub(r"\s+", " ", chunk).strip()
        if len(chunk) > 20:
            print(f"     {chunk[-110:]}")
            shown += 1
            if shown >= 4:
                break

    # Embedded state objects
    for pat, name in [
        (r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', "NEXT_DATA"),
        (r'__INITIAL_STATE__\s*=\s*', "INITIAL_STATE"),
        (r'window\.__NUXT__\s*=\s*', "NUXT"),
        (r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', "LD_JSON"),
    ]:
        hits = re.findall(pat, body, re.S)
        print(f"  {name}: {len(hits)} found")
        if hits and name == "LD_JSON":
            for h in hits[:2]:
                try:
                    ld = json.loads(h)
                    print(f"     ld type={ld.get('@type')} name={str(ld.get('name'))[:60]}")
                    if "offers" in ld:
                        print(f"     offers={json.dumps(ld['offers'], ensure_ascii=False)[:200]}")
                except Exception:
                    pass
