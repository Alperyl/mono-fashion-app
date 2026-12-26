"""Shared storefront adapters and validated catalog records."""

import hashlib
import time
from datetime import date
import math
from urllib.parse import urlsplit, quote

import requests
from threading import Lock
from collections import defaultdict


from normalize import normalize
from catalog import DATA

STORES = {
    3: "www.flawwears.com",
    4: "manchcollection.com",
    5: "atestudiostr.com",
    6: "giesto.com",
    7: "www.fakemood.com",
    8: "www.aksesuarix.com",
    9: "voidtr.com",
}
session = requests.Session()
session.headers.update(
    {
        "User-Agent": "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36",
        "Accept-Language": "tr-TR,tr;q=0.9",
    }
)


_locks = defaultdict(Lock)
_next = defaultdict(float)


def throttle(url):
    host = urlsplit(url).hostname
    with _locks[host]:
        time.sleep(max(0, _next[host] - time.monotonic()))
        _next[host] = time.monotonic() + (30 if host == STORES[8] else 0.35)


def fetch(url):
    for attempt in range(5):
        throttle(url)
        try:
            response = session.get(url, timeout=30)
        except (requests.Timeout, requests.ConnectionError):
            if attempt == 4:
                raise
            time.sleep(2**attempt)
            continue
        if response.status_code not in (429, 500, 502, 503, 504):
            break
        delay = response.headers.get("Retry-After", "")
        time.sleep(int(delay) if delay.isdecimal() else 2 ** (attempt + 1))
    response.raise_for_status()
    return response


def cut(title):
    for word, label in [
        ("super baggy", "Super Baggy"),
        ("baggy", "Baggy"),
        ("cropped boxy", "Cropped Boxy"),
        ("boxy", "Boxy"),
        ("oversize", "Oversize"),
        ("regular", "Regular"),
        ("relaxed", "Relaxed"),
        ("straight", "Straight"),
    ]:
        if word in title.lower():
            return label
    return ""


def ordered_sizes(values):
    order = "XXS XS S M L XL XXL XXXL 4XL 5XL".split()

    def rank(size):
        if size in order:
            return (0, order.index(size))
        if size.isdecimal():
            return (1, int(size))
        return (2, size)

    return sorted({str(s).strip().upper() for s in values}, key=rank)


class SoldOut(ValueError):
    pass


def product(brand, title, url, image, variants):
    if variants and all(stock is False for _, _, stock in variants):
        raise SoldOut()
    if image and image.startswith("//"):
        image = "https:" + image
    if not image or not image.startswith("https://") or not urlsplit(image).hostname:
        return None
    if urlsplit(url).hostname != STORES[brand] or not url.startswith("https://"):
        raise ValueError("Unexpected storefront URL")
    prices = []
    sizes = []
    for size, price, stock in variants:
        if stock is False:
            continue
        if size and size != "Default Title":
            sizes.append(size)
        try:
            price = float(price)
        except (ValueError, TypeError):
            continue
        if math.isfinite(price) and price > 0:
            prices.append(price)
    if not prices:
        return None
    return normalize(
        dict(
            id=f"{brand}-" + hashlib.sha256(url.encode()).hexdigest()[:16],
            title=title,
            brand=brand,
            cut_type=cut(title),
            fabric="Belirtilmemiş",
            image_url=image,
            product_url=url,
            price=min(prices),
            sizes=ordered_sizes(sizes) or ["Belirtilmemiş"],
            in_stock=True,
            added_at=date.today().isoformat(),
        )
    )


def shopify_pages(brand):
    seen = set()
    page = 1
    while True:
        url = f"https://{STORES[brand]}/products.json?limit=250&page={page}"
        batch = fetch(url).json()["products"]
        if not isinstance(batch, list):
            raise ValueError("Invalid product page")
        if not batch:
            break
        before = len(seen)
        for row in batch:
            if row["id"] not in seen:
                seen.add(row["id"])
                yield row
        if len(seen) == before:
            raise ValueError(f"Repeated page {page}")
        page += 1


def shopify(row, brand):
    url = f"https://{STORES[brand]}/products/" + quote(row["handle"], safe="-%")
    options = {o["name"].lower(): o for o in row.get("options", [])}
    size = options.get("beden") or options.get("size") or {}
    color = options.get("renk") or options.get("color") or {}
    variants = [
        (
            v.get("option" + str(size.get("position", 1))),
            v.get("price"),
            v.get("available"),
        )
        for v in row["variants"]
    ]
    image = next((im["src"] for im in row.get("images", []) if im.get("src")), None)
    if not image:
        image = next(
            (
                v["featured_image"]["src"]
                for v in row["variants"]
                if (v.get("featured_image") or {}).get("src")
            ),
            None,
        )
    p = product(brand, row["title"], url, image, variants)
    if p:
        return normalize(
            p, row.get("product_type", ""), row.get("tags", []), color.get("values", [])
        )
