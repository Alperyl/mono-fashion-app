"""Türkiye storefront only. Foreign or ambiguous prices abort the shop refresh."""

import os
import re
import time
from decimal import Decimal

import requests
from bs4 import BeautifulSoup

from stores import session, throttle

ROOT = "https://www.aksesuarix.com/"
_NUMBER = r"(?:\d{1,3}(?:\.\d{3})+|\d+)(?:,\d{1,2})?"
_TL = r"(?:₺|TRY|TL)"
_PRICE = re.compile(
    rf"(?<![\d.,])({_NUMBER})\s*{_TL}(?!\w)|(?<!\w){_TL}\s*({_NUMBER})(?![\d.,])", re.I
)


class PriceError(ValueError):
    pass


def prices(box):
    """Return the sale price and optional crossed-out list price in TRY."""
    text = box.get_text(" ", strip=True)
    if re.search(r"[$€£]|USD|EUR|GBP", text, re.I):
        raise PriceError(f"Aksesuarix TRY beklenirken yabancı fiyat geldi: {text[:90]}")
    values = [Decimal((m[1] or m[2]).replace(".", "").replace(",", "."))
              for m in _PRICE.finditer(text)]
    if not 1 <= len(values) <= 2 or min(values) <= 0:
        raise PriceError(f"Aksesuarix TL fiyatı doğrulanamadı: {text[:90]}")
    return min(values), max(values) if len(values) == 2 else None


def storefront():
    client = requests.Session()
    client.headers.update({"User-Agent": session.headers["User-Agent"],
                           "Accept-Language": "tr-TR,tr;q=0.9"})
    proxy = os.getenv("AKSESUARIX_PROXY_URL")
    if proxy:
        client.proxies.update({"https": proxy, "http": proxy})
    return client


def select_turkey(client):
    home = client.get(ROOT, timeout=30)
    home.raise_for_status()
    countries = client.get(ROOT + "ajax.php?p=Siparis&a=ulke&nf=1", timeout=30)
    countries.raise_for_status()
    country = next((str(row["id"]) for row in countries.json()["result"]
                    if row["ulke"].strip().lower().replace("̇", "") in ("türkiye", "turkey")), None)
    if not country:
        raise PriceError("Aksesuarix Türkiye bölgesi bulunamadı")
    response = client.post(ROOT, data={"UlkeDegistir": country, "ParaBirimiDegistir": "TRY",
                                       "DilDegistir": "tr"}, timeout=30)
    response.raise_for_status()
    return country
