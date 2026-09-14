#!/usr/bin/env python3
"""Debug sheypoor flight data extraction."""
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

# Find the first occurrence of __next_f.push and show surrounding context
idx = body.find('self.__next_f.push([1,"')
if idx >= 0:
    print("Found first push at index", idx)
    print("Context:")
    print(body[idx:idx+500])
    print("\n---")
    
    # Show the exact characters around the closing "]);
    end_idx = body.find('"]);', idx)
    if end_idx >= 0:
        print(f"Closing found at index {end_idx}")
        print(f"Snippet around closing: {body[end_idx-50:end_idx+10]}")
    else:
        print("No closing \"]); found")
else:
    print("No self.__next_f.push([1,\" found")

# Also check if the HTML uses &quot; instead of \"
if '&quot;' in body[:5000]:
    print("\nHTML uses &quot; for quotes")
