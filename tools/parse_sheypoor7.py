#!/usr/bin/env python3
"""Debug sheypoor parsed objects."""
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
        m = re.match(r'^([0-9a-fA-F]+):\s*(\{.*\})\s*$', line)
        if m:
            try:
                obj = json.loads(m.group(2))
                all_lines.append((m.group(1), obj))
            except json.JSONDecodeError:
                pass

lookup = {k: v for k, v in all_lines}

# Find all objects with title
objs_with_title = [(k, v) for k, v in all_lines if isinstance(v, dict) and 'title' in v]
print(f"Objects with 'title': {len(objs_with_title)}")
for k, v in objs_with_title[:10]:
    print(f"  {k}: keys={list(v.keys())}")
    print(f"    title={v.get('title')}")
    print(f"    url={v.get('url')}")
    print(f"    price={v.get('price')}")
    print(f"    type={v.get('type')}")

# Look for price objects
price_objs = [(k, v) for k, v in all_lines if isinstance(v, dict) and 'amount' in v and 'currency' in v]
print(f"\nObjects with amount+currency: {len(price_objs)}")
for k, v in price_objs[:10]:
    print(f"  {k}: {v.get('amount')} {v.get('currency')}")

# Check if price references exist
price_refs = [(k, v) for k, v in all_lines if isinstance(v, dict) and 'price' in v and isinstance(v.get('price'), str) and v['price'].startswith('$')]
print(f"\nObjects with price reference: {len(price_refs)}")
for k, v in price_refs[:10]:
    ref = v['price'][1:]
    resolved = lookup.get(ref)
    print(f"  {k}: ref={ref}, resolved={resolved}")
