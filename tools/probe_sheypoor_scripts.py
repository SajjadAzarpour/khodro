#!/usr/bin/env python3
"""Inspect large script tags in sheypoor for listing data."""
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

scripts = re.findall(r'<script[^>]*>(.*?)</script>', body, re.S)
print(f"Total scripts: {len(scripts)}")

# Focus on large scripts
large = [(i, len(s), s) for i, s in enumerate(scripts) if len(s) > 1000]
print(f"Scripts > 1KB: {len(large)}")

for idx, size, script in large:
    print(f"\n=== Script {idx} ({size} bytes) ===")
    # Check if it looks like JSON
    if script.strip().startswith('{'):
        try:
            data = json.loads(script)
            print(f"  Valid JSON! Type={type(data).__name__}")
            if isinstance(data, dict):
                print(f"  Keys: {list(data.keys())[:20]}")
                # Look for listings
                for key in data.keys():
                    val = data[key]
                    if isinstance(val, list) and len(val) > 0:
                        print(f"  Key '{key}' is a list of {len(val)} items")
                        if isinstance(val[0], dict):
                            print(f"    First item keys: {list(val[0].keys())[:10]}")
                    elif isinstance(val, dict) and 'list' in str(key).lower():
                        print(f"  Key '{key}' is a dict with keys: {list(val.keys())[:10]}")
            break  # Found JSON data
        except Exception as e:
            print(f"  JSON parse failed: {e}")
            # Show first 300 chars
            print(f"  Preview: {script[:300]}")
    else:
        # Not JSON, check for patterns
        if 'listing' in script.lower():
            print(f"  Contains 'listing'")
        if 'price' in script.lower():
            print(f"  Contains 'price'")
        if 'item' in script.lower():
            print(f"  Contains 'item'")
        # Show first 200 chars
        print(f"  Preview: {script[:200]}")
