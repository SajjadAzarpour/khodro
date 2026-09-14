#!/usr/bin/env python3
"""Inspect sheypoor API responses."""
import urllib.request
import ssl
import json

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def fetch(url):
    req = urllib.request.Request(url, headers={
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

# Check categories/compact
status, body = fetch("https://www.sheypoor.com/api/v10.0.0/categories/compact")
data = json.loads(body)
print("=== categories/compact ===")
print(f"data type: {type(data['data']).__name__}")
if isinstance(data['data'], list):
    print(f"data length: {len(data['data'])}")
    for item in data['data'][:5]:
        print(f"  type={item.get('type')}, id={item.get('id')}")
        attrs = item.get('attributes', {})
        if attrs:
            print(f"    attributes: {list(attrs.keys())[:10]}")
            if 'name' in attrs:
                print(f"    name: {attrs['name']}")
            if 'slug' in attrs:
                print(f"    slug: {attrs['slug']}")
            if 'children' in attrs:
                children = attrs['children']
                print(f"    children count: {len(children)}")
                for child in children[:5]:
                    print(f"      child: {child.get('name')} (id={child.get('id')}, slug={child.get('slug')})")

# Check search/filters/car
status, body = fetch("https://www.sheypoor.com/api/v10.0.0/search/filters/car")
data = json.loads(body)
print("\n=== search/filters/car ===")
print(f"data type: {type(data['data']).__name__}")
if isinstance(data['data'], list):
    print(f"data length: {len(data['data'])}")
    for item in data['data'][:5]:
        print(f"  type={item.get('type')}, id={item.get('id')}")
        attrs = item.get('attributes', {})
        if attrs:
            print(f"    attributes: {list(attrs.keys())[:10]}")

# Try to find a listings endpoint - maybe POST to search
print("\n=== Trying POST search ===")
search_url = "https://www.sheypoor.com/api/v10.0.0/search"
payload = json.dumps({
    "category": "car",
    "page": 1,
    "query": "پژو 206"
}).encode('utf-8')
req = urllib.request.Request(search_url, data=payload, headers={
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Accept-Language': 'fa-IR,fa;q=0.9',
    'Referer': 'https://www.sheypoor.com/',
}, method='POST')
try:
    with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
        print(f"Status: {resp.status}, Length: {len(resp.read())}")
except Exception as e:
    print(f"Error: {e}")
