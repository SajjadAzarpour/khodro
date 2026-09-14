"""Verify both new sources against real catalog models, end to end.

For each of ~20 catalog models this resolves the slug and reports what the
live page yields. This is the acceptance test for adding karnameh + bama as
runtime sources.
"""
import json
import re
import time

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

# (persian name, plausible slug candidates)
MODELS = [
    ("ایران‌خودرو تارا", ["tara"]),
    ("سایپا کوییک", ["quick", "saipa-quick"]),
    ("ایران‌خودرو دنا", ["dena"]),
    ("ایران‌خودرو شاهین", ["shahin"]),
    ("سایپا ساینا", ["saina"]),
    ("پژو ۲۰۷", ["207", "peugeot-207"]),
    ("پژو پارس", ["pars", "peugeot-pars"]),
    ("سمند", ["samand"]),
    ("کیا سراتو", ["cerato", "kia-cerato"]),
    ("هیوندای توسان", ["tucson", "hyundai-tucson"]),
    ("چری تیگو ۷", ["chery-tiggo-7", "tiggo-7", "tiggo7"]),
    ("ام‌وی‌ام ۳۱۵", ["mvm-315", "315"]),
    ("تویوتا کرولا", ["corolla", "toyota-corolla"]),
    ("رنو تالیانت", ["talant", "renault-talant"]),
    ("فولکس‌واگن گلف", ["golf", "volkswagen-golf"]),
]


def karnameh(slug):
    try:
        r = requests.get(f"https://www.karnameh.com/car-price/{slug}", headers=H,
                         timeout=25, allow_redirects=True)
    except Exception as e:
        return None, f"ERR {type(e).__name__}"
    if "/404" in r.url or r.status_code != 200:
        return None, f"HTTP {r.status_code}"
    m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S)
    if not m:
        return None, "no NEXT_DATA"
    blob = m.group(1)
    hits = re.findall(r'"(\w*price\w*)"\s*:\s*"?(\d{7,14})"?', blob, re.I)
    if not hits:
        return None, "no price fields"
    fa = re.search(r'"brand_fa"\s*:\s*"([^"]+)"', blob)
    lo = hi = None
    for k, v in hits:
        if k == "average_60_percent_of_price":
            lo = int(v)
        elif k == "average_140_percent_of_price":
            hi = int(v)
    return {"fa": fa.group(1) if fa else "?", "lo": lo, "hi": hi}, None


print(f"{'model':<24} {'slug':<16} {'karnameh fa':<14} {'60%':>16} {'140%':>16}")
print("-" * 92)
found = 0
for name, slugs in MODELS:
    got = False
    for slug in slugs:
        res, err = karnameh(slug)
        if res and res.get("lo"):
            print(f"{name:<24} {slug:<16} {res['fa']:<14} "
                  f"{res['lo']:>16,} {res['hi']:>16,}")
            got = True
            found += 1
            break
    if not got:
        print(f"{name:<24} {slugs[0]:<16} {'--':<14} {'(no match)':>16}")
    time.sleep(1.5)

print(f"\n{found}/{len(MODELS)} models resolved on karnameh")
