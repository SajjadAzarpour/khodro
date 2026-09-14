#!/usr/bin/env python3
"""Probe the 6 remaining sites from user's list."""
import urllib.request
import ssl
import re

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def fetch(url, timeout=15):
    req = urllib.request.Request(url, headers={
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'fa-IR,fa;q=0.9',
    })
    try:
        with urllib.request.urlopen(req, context=ctx, timeout=timeout) as resp:
            return resp.status, resp.read().decode('utf-8', errors='ignore')
    except Exception as e:
        return None, str(e)

def summarize(name, url, status, body):
    if status is None:
        print(f"{name:<20} ERR  {body[:60]}")
        return
    has_price = 'قیمت' in body and ('تومان' in body or 'ریال' in body)
    has_json_ld = 'application/ld+json' in body
    has_schema = '"@type"' in body and ('Product' in body or 'Car' in body or 'Vehicle' in body)
    has_table = '<table' in body
    has_api = 'api' in body[:5000].lower()
    # Check for next.js data
    has_next = '__NEXT_DATA__' in body or 'self.__next_f' in body
    # Check for price numbers in millions/billions
    prices = len(re.findall(r'[\d۰-۹]{7,11}', body))
    print(f"{name:<20} {status:<4} len={len(body):>8} prices_text={has_price} schema={has_schema} jsonld={has_json_ld} table={has_table} nextjs={has_next} api={has_api} num_prices={prices}")

print("=" * 110)
print(f"{'Site':<20} {'St':<4} {'Length':>8} {'Price?':>6} {'Schema':>6} {'JSONLD':>6} {'Table':>5} {'NextJS':>6} {'API?':>4} {'#Prices'}")
print("-" * 110)

# Various URL patterns to try for each site
CANDIDATES = [
    # همراه مکانیک
    ("hamrah-mechanic", "https://hamrah-mechanic.com/car-price"),
    ("hamrah-mechanic2", "https://hamrah-mechanic.com/%D9%82%DB%8C%D9%85%D8%AA-%D8%AE%D9%88%D8%AF%D8%B1%D9%88"),
    ("hamrah-mechanic3", "https://www.hamrah-mechanic.com/car"),
    ("hamrah-mechanic4", "https://hamrah-mechanic.com/"),
    # خودرو۴۵
    ("khodro45", "https://khodro45.com/"),
    ("khodro45-price", "https://khodro45.com/car-price"),
    ("khodro45-cars", "https://khodro45.com/cars"),
    # آیتول
    ("itool", "https://itool.ir/"),
    ("itool-car", "https://itool.ir/car"),
    ("itool-price", "https://itool.ir/car-price"),
    # دورهاتو
    ("dorhatto", "https://dorhatto.ir/"),
    ("dorhatto-car", "https://dorhatto.ir/car"),
    ("dorhatto-price", "https://dorhatto.ir/price"),
    # خودروشاپ
    ("khodroshop", "https://khodroshop.ir/"),
    ("khodroshop-car", "https://khodroshop.ir/car"),
    # مبین خودرو
    ("mobinkhodro", "https://mobinkhodro.com/"),
    ("mobinkhodro-car", "https://mobinkhodro.com/car"),
    ("mobinkhodro-price", "https://mobinkhodro.com/price"),
]

for name, url in CANDIDATES:
    status, body = fetch(url)
    summarize(name, url, status, body)
