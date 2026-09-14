"""Verify car.ir brand price pages and extract model -> price rows."""
import json
import os
import re
import sys

import requests
from bs4 import BeautifulSoup

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}
FA = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩", "01234567890123456789")


def money(text):
    t = text.translate(FA)
    m = re.search(r"([\d][\d,٫٬\s]*)\s*تومان", t)
    if not m:
        return None
    digits = re.sub(r"\D", "", m.group(1))
    return int(digits) if digits else None


def parse(html):
    soup = BeautifulSoup(html, "lxml")
    out = []
    for card in soup.select(".trim-price-list-item"):
        name_el = card.select_one(".trim-cell")
        # The model name is the first text node inside the card body, before the table.
        body = card.select_one(".card-body") or card
        raw = body.get_text(" | ", strip=True)
        table = card.find("table")
        factory = market = None
        if table:
            for tr in table.find_all("tr"):
                cells = [c.get_text(" ", strip=True) for c in tr.find_all(["td", "th"])]
                if len(cells) < 2:
                    continue
                if "کارخانه" in cells[0]:
                    factory = money(cells[1])
                elif "بازار" in cells[0]:
                    market = money(cells[1])
        # name = text before the table
        name = ""
        if table:
            prev = table.find_previous(string=True)
            chunks = []
            node = table
            for s in card.find_all(string=True, recursive=True):
                if s in table.find_all(string=True):
                    break
                chunks.append(str(s).strip())
            name = " ".join(c for c in chunks if c)
        else:
            name = body.get_text(" ", strip=True)[:80]
        out.append({
            "name": re.sub(r"\s+", " ", name).strip(),
            "factory": factory,
            "market": market,
            "raw": raw[:160],
        })
    return out


for slug in ["iran-khodro", "saipa", "bahman", "toyota"]:
    url = f"https://car.ir/prices/{slug}"
    try:
        r = requests.get(url, headers=H, timeout=20)
    except Exception as e:
        print(slug, "ERR", e)
        continue
    rows = parse(r.text)
    print(f"\n=== {slug} status={r.status_code} rows={len(rows)}")
    for row in rows[:8]:
        print(f"   {row['name'][:52]:<54} factory={row['factory']} market={row['market']}")
