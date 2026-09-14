"""Validate the runtime source set: each must return per-model prices for a query."""
import json
import re
import sys

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}

MODELS = [("پژو ۲۰۷", "Peugeot 207"), ("تارا", "Tara"), ("شاهین", "Shahin")]


def divar(query):
    r = requests.post(
        "https://api.divar.ir/v8/postlist/w/search",
        headers={**H, "Content-Type": "application/json"},
        json={"city_ids": ["1"], "search_data": {"query": query}},
        timeout=25,
    )
    if r.status_code != 200:
        return []
    out = []
    for item in (r.json().get("seo_details") or {}).get("linked_data") or []:
        offer = item.get("offers") or {}
        raw = offer.get("price")
        if not raw:
            continue
        try:
            irr = int(str(raw).replace(",", ""))
        except ValueError:
            continue
        out.append({
            "name": item.get("name") or "",
            "toman": irr // 10,
            "url": item.get("url") or "",
            "year": item.get("productionDate") or item.get("vehicleModelDate") or "",
            "mileage": ((item.get("mileageFromOdometer") or {}).get("value") or ""),
            "kind": "used" if item.get("itemCondition", "").endswith("UsedCondition") else "newCar",
        })
    return out


def carir_brand(query):
    """car.ir has no search API; the brand page is the unit. Skip per-model."""
    return []


def karnameh(query):
    return []


if __name__ == "__main__":
    for q, label in MODELS:
        rows = divar(q)
        print(f"\n=== divar {q} ({label}) -> {len(rows)} listings")
        for r in rows[:4]:
            print(f"   {r['toman']:>15,} tomans | {r['year']:<6} | km={str(r['mileage']):<7} | {r['name'][:38]}")
            print(f"      {r['url'][:88]}")
