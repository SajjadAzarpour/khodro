"""Probe a wide list of Iranian car sites for reachability and price data."""
import concurrent.futures as cf
import re

import requests

H = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
}

SITES = [
    # price / classifieds
    ("car.ir", "https://car.ir/prices"),
    ("bama", "https://bama.ir/car"),
    ("divar", "https://divar.ir/s/tehran/car"),
    ("karnameh", "https://karnameh.com/car-price"),
    ("khodrobank", "https://www.khodrobank.com/"),
    ("hamrah-mechanic", "https://www.hamrah-mechanic.com/mag/"),
    ("pedal", "https://www.pedal.ir/"),
    ("iranecar", "https://iranecar.com/"),
    ("asrekhodro", "https://asrekhodro.com/"),
    ("khodro.ir", "https://www.khodro.ir/"),
    ("khodronevisan", "https://khodronevisan.com/"),
    ("khodrotoday", "https://khodrotoday.ir/"),
    ("iranjib", "https://iranjib.ir/"),
    ("donya-e-eqtesad", "https://donya-e-eqtesad.com/"),
    ("eghtesadonline", "https://www.eghtesadonline.com/"),
    ("tasnimnews", "https://www.tasnimnews.com/"),
    ("mehrnews", "https://www.mehrnews.com/"),
    ("fararu", "https://fararu.com/"),
    ("tabnak", "https://www.tabnak.ir/"),
    ("khabaronline", "https://www.khabaronline.ir/"),
    ("shahrekhabar", "https://www.shahrekhabar.com/"),
    ("ototalkh", "https://ototalkh.com/"),
    ("peykekhodro", "https://peykekhodro.com/"),
    ("khodrobazaar", "https://khodrobazaar.com/"),
    ("khodroyab", "https://khodroyab.com/"),
    ("autokhabar", "https://autokhabar.ir/"),
    ("mashin3", "https://mashin3.com/"),
    ("hercaran", "https://hercaran.ir/"),
    ("autoshow", "https://autoshow.ir/"),
    ("zamanekhodro", "https://zamanekhodro.ir/"),
    ("khodrotech", "https://khodrotech.ir/"),
    ("baranekhodro", "https://baranekhodro.ir/"),
    ("khodroha", "https://khodroha.com/"),
    ("sobhanekhodro", "https://sobhanekhodro.ir/"),
    ("hamyar-mechanic", "https://hamyarmechanic.com/"),
    ("machine", "https://machine.ir/"),
    ("otomobile", "https://otomobile.ir/"),
    ("peykan", "https://www.peykan.ir/"),
    ("khodromarket", "https://khodromarket.ir/"),
    ("irankhodro-price", "https://www.ikco.ir/"),
    ("saipapress", "https://saipapress.ir/"),
    ("khodrosazan", "https://khodrosazan.ir/"),
]


def probe(item):
    name, url = item
    try:
        r = requests.get(url, headers=H, timeout=14, allow_redirects=True)
        text = r.text
        has_price = "تومان" in text or "میلیون" in text
        has_model = "قیمت" in text
        # crude: count money-looking tokens
        money = len(re.findall(r"[\d۰-۹][\d۰-۹,٬٫]{6,}", text))
        return (name, r.status_code, len(r.content), r.url, has_price, has_model, money)
    except Exception as e:
        return (name, "ERR", type(e).__name__, str(e)[:40], False, False, 0)


with cf.ThreadPoolExecutor(max_workers=12) as pool:
    for res in pool.map(probe, SITES):
        name, code, size, url, price, model, money = res
        flag = "OK " if price and money else "   "
        print(f"{flag}{name:20s} {str(code):>5} size={str(size):>9} money={money:>5} price={price} {str(url)[:58]}")
