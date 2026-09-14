#!/usr/bin/env python3
"""Find sheypoor scripts with listing data."""
import urllib.request
import ssl
import re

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

scripts = re.findall(r'<script[^>]*>(.*?)</script>', body, re.S)
print(f"Total scripts: {len(scripts)}")

# Find scripts with both __next_f and listing
for i, script in enumerate(scripts):
    if '__next_f' in script and 'listing' in script.lower():
        print(f"\n=== Script {i} ({len(script)} bytes) ===")
        # Show first 1000 chars
        print(script[:1000])
        print("\n--- End preview ---")
        break

# Also look for push([1, patterns
print("\n=== Looking for push([1, patterns ===")
for i, script in enumerate(scripts):
    if 'push([1,' in script:
        print(f"Script {i}: {len(script)} bytes")
        # Show the beginning
        lines = script.split('\n')
        for line in lines[:3]:
            print(f"  {line[:200]}")
