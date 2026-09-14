#!/usr/bin/env python3
"""Parse sheypoor Next.js flight data - attempt 2."""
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
    })
    try:
        with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
            return resp.status, resp.read().decode('utf-8', errors='ignore')
    except Exception as e:
        return None, str(e)

status, body = fetch("https://www.sheypoor.com/%D8%AE%D9%88%D8%AF%D8%B1%D9%88")

# Extract all script contents first
scripts = re.findall(r'<script[^>]*>(.*?)</script>', body, re.S)
print(f"Total scripts: {len(scripts)}")

all_lines = []
for script in scripts:
    # Find all __next_f.push blocks
    # The format is: self.__next_f.push([1,"..."]);
    # But the string contains escaped quotes \"
    pushes = re.findall(r'self\.__next_f\.push\(\[1,"(.*?)"\]\);', script, re.S)
    for push in pushes:
        # Unescape
        push = push.replace('\\n', '\n').replace('\\"', '"').replace('\\\\', '\\')
        lines = push.split('\n')
        for line in lines:
            line = line.strip()
            if not line:
                continue
            m = re.match(r'^([0-9a-fA-F]+):\s*(\{.*\}|\[.*\])\s*$', line)
            if m:
                try:
                    obj = json.loads(m.group(2))
                    all_lines.append((m.group(1), obj))
                except json.JSONDecodeError:
                    pass

print(f"Parsed {len(all_lines)} JSON objects")

# Build lookup
lookup = {k: v for k, v in all_lines}

# Find listings
listings = []
for k, v in all_lines:
    if isinstance(v, dict) and 'title' in v and 'url' in v:
        price_ref = v.get('price')
        price = None
        currency = 'تومان'
        if isinstance(price_ref, str) and price_ref.startswith('$'):
            ref_key = price_ref[1:]
            price_obj = lookup.get(ref_key)
            if isinstance(price_obj, dict):
                price = price_obj.get('amount')
                currency = price_obj.get('currency', 'تومان')
        elif isinstance(price_ref, dict):
            price = price_ref.get('amount')
            currency = price_ref.get('currency', 'تومان')
        
        if price:
            listings.append({
                'title': v.get('title'),
                'url': v.get('url'),
                'price': price,
                'currency': currency,
                'time': v.get('timePassedLabel', ''),
            })

print(f"\nFound {len(listings)} listings with prices:")
for i, listing in enumerate(listings[:15]):
    print(f"  {i+1}. {listing['title']} | {listing['price']} {listing['currency']} | {listing['time']}")
