"""Decode divar's postlist search API to extract per-model listings with prices."""
import json
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Content-Type": "application/json",
}

QUERIES = ["پژو ۲۰۷", "تارا", "شاهین", "کرولا", "X22 پرو", "دنا پلاس"]


def search(query, city="1"):
    r = requests.post(
        "https://api.divar.ir/v8/postlist/w/search",
        headers=H,
        json={
            "city_ids": [city],
            "search_data": {"query": query},
        },
        timeout=25,
    )
    return r


def walk(node, out):
    """Collect every dict that carries a title and a price-ish field."""
    if isinstance(node, dict):
        keys = set(node.keys())
        if "title" in keys and any(k in keys for k in ("price", "middle_price", "price_value")):
            out.append(node)
        for v in node.values():
            walk(v, out)
    elif isinstance(node, list):
        for v in node:
            walk(v, out)


for q in QUERIES:
    r = search(q)
    print(f"\n===== {q}  status={r.status_code} len={len(r.content)}")
    if r.status_code != 200:
        continue
    try:
        data = r.json()
    except Exception as e:
        print("  not json:", e)
        continue

    # Map the widget tree; divar nests post cards under widget_list.
    items = []
    walk(data, items)
    print(f"  price-bearing dicts: {len(items)}")
    for it in items[:4]:
        print("   ", json.dumps({k: it[k] for k in list(it)[:8]}, ensure_ascii=False)[:240])

    # Also look for the raw price tokens anywhere.
    body = r.text
    prices = re.findall(r'"price"\s*:\s*"?(\d{7,13})"?', body)
    print(f"  raw price matches: {len(prices)} sample={prices[:6]}")

    tokens = re.findall(r'"(?:title|top_description_text)"\s*:\s*"([^"]{3,60})"', body)
    print(f"  text tokens: {len(tokens)} sample={tokens[:5]}")

    # Persist one sample for structural inspection.
    if q == QUERIES[0]:
        with open("build/divar_sample.json", "w", encoding="utf-8") as fh:
            json.dump(data, fh, ensure_ascii=False, indent=1)
        print("  wrote build/divar_sample.json")
