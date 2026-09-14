#!/usr/bin/env python3
"""Deep inspect sheypoor HTML structure."""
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
print(f"Status: {status}, Length: {len(body)}")

# Check for initial state
if '__INITIAL_STATE__' in body:
    print("Found __INITIAL_STATE__")
    # Try different patterns
    patterns = [
        r'window\.__INITIAL_STATE__\s*=\s*(\{.*?\});',
        r'window\.__INITIAL_STATE__\s*=\s*(\[.*?\]);',
        r'__INITIAL_STATE__\s*=\s*(\{.*?\});',
    ]
    for pat in patterns:
        m = re.search(pat, body, re.S)
        if m:
            print(f"  Matched pattern: {pat[:50]}")
            print(f"  Length: {len(m.group(1))}")
            # Try to parse
            try:
                data = json.loads(m.group(1))
                print(f"  Parsed OK, type={type(data).__name__}")
                if isinstance(data, dict):
                    print(f"  Keys: {list(data.keys())[:10]}")
                break
            except Exception as e:
                print(f"  Parse error: {e}")
                # Print first 200 chars
                print(f"  Preview: {m.group(1)[:200]}")

# Check for other script data
print("\nChecking for other JS data...")
for keyword in ['window.__data', 'window.__APP_STATE__', 'window.__PRELOADED_STATE__', 'window.initialData']:
    if keyword in body:
        print(f"  Found: {keyword}")

# Check for JSON in script tags
scripts = re.findall(r'<script[^>]*>(.*?)</script>', body, re.S)
print(f"\nTotal script tags: {len(scripts)}")
for i, script in enumerate(scripts):
    if 'listing' in script.lower() or 'price' in script.lower() or 'خودرو' in script:
        print(f"  Script {i} might contain data (len={len(script)})")
        if len(script) < 500:
            print(f"    Content: {script[:200]}")
        else:
            # Try to find JSON objects
            json_objs = re.findall(r'\{[^{}]*"id"[^{}]*\}', script)
            if json_objs:
                print(f"    Found {len(json_objs)} small JSON-like objects")

# Check for next.js data
if '__NEXT_DATA__' in body:
    print("\nFound __NEXT_DATA__ (Next.js)")

# Look for any price patterns in the whole page
prices = re.findall(r'([\d۰-۹]{5,11})\s*(تومان|ریال|Toman|IRR)', body)
print(f"\nPrices found: {len(prices)}")
for p in prices[:10]:
    print(f"  {p[0]} {p[1]}")

# Check if there are listing cards with data attributes
cards = re.findall(r'<a[^>]*data-testid="([^"]*)"[^>]*>', body)
print(f"\nData-testid attributes: {len(cards)}")
for c in set(cards)[:10]:
    print(f"  {c}")
