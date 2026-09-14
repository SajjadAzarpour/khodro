#!/usr/bin/env python3
"""Probe zoomit and bartarinha for car price pages."""
import urllib.request
import ssl
import re

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def fetch(url):
    req = urllib.request.Request(url, headers={
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    })
    try:
        with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
            return resp.status, resp.read().decode('utf-8', errors='ignore')
    except Exception as e:
        return None, str(e)

# Zoomit - try different paths
zoomit_urls = [
    "https://www.zoomit.ir/car-price/",
    "https://www.zoomit.ir/car/",
    "https://www.zoomit.ir/tag/car-price/",
    "https://www.zoomit.ir/price-car/",
]

print("=== ZOOMIT ===")
for url in zoomit_urls:
    status, body = fetch(url)
    print(f"{url}: status={status}, len={len(body)}")
    if status == 200:
        has_price = 'قیمت' in body and 'تومان' in body
        has_table = '<table' in body
        print(f"  prices={has_price}, table={has_table}")
        # Look for car model links
        links = re.findall(r'href="([^"]+(?:peugeot|iran-khodro|saipa)[^"]*)"', body, re.I)
        if links:
            print(f"  car links: {links[:5]}")

# Bartarinha - try different paths  
print("\n=== BARTARINHA ===")
bart_urls = [
    "https://www.bartarinha.ir/fa/news/5/%D9%82%DB%8C%D9%85%D8%AA-%D8%AE%D9%88%D8%AF%D8%B1%D9%88",
    "https://www.bartarinha.ir/fa/tag/1/%D9%82%DB%8C%D9%85%D8%AA-%D8%AE%D9%88%D8%AF%D8%B1%D9%88",
    "https://www.bartarinha.ir/fa/list/10/%D9%82%DB%8C%D9%85%D8%AA-%D8%AE%D9%88%D8%AF%D8%B1%D9%88",
    "https://www.bartarinha.ir/car-price",
]

for url in bart_urls:
    status, body = fetch(url)
    print(f"{url[:70]}: status={status}, len={len(body)}")
    if status == 200:
        has_price = 'قیمت' in body and 'تومان' in body
        has_table = '<table' in body
        print(f"  prices={has_price}, table={has_table}")

# Check if there are other known aggregators
print("\n=== OTHER CANDIDATES ===")
others = [
    ("hamshahrii", "https://www.hamshahrii.ir/"),
    ("7gardoon", "https://www.7gardoon.com/"),
    ("njob", "https://njob.ir/"),
    ("karlancer", "https://karlancer.com/"),
    ("tejaratnews-cars", "https://www.tejaratnews.com/%D8%A8%D8%AE%D8%B4-%D8%AE%D9%88%D8%AF%D8%B1%D9%88"),
    ("eghtesadnews-cars", "https://www.eghtesadnews.com/%D8%A8%D8%AE%D8%B4-%D8%AE%D9%88%D8%AF%D8%B1%D9%88"),
    ("khabaronline-cars", "https://www.khabaronline.ir/news/tag/%D9%82%DB%8C%D9%85%D8%AA+%D8%AE%D9%88%D8%AF%D8%B1%D9%88"),
    ("mashreghnews-cars", "https://www.mashreghnews.ir/news/tag/%D9%82%DB%8C%D9%85%D8%AA%20%D8%AE%D9%88%D8%AF%D8%B1%D9%88"),
    ("asriran-cars", "https://www.asriran.com/fa/news/tag/%D9%82%DB%8C%D9%85%D8%AA%20%D8%AE%D9%88%D8%AF%D8%B1%D9%88"),
    ("tabnak-cars", "https://www.tabnak.ir/fa/news/tag/%D9%82%DB%8C%D9%85%D8%AA%20%D8%AE%D9%88%D8%AF%D8%B1%D9%88"),
]

for name, url in others:
    status, body = fetch(url)
    print(f"{name:<25} status={status}, len={len(body) if isinstance(body, str) else 0}")
