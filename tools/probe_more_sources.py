#!/usr/bin/env python3
"""Probe additional Iranian car sites for scrapable price data."""
import urllib.request
import urllib.error
import ssl
import json
import re
import sys

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def fetch(url, headers=None, data=None, timeout=15):
    req = urllib.request.Request(url, data=data, headers=headers or {})
    try:
        with urllib.request.urlopen(req, context=ctx, timeout=timeout) as resp:
            return resp.status, resp.read().decode('utf-8', errors='ignore')
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode('utf-8', errors='ignore')
    except Exception as e:
        return None, str(e)

def has_price(text):
    # Look for numbers that look like car prices (millions, billions)
    return bool(re.search(r'\d{7,11}', text))

def has_schema_org(text):
    return '"@type"' in text and ('Product' in text or 'Car' in text or 'Vehicle' in text)

def has_json_ld(text):
    return 'application/ld+json' in text

CANDIDATES = [
    # name, url, notes
    ("sheypoor-cars", "https://www.sheypoor.com/%D8%AE%D9%88%D8%AF%D8%B1%D9%88", "General classifieds - car category"),
    ("sheypoor-api", "https://www.sheypoor.com/api/v7/search?category=vehicles", "Possible API"),
    ("khodrobank", "https://khodrobank.com/Car", "Car price database"),
    ("mashinbank", "https://mashinbank.com/carprice", "Car marketplace"),
    ("carbuy", "https://carbuy.ir/car-price", "Car prices"),
    ("mashin3", "https://mashin3.com/car-price", "Car prices"),
    ("docharkh", "https://docharkh.com/قیمت-خودرو", "Car prices"),
    ("rahnama", "https://www.rahnama.com/car", "Classifieds"),
    ("اینیوم", "https://inium.ir/car-price", "Aggregator"),
    ("bartarinha-cars", "https://www.bartarinha.ir/fa/news/5/%D9%82%DB%8C%D9%85%D8%AA-%D8%AE%D9%88%D8%AF%D8%B1%D9%88", "News/price list"),
    ("zoomit-cars", "https://www.zoomit.ir/car-price/", "Tech site car prices"),
    ("mashinbazar", "https://mashinbazar.com/price-list", "Car price list"),
    ("khodrobank-detail", "https://khodrobank.com/Car/QuickView/214/peugeot-206-type2", "Specific car page"),
]

HEADERS = {
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'fa-IR,fa;q=0.9,en;q=0.8',
}

print(f"{'Site':<25} {'Status':<8} {'Length':>8} {'Prices?':>7} {'Schema?':>7} {'JSON-LD?':>8} {'Notes'}")
print("-" * 100)

for name, url, notes in CANDIDATES:
    status, body = fetch(url, HEADERS)
    if status is None:
        print(f"{name:<25} {'ERR':<8} {'0':>8} {'-':>7} {'-':>7} {'-':>8} {body[:60]}")
        continue
    prices = has_price(body)
    schema = has_schema_org(body)
    jsonld = has_json_ld(body)
    length = len(body)
    print(f"{name:<25} {status:<8} {length:>8} {'YES' if prices else 'no':>7} {'YES' if schema else 'no':>7} {'YES' if jsonld else 'no':>8} {notes}")

    # Quick extra: check if body has specific patterns
    if 'sheypoor' in name and status == 200:
        # Look for initial state / API data
        if '__INITIAL_STATE__' in body or 'window.__data' in body:
            print(f"  -> Found JS state payload!")
        if 'application/json' in body[:1000]:
            print(f"  -> JSON in early body")

    if 'khodrobank' in name and status == 200:
        # Check for price table patterns
        if 'قیمت' in body and 'تومان' in body:
            print(f"  -> Contains Persian price text")

print("\n--- Probing done ---")
