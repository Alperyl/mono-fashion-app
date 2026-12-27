"""Türkiye storefront only. Foreign or ambiguous prices abort the shop refresh."""

import os
import re
import time
from contextlib import contextmanager
from decimal import Decimal

import requests

from stores import session, throttle

ROOT = "https://www.aksesuarix.com/"
_NUMBER = r"(?:\d{1,3}(?:\.\d{3})+|\d+)(?:,\d{1,2})?"
_TL = r"(?:₺|TRY|TL)"
_PRICE = re.compile(
    rf"(?<![\d.,])({_NUMBER})\s*{_TL}(?!\w)|(?<!\w){_TL}\s*({_NUMBER})(?![\d.,])", re.I
)


class PriceError(ValueError):
    pass


def _amount(node):
    text = node.get_text(" ", strip=True)
    match = _PRICE.fullmatch(text)
    if match:
        amount = Decimal((match[1] or match[2]).replace(".", "").replace(",", "."))
        if amount > 0:
            return amount
    raise PriceError(f"Aksesuarix TL tutarı geçersiz: {text[:90]}")


def prices(box):
    """Return the sale price and optional crossed-out list price in TRY."""
    # The TL symbol in the storefront HTML is often an empty Font Awesome icon.
    for icon in box.select(".fa-try, .fa-turkish-lira"):
        icon.replace_with("₺")
    text = box.get_text(" ", strip=True)
    if box.select_one(".fa-usd, .fa-dollar, .fa-eur, .fa-gbp"):
        raise PriceError("Aksesuarix yabancı para birimi simgesi döndürdü")
    if re.search(r"[$€£]|USD|EUR|GBP", text, re.I):
        raise PriceError(f"Aksesuarix TRY beklenirken yabancı fiyat geldi: {text[:90]}")
    current = box.select_one(".discounted-price, .last-price, #indirimli-fiyat")
    old = box.select_one(".old-price, #indirimsiz-fiyat, del, s")
    if current:
        sale = _amount(current)
        previous = _amount(old) if old and old.get_text(strip=True) else None
        if previous is not None and previous < sale:
            raise PriceError("Aksesuarix indirimli fiyat eski fiyattan yüksek")
        return sale, previous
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
        client.trust_env = False
        client.proxies.update({"https": proxy, "http": proxy})
    return client


def select_turkey(client):
    home = client.get(ROOT, timeout=30)
    home.raise_for_status()
    countries = client.get(ROOT + "ajax.php?p=Siparis&a=ulke&nf=1", timeout=30)
    countries.raise_for_status()
    country = next(
        (str(row["id"]) for row in countries.json()["result"]
         if row["ulke"].strip().casefold().replace("\u0307", "") in ("türkiye", "turkey")),
        None,
    )
    if not country:
        raise PriceError("Aksesuarix Türkiye bölgesi bulunamadı")
    response = client.post(ROOT, data={"UlkeDegistir": country, "ParaBirimiDegistir": "TRY",
                                       "DilDegistir": "tr"}, timeout=30)
    response.raise_for_status()
    validate_region(response, country)
    return country


def validate_region(response, country):
    html = response.content.decode("utf8", "replace")
    code = re.search(r'"ParaBirimi"\s*:\s*"([^"]+)"', html)
    region = re.search(r'"GecerliUlke"\s*:\s*"?(\d+)', html)
    if not code or code[1] != "TRY" or not region or region[1] != country:
        actual = code[1] if code else "bilinmiyor"
        raise PriceError(f"Aksesuarix Türkiye/TRY doğrulanamadı ({actual}). "
                         "Fiyatlar reddedildi. Gerekirse AKSESUARIX_PROXY_URL kullanın.")


def fetch_try(client, url, country):
    for attempt in range(5):
        throttle(url)
        try:
            response = client.get(url, timeout=30)
        except (requests.Timeout, requests.ConnectionError):
            if attempt == 4:
                raise
            continue
        if response.status_code not in (429, 500, 502, 503, 504):
            break
        delay = response.headers.get("Retry-After", "")
        if delay.isdecimal():
            time.sleep(int(delay))
    response.raise_for_status()
    validate_region(response, country)
    return response


@contextmanager
def turkey_reader():
    """Share the verified region and cookies across campaigns and listings."""
    with storefront() as client:
        country = select_turkey(client)
        yield lambda url: fetch_try(client, url, country)
