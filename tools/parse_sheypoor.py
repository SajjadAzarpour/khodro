#!/usr/bin/env python3
"""Parse sheypoor Next.js flight data to extract car listings."""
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

status, body = fetch("https://www.sheypoor.com/%D8%AE%D9%88%D8%AF%D8%B1%D9%88")

# Extract flight data blocks
flight_blocks = re.findall(r'self\.__next_f\.push\(\[1,"(.*?)"\]\);', body, re.S)
print(f"Found {len(flight_blocks)} flight blocks")

# Parse line-based format: id:JSON
all_lines = []
for block in flight_blocks:
    # The block contains escaped newlines \n
    block = block.replace('\\n', '\n')
    lines = block.split('\n')
    for line in lines:
        line = line.strip()
        if not line:
            continue
        # Match id:JSON where id is hex
        m = re.match(r'^([0-9a-fA-F]+):\s*(\{.*\}|\[.*\])\s*$', line)
        if m:
            try:
                obj = json.loads(m.group(2))
                all_lines.append((m.group(1), obj))
            except json.JSONDecodeError:
                pass

print(f"Parsed {len(all_lines)} JSON objects from flight data")

# Build lookup map
lookup = {k: v for k, v in all_lines}

# Find listings (objects with title, url, and price)
listings = []
for k, v in all_lines:
    if isinstance(v, dict) and 'title' in v and 'url' in v:
        price_ref = v.get('price')
        price = None
        if isinstance(price_ref, str) and price_ref.startswith('$'):
            ref_key = price_ref[1:]
            price_obj = lookup.get(ref_key)
            if isinstance(price_obj, dict):
                price = price_obj.get('amount')
        elif isinstance(price_ref, dict):
            price = price_ref.get('amount')
        
        if price:
            listings.append({
                'title': v.get('title'),
                'url': v.get('url'),
                'price': price,
                'currency': v.get('currency', 'تومان'),
                'time': v.get('timePassedLabel', ''),
                'image': v.get('image', ''),
            })

print(f"\nFound {len(listings)} listings with prices:")
for i, listing in enumerate(listings[:20]):
    print(f"  {i+1}. {listing['title']}")
    print(f"     Price: {listing['price']} | Time: {listing['time']}")
    print(f"     URL: {listing['url']}")
