#!/usr/bin/env python3
"""Try more sheypoor API endpoints."""
import urllib.request
import ssl
import json
import re

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def fetch(url, method='GET', data=None):
    headers = {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'application/json',
        'Accept-Language': 'fa-IR,fa;q=0.9',
        'Referer': 'https://www.sheypoor.com/',
    }
    if data:
        headers['Content-Type'] = 'application/json'
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
            return resp.status, resp.read().decode('utf-8', errors='ignore')
    except Exception as e:
        return None, str(e)

# Extract all API URLs from the car page HTML
status, body = fetch("https://www.sheypoor.com/%D8%AE%D9%88%D8%AF%D8%B1%D9%88")
api_urls = re.findall(r'https://www\.sheypoor\.com/api/v10\.0\.0/[^"\s\\]+', body)
print("API URLs in flight data:")
for url in sorted(set(api_urls)):
    print(f"  {url}")

# Try various listing endpoints
endpoints = [
    "https://www.sheypoor.com/api/v10.0.0/listings?category=43627&page=1",
    "https://www.sheypoor.com/api/v10.0.0/listings/search?category=43627&q=پژو",
    "https://www.sheypoor.com/api/v10.0.0/search/listings",
    "https://www.sheypoor.com/api/v10.0.0/car/listings",
    "https://www.sheypoor.com/api/v10.0.0/s/iran/car/listings",
]

print("\n=== Trying endpoints ===")
for url in endpoints:
    status, resp = fetch(url)
    print(f"{url}: status={status}, len={len(resp)}")
    if status == 200:
        try:
            data = json.loads(resp)
            print(f"  JSON keys: {list(data.keys())[:10]}")
        except:
            print(f"  Preview: {resp[:200]}")

# Try POST with JSON:API format
print("\n=== POST to search/listings ===")
search_url = "https://www.sheypoor.com/api/v10.0.0/search/listings"
payload = json.dumps({
    "category_id": 43627,
    "page": 1,
    "per_page": 20
}).encode('utf-8')
status, resp = fetch(search_url, method='POST', data=payload)
print(f"Status: {status}, Length: {len(resp)}")
if status == 200:
    try:
        data = json.loads(resp)
        print(f"JSON keys: {list(data.keys())[:10]}")
    except:
        print(f"Preview: {resp[:300]}")
