#!/usr/bin/env python3
"""Test more sheypoor brand/model pages."""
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

def parse_listings(body):
    flight_blocks = re.findall(r'self\.__next_f\.push\(\[1,"((?:\\.|[^"\\])*)"\]\)', body)
    all_lines = []
    for block in flight_blocks:
        block = block.replace('\\"', '"').replace('\\\\', '\\').replace('\\n', '\n')
        for line in block.split('\n'):
            line = line.strip()
            if not line:
                continue
            m = re.match(r'^([0-9a-fA-F]+):\s*(.*)\s*$', line)
            if m:
                try:
                    all_lines.append((m.group(1), json.loads(m.group(2))))
                except:
                    pass
    
    lookup = {k: v for k, v in all_lines}
    listings = []
    for k, v in all_lines:
        if isinstance(v, dict) and 'title' in v and 'url' in v:
            price_ref = v.get('price')
            price = None
            currency = 'تومان'
            if isinstance(price_ref, str) and price_ref.startswith('$'):
                ref_key = price_ref[1:]
                price_obj = lookup.get(ref_key)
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
                })
    return listings

slugs = [
    'pride', 'samand', 'chery', 'renault', 'mvm', 'kia', 'hyundai',
    'toyota', 'bmw', 'jac', 'changan', 'haval', 'gac', 'dongfeng',
    'byd', 'mg', 'nissan', 'mazda', 'opel', 'skoda', 'suzuki',
    'iran-khodro', 'saipa', 'citroen', 'peugeot',
]

for slug in slugs:
    url = f"https://www.sheypoor.com/s/iran/car/{slug}"
    status, body = fetch(url)
    listings = parse_listings(body)
    print(f"{slug:<20} status={str(status):<5} listings={len(listings)}")
