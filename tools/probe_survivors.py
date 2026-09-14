"""Inspect the two survivors from pass 2 in detail.

  * bama.ir/car/<slug>  — per-model landing page with 72 تومان-scale numbers
  * karnameh.com/car-price — brand-indexed published price table

Goal: identify the exact selector / JSON path that pairs a model name with a
price, so the Dart parser can be written against something real.
"""
import json
import re
import time

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8",
}

FA = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩", "01234567890123456789")


def show_bama():
    print("=" * 70)
    print("BAMA per-model page")
    print("=" * 70)
    for slug in ["peugeot-207", "tara", "saipa-quick"]:
        url = f"https://bama.ir/car/{slug}"
        r = requests.get(url, headers=H, timeout=30)
        body = r.text.translate(FA)
        print(f"\n--- {url} :: {r.status_code} len={len(body)}")

        # Is there embedded JSON state?
        for pat, name in [
            (r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', "NEXT_DATA"),
            (r'window\.__INITIAL_STATE__\s*=\s*(\{.*?\});?\s*</script>', "INITIAL_STATE"),
        ]:
            m = re.search(pat, body, re.S)
            print(f"    {name}: {'yes len=' + str(len(m.group(1))) if m else 'no'}")

        # Price + name adjacency in raw HTML
        for m in re.finditer(r'([^<>{}"]{0,40}(?:۲۰۷|تارا|کوییک)[^<>{}"]{0,40})', body):
            txt = m.group(1).strip()
            if len(txt) > 6:
                print(f"    name ctx: {txt[:70]}")
                break

        # تومان figures
        hits = []
        for m in re.finditer(r'([\d][\d,٬\s]{7,18})\s*(?:تومان|تومن)', body):
            d = re.sub(r"[^\d]", "", m.group(1))
            if d and 10_000_000 <= int(d) <= 90_000_000_000:
                hits.append(int(d))
        print(f"    تومان figs: {len(hits)} sample={[f'{v:,}' for v in hits[:5]]}")

        # JSON price keys
        keys = set(re.findall(r'"(\w*[Pp]rice\w*)"\s*:', body))
        price_keys = {k for k in keys if "price" in k.lower()}
        print(f"    json price keys: {sorted(price_keys)[:12]}")
        time.sleep(2)


def show_karnameh():
    print("\n" + "=" * 70)
    print("KARNAMEH price table")
    print("=" * 70)
    url = "https://www.karnameh.com/car-price"
    r = requests.get(url, headers=H, timeout=30)
    body = r.text.translate(FA)
    print(f"\n--- {url} :: {r.status_code} len={len(body)}")

    m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', body, re.S)
    print(f"    NEXT_DATA: {'yes len=' + str(len(m.group(1))) if m else 'no'}")

    keys = set(re.findall(r'"(\w*[Pp]rice\w*)"\s*:', body))
    print(f"    json price keys: {sorted({k for k in keys if 'price' in k.lower()})[:12]}")

    # Look for a name/price paired table row
    rows = re.findall(r'<tr[^>]*>(.*?)</tr>', body, re.S)
    print(f"    <tr> rows: {len(rows)}")
    shown = 0
    for row in rows:
        text = re.sub(r"<[^>]*>", "|", row)
        text = re.sub(r"\|+", "|", text).strip()
        if "تومان" in text and len(text) < 300:
            print(f"      ROW: {text[:140]}")
            shown += 1
            if shown >= 5:
                break

    if shown == 0:
        # maybe not a table; look for price card blocks
        cards = re.findall(r'class="[^"]*(?:price|car)[^"]*"[^>]*>(.{0,200}?)</', body, re.S)
        print(f"    price-ish class blocks: {len(cards)}")
        for c in cards[:5]:
            t = re.sub(r"<[^>]*>", " ", c)
            t = re.sub(r"\s+", " ", t).strip()
            if t:
                print(f"      BLK: {t[:120]}")


if __name__ == "__main__":
    show_bama()
    time.sleep(3)
    show_karnameh()
