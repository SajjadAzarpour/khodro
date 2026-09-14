#!/usr/bin/env python3
"""Probe sheypoor search API and listing pages."""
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

# Try search API for "پژو 206"
search_term = "%D9%BE%DA%98%D9%88%20206"
urls = [
    f"https://www.sheypoor.com/api/v7/search?query={search_term}&category=vehicles",
    f"https://www.sheypoor.com/api/v8/search?query={search_term}",
    f"https://www.sheypoor.com/%D8%AE%D9%88%D8%AF%D8%B1%D9%88?q={search_term}",
]

for url in urls:
    status, body = fetch(url)
    print(f"URL: {url[:80]}")
    print(f"  Status: {status}, Length: {len(body)}")
    if status == 200 and body.strip().startswith('{'):
        try:
            data = json.loads(body)
            print(f"  JSON keys: {list(data.keys())[:10]}")
            if 'data' in data:
                print(f"  data keys: {list(data['data'].keys())[:10] if isinstance(data['data'], dict) else type(data['data'])}")
            if 'listings' in data:
                print(f"  listings count: {len(data['listings'])}")
        except Exception as e:
            print(f"  JSON parse error: {e}")
    print()

# Now check a specific listing page if we can find one
# Try to find ad IDs in the main page
status, body = fetch("https://www.sheypoor.com/%D8%AE%D9%88%D8%AF%D8%B1%D9%88")
ids = re.findall(r'"listingId"[:"]\s*[:"]\s*"?(\d+)"?', body)
print(f"Found listing IDs: {ids[:10]}")

# Try alternative patterns
ids2 = re.findall(r'data-testid="listing-(\d+)"', body)
print(f"Found listing IDs (alt): {ids2[:10]}")

# Look for any URL that looks like an ad
ads = re.findall(r'href="(/v/[a-zA-Z0-9-]+)"', body)
print(f"Found ad paths: {ads[:10]}")

# Check one ad page
if ads:
    ad_url = f"https://www.sheypoor.com{ads[0]}"
    print(f"\nChecking ad: {ad_url}")
    status, body = fetch(ad_url)
    print(f"  Status: {status}, Length: {len(body)}")
    jsonld = re.findall(r'<script type="application/ld\+json">(.*?)</script>', body, re.S)
    print(f"  JSON-LD blocks: {len(jsonld)}")
    for i, block in enumerate(jsonld):
        try:
            data = json.loads(block)
            print(f"    Block {i}: @type={data.get('@type')}, offers={data.get('offers') is not None}")
        except:
            pass
    prices = re.findall(r'(\d[\d,\.]+)\s*(تومان|ریال|Toman)', body)
    print(f"  Prices found: {len(prices)}")
    for p in prices[:5]:
        print(f"    {p[0]} {p[1]}")
