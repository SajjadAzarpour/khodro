#!/usr/bin/env python3
"""Extract and call sheypoor API from Next.js flight data."""
import urllib.request
import ssl
import re
import json

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def fetch(url, headers=None):
    req = urllib.request.Request(url, headers=headers or {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'fa-IR,fa;q=0.9',
    })
    try:
        with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
            return resp.status, resp.read().decode('utf-8', errors='ignore')
    except Exception as e:
        return None, str(e)

# Fetch the page
status, body = fetch("https://www.sheypoor.com/%D8%AE%D9%88%D8%AF%D8%B1%D9%88")

# Look for API URLs in the flight data
api_urls = re.findall(r'https://www\.sheypoor\.com/api/[^"\s\\]+', body)
print(f"Found {len(api_urls)} API URLs")
for url in set(api_urls):
    print(f"  {url}")

# Try to find a simpler pattern - maybe there's a search endpoint
# Look for v10, v9, v8 patterns
versions = re.findall(r'/api/(v\d+)/', body)
print(f"\nAPI versions found: {set(versions)}")

# Let's try some likely API endpoints
# Sheypoor search API might be something like:
test_endpoints = [
    "https://www.sheypoor.com/api/v10/search?category=car&page=1",
    "https://www.sheypoor.com/api/v10/listings?category=43627&page=1",
    "https://www.sheypoor.com/api/v10/category/43627/listings?page=1",
]

for url in test_endpoints:
    status, resp = fetch(url, headers={
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'application/json',
        'Accept-Language': 'fa-IR,fa;q=0.9',
        'Referer': 'https://www.sheypoor.com/',
    })
    print(f"\n{url}")
    print(f"  Status: {status}, Length: {len(resp)}")
    if status == 200:
        try:
            data = json.loads(resp)
            print(f"  JSON keys: {list(data.keys())[:15]}")
        except:
            print(f"  Not JSON. Preview: {resp[:200]}")

# Also try to parse listings directly from the flight data
print("\n=== Direct parsing from flight data ===")
# Find all listing-like objects in the scripts
# Look for objects with "title" and "url" fields
listing_objs = re.findall(r'\{"title":"([^"]+)","url":"([^"]+)","categoryId":(\d+)[^}]*"price":"([^"]+)"', body)
print(f"Found {len(listing_objs)} listings with regex")
for title, url, cat_id, price_ref in listing_objs[:10]:
    print(f"  {title} | {url} | cat={cat_id} | price_ref={price_ref}")

# Try a broader regex to find price objects
price_objs = re.findall(r'(\w+):\{"label":"([^"]*)","amount":"([\d,]+)","currency":"([^"]+)"\}', body)
print(f"\nFound {len(price_objs)} price objects")
for ref, label, amount, currency in price_objs[:15]:
    print(f"  ref={ref} | {amount} {currency}")
