#!/usr/bin/env python3
"""Debug sheypoor flight data - find closing pattern."""
import urllib.request
import ssl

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

# Find the first push and look for various closing patterns
idx = body.find('self.__next_f.push([1,"')
if idx >= 0:
    start = idx + len('self.__next_f.push([1,"')
    # Look ahead for possible closings
    chunk = body[start:start+2000]
    
    # Search for "]); at different positions
    for offset in [100, 500, 1000, 1500, 2000]:
        sub = body[start:start+offset]
        end_pos = sub.rfind('"]');
        if end_pos >= 0:
            print(f"Found '\"]' at offset {end_pos} (search limit {offset})")
            print(f"Context: ...{sub[max(0,end_pos-20):end_pos+10]}...")
            break
    else:
        print("No '\"]' found within 2000 chars")
        
    # Check if there are newlines in the string
    if '\n' in chunk:
        print(f"String contains {chunk.count(chr(10))} newlines")
    if '\\n' in chunk:
        print(f"String contains {chunk.count('\\n')} escaped newlines")
        
    # Show the end of the first script tag
    script_end = body.find('</script>', idx)
    if script_end >= 0:
        print(f"\nEnd of script tag at {script_end}")
        print(f"Last 100 chars of script: {body[script_end-100:script_end]}")
