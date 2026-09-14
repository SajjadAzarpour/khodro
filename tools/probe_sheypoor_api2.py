#!/usr/bin/env python3
"""Try exact sheypoor API endpoints found in flight data."""
import urllib.request
import ssl
import json

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def fetch(url, headers=None):
    req = urllib.request.Request(url, headers=headers or {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'application/json',
        'Accept-Language': 'fa-IR,fa;q=0.9',
        'Referer': 'https://www.sheypoor.com/',
    })
    try:
        with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
            return resp.status, resp.read().decode('utf-8', errors='ignore')
    except Exception as e:
        return None, str(e)

# Try the exact endpoints found in flight data
urls = [
    "https://www.sheypoor.com/api/v10.0.0/categories/compact",
    "https://www.sheypoor.com/api/v10.0.0/search/filters/car",
    "https://www.sheypoor.com/api/v10.0.0",
    "https://www.sheypoor.com/api/v10.0.0/search/listings?category=car&page=1",
    "https://www.sheypoor.com/api/v10.0.0/listings/search?q=پژو%20206",
]

for url in urls:
    status, body = fetch(url)
    print(f"{url}")
    print(f"  Status: {status}, Length: {len(body)}")
    if status == 200:
        try:
            data = json.loads(body)
            print(f"  JSON keys: {list(data.keys())[:15]}")
        except:
            print(f"  Preview: {body[:300]}")
    print()
