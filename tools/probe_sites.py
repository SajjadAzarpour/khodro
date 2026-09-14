"""Probe which Iranian car sites expose parseable model -> price data.

Writes structure samples to build/scrape_probe/ for manual inspection before
committing to selector work in fetch_prices.py.
"""
import json
import os
import re

import requests
from bs4 import BeautifulSoup

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "build", "scrape_probe")
os.makedirs(OUT, exist_ok=True)

FA_DIGITS = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩", "01234567890123456789")


def toman_amounts(text):
    """Pull likely تومان amounts out of an arbitrary snippet."""
    t = text.translate(FA_DIGITS)
    found = []
    for m in re.finditer(r"[\d][\d,٫٬\s]{4,}", t):
        digits = re.sub(r"\D", "", m.group(0))
        if not digits:
            continue
        n = int(digits)
        if 50 <= n <= 50_000_000_000:
            found.append(n)
    return found


def probe(name, url, needles=("قیمت", "تومان", "میلیون")):
    try:
        r = requests.get(url, headers=H, timeout=15)
    except Exception as e:
        print(f"[{name}] ERR {type(e).__name__}: {str(e)[:80]}")
        return None
    html = r.text
    soup = BeautifulSoup(html, "lxml")
    text = soup.get_text(" ", strip=True)

    open(os.path.join(OUT, f"{name}.html"), "w", encoding="utf-8").write(html)

    # Look for embedded JSON blobs; many Iranian sites are SPA/SSR hybrids.
    blobs = []
    for m in re.finditer(r"<script[^>]*type=\"application/(?:ld\+)?json\"[^>]*>(.*?)</script>", html, re.S):
        blobs.append(m.group(1).strip()[:300])
    for m in re.finditer(r"__NEXT_DATA__[^>]*>(.*?)</script>", html, re.S):
        blobs.append("NEXTDATA:" + m.group(1).strip()[:300])
    if not blobs:
        for m in re.finditer(r"window\.__[A-Z_]+__\s*=\s*", html):
            blobs.append(html[m.start():m.start() + 250])

    print(f"\n===== {name} :: {url}")
    print(f"  status={r.status_code} html={len(html)} text={len(text)}")
    at = [w for w in needles if w in text]
    print(f"  price-words present: {at}")
    print(f"  json blobs: {len(blobs)}")
    for b in blobs[:2]:
        print("   ", b[:220].replace("\n", " "))

    # Table rows often carry the model/price pairs we want.
    tables = soup.find_all("table")
    print(f"  tables: {len(tables)}")
    for ti, tb in enumerate(tables[:2]):
        rows = tb.find_all("tr")
        print(f"   table[{ti}] rows={len(rows)}")
        for tr in rows[:4]:
            cells = [c.get_text(" ", strip=True)[:28] for c in tr.find_all(["td", "th"])]
            print(f"     {cells}")

    amounts = toman_amounts(text)
    print(f"  numeric amounts found: {len(amounts)} sample={sorted(set(amounts))[:8]}")
    return True


if __name__ == "__main__":
    targets = [
        ("bama-list", "https://bama.ir/car"),
        ("karnameh", "https://karnameh.com/car-price"),
        ("carir", "https://car.ir/prices"),
        ("hamrah", "https://www.hamrah-mechanic.com/mag/"),
        ("khodrobank", "https://www.khodrobank.com/"),
        ("pedal", "https://www.pedal.ir/"),
        ("iranecar", "https://iranecar.com/"),
        ("asrekhodro", "https://asrekhodro.com/"),
    ]
    for n, u in targets:
        probe(n, u)
