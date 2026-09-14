"""Test additional karnameh slugs beyond the /car-price index.

Tara and Shahin were confirmed working by direct URL earlier but are not
linked from the index, so the flat-list build missed them. This probes a
wider set of model-slug candidates.
"""
import re
import time

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

CANDIDATES = [
    "Tara", "Shahin", "Fidelity", "Arian", "Pars-Khodro", "Kermanmotor",
    "Saipa", "IranKhodro", "Bahman", "ModiranKhodro", "Ceres", "Skywell",
    "Fownix", "Aion", "Nami", "Kara", "Nardis", "Shahtaaz", "Afshan",
    "Tigard", "Xtrim", "Rira", "Sahand", "Arash", "Sina", "Pegout",
]

for slug in CANDIDATES:
    try:
        r = requests.get(f"https://www.karnameh.com/car-price/{slug}", headers=H,
                         timeout=20, allow_redirects=True)
        if r.status_code != 200 or "/404" in r.url:
            print(f"{slug:<16} --")
            continue
        lo = re.search(r'"average_60_percent_of_price"\s*:\s*(\d+)', r.text)
        fa = re.search(r'"brand_fa"\s*:\s*"([^"]+)"', r.text)
        cnt = re.search(r'"count"\s*:\s*(\d+)', r.text)
        if lo:
            fa_s = fa.group(1) if fa else "?"
            cnt_s = cnt.group(1) if cnt else "?"
            print(f"{slug:<16} OK  fa={fa_s:<14} count={cnt_s:<4} lo={int(lo.group(1)):,}")
        else:
            print(f"{slug:<16} page-no-price")
    except Exception as e:
        print(f"{slug:<16} ERR {type(e).__name__}")
    time.sleep(0.6)
