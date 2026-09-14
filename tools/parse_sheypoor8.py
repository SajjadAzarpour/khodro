#!/usr/bin/env python3
"""Parse sheypoor flight data - capture all JSON types."""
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

flight_blocks = re.findall(r'self\.__next_f\.push\(\[1,"((?:\\.|[^"\\])*)"\]\)', body)

all_lines = []
for block in flight_blocks:
    block = block.replace('\\"', '"').replace('\\\\', '\\').replace('\\n', '\n')
    lines = block.split('\n')
    for line in lines:
        line = line.strip()
        if not line:
            continue
        # Match id:any JSON value
        m = re.match(r'^([0-9a-fA-F]+):\s*(.*)\s*$', line)
        if m:
            try:
                obj = json.loads(m.group(2))
                all_lines.append((m.group(1), obj))
            except json.JSONDecodeError:
                pass

print(f"Parsed {len(all_lines)} JSON values")

lookup = {k: v for k, v in all_lines}

# Debug: check reference 38
for ref in ['38', '4e', '7d', '93', 'ac', 'ce']:
    val = lookup.get(ref)
    print(f"Ref {ref}: {val}")

# Now find listings with resolved prices
listings = []
for k, v in all_lines:
    if isinstance(v, dict) and 'title' in v and 'url' in v:
        price_ref = v.get('price')
        price = None
        currency = 'تومان'
        
        if isinstance(price_ref, str) and price_ref.startswith('$'):
            ref_key = price_ref[1:]
            price_obj = lookup.get(ref_key)
            # Might be an array like ["$39"] or an object
            if isinstance(price_obj, list) and len(price_obj) > 0:
                inner_ref = price_obj[0]
                if isinstance(inner_ref, str) and inner_ref.startswith('$'):
                    price_obj = lookup.get(inner_ref[1:])
            if isinstance(price_obj, dict):
                price = price_obj.get('amount')
                currency = price_obj.get('currency', 'تومان')
        elif isinstance(price_ref, dict):
            price = price_ref.get('amount')
            currency = price_ref.get('currency', 'تومان')
        
        if price and price != 'توافقی':
            listings.append({
                'title': v.get('title'),
                'url': v.get('url'),
                'price': price,
                'currency': currency,
                'time': v.get('timePassedLabel', ''),
            })

print(f"\nFound {len(listings)} listings with prices:")
for i, listing in enumerate(listings[:20]):
    print(f"  {i+1}. {listing['title']}")
    print(f"     Price: {listing['price']} {listing['currency']} | Time: {listing['time']}")
    print(f"     URL: {listing['url']}")
