#!/usr/bin/env python3
"""Inspect raw sheypoor script format."""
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

# Find first script with __next_f
scripts = re.findall(r'<script[^>]*>(.*?)</script>', body, re.S)
for i, script in enumerate(scripts):
    if '__next_f' in script:
        print(f"=== Script {i} (first 800 chars) ===")
        print(script[:800])
        print("\n...\n")
        break

# Try different regex patterns
print("=== Regex attempts ===")
patterns = [
    r'self\.__next_f\.push\(\[1,"(.*?)"\]\);',
    r'self\.__next_f\.push\(\[1,"([\s\S]*?)"\]\);',
    r'self\.__next_f\.push\(\[1,\s*"([\s\S]*?)"\s*\]\);',
]

for pat in patterns:
    matches = re.findall(pat, body)
    print(f"Pattern: {pat[:60]}... | Matches: {len(matches)}")
    if matches:
        print(f"  First match length: {len(matches[0])}")
