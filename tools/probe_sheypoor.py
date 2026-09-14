#!/usr/bin/env python3
"""Deep probe of sheypoor.com car listings."""
import urllib.request
import ssl
import re
import json

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def fetch(url):
    req = urllib.request.Request(url, headers={
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'fa-IR,fa;q=0.9',
    })
    try:
        with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
            return resp.status, resp.read().decode('utf-8', errors='ignore')
    except Exception as e:
        return None, str(e)

# Main car category page
status, body = fetch("https://www.sheypoor.com/%D8%AE%D9%88%D8%AF%D8%B1%D9%88")
print(f"Status: {status}, Length: {len(body)}")

# Look for JSON-LD blocks
jsonld_blocks = re.findall(r'<script type="application/ld\+json">(.*?)</script>', body, re.S)
print(f"JSON-LD blocks found: {len(jsonld_blocks)}")
for i, block in enumerate(jsonld_blocks[:5]):
    try:
        data = json.loads(block)
        print(f"  Block {i}: @type={data.get('@type')}, name={data.get('name', '')[:60]}")
    except Exception as e:
        print(f"  Block {i}: parse error: {e}")

# Look for initial state / window data
if '__INITIAL_STATE__' in body:
    print("Found __INITIAL_STATE__")
    m = re.search(r'window\.__INITIAL_STATE__\s*=\s*(\{.*?\});', body, re.S)
    if m:
        print(f"  State length: {len(m.group(1))}")

# Look for API endpoints in JS
api_patterns = re.findall(r'"/api/[^"]+"', body)
print(f"API endpoints found: {len(api_patterns)}")
for p in set(api_patterns)[:10]:
    print(f"  {p}")

# Look for listing links
listing_links = re.findall(r'href="(/v/[^"]+)"', body)
print(f"Listing links found: {len(listing_links)}")
for link in listing_links[:5]:
    print(f"  https://www.sheypoor.com{link}")

# Check if there are prices in page
prices = re.findall(r'(\d{7,11})\s*(تومان|ریال)', body)
print(f"Prices with currency: {len(prices)}")

# Look for search/listing data structures
if 'itemListElement' in body:
    print("Found itemListElement (schema.org ItemList)")
