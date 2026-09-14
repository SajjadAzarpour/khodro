#!/usr/bin/env python3
"""Probe docharkh.com with proper encoding."""
import urllib.request
import ssl
import urllib.parse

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

# Encode Persian path properly
path = urllib.parse.quote('/قیمت-خودرو', safe='/')
url = f"https://docharkh.com{path}"
status, body = fetch(url)
print(f"docharkh.com/قیمت-خودرو: status={status}, len={len(body)}")
if status == 200:
    print(f"Has price text: {'قیمت' in body and 'تومان' in body}")
    print(f"Has table: {'<table' in body}")

# Try other paths
paths = [
    "/",
    "/car-price",
    "/cars",
    "/list/car",
]
for p in paths:
    url = f"https://docharkh.com{p}"
    status, body = fetch(url)
    print(f"{url}: status={status}, len={len(body) if isinstance(body, str) else 0}")
