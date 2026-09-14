"""Drill into karnameh's dehydratedState (react-query cache) to find the price rows."""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux, Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

r = requests.get("https://www.karnameh.com/car-price", headers=H, timeout=30)
data = json.loads(re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.text, re.S).group(1))
state = data["props"]["pageProps"]["dehydratedState"]
print("dehydratedState keys:", list(state.keys()))
queries = state.get("queries", [])
print(f"queries: {len(queries)}")
for q in queries:
    qk = q.get("queryKey")
    print(f"\n  queryKey: {str(qk)[:120]}")
    st = q.get("state", {})
    d = st.get("data")
    if isinstance(d, dict):
        print(f"    data keys: {list(d.keys())[:20]}")
        for k, v in list(d.items())[:12]:
            if isinstance(v, list):
                print(f"      {k}: list[{len(v)}]")
                if v and isinstance(v[0], dict):
                    print(f"        item0 keys: {list(v[0].keys())[:20]}")
            elif isinstance(v, dict):
                print(f"      {k}: dict keys={list(v.keys())[:12]}")
            else:
                print(f"      {k}: {str(v)[:70]}")
    elif isinstance(d, list):
        print(f"    data: list[{len(d)}]")
        if d and isinstance(d[0], dict):
            print(f"      item0 keys: {list(d[0].keys())[:20]}")
            print(f"      item0: {json.dumps(d[0], ensure_ascii=False)[:400]}")
