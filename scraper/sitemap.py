"""Expand product indexes and read ProductGroup/Product structured data."""

from xml.etree import ElementTree
from urllib.parse import urlsplit, urljoin
import json
import re
from stores import STORES, fetch, product
from normalize import normalize


def sitemap_urls(root, read=fetch):
    host = urlsplit(root).hostname
    pending = [root]
    visited = set()
    seen = set()
    while pending:
        url = pending.pop()
        if url in visited:
            continue
        visited.add(url)
        doc = ElementTree.fromstring(read(url).content)
        index = doc.tag.endswith("sitemapindex")
        if not index and not doc.tag.endswith("urlset"):
            raise ValueError("Geçersiz site haritası")
        for node in doc:
            loc = node.findtext("{*}loc", "").strip()
            if urlsplit(loc).hostname != host or not loc.startswith("https://"):
                continue
            if index:
                if "product" in loc.lower() or "urun" in loc.lower():
                    pending.append(loc)
            elif loc not in seen:
                seen.add(loc)
                yield loc


def availability(offer):
    state = (offer.get("availability") or "").split("/")[-1]
    if state in ("SoldOut", "OutOfStock", "Discontinued"):
        return False
    return True if state == "InStock" else None


def structured_products(html):
    for raw in re.findall(
        r'<script[^>]*type=["\']application/ld\+json["\'][^>]*>(.*?)</script>',
        html,
        re.I | re.S,
    ):
        try:
            obj = json.loads(raw.strip(), strict=False)
        except ValueError:
            continue
        if not isinstance(obj, (dict, list)):
            continue
        for row in obj if isinstance(obj, list) else obj.get("@graph", [obj]):
            if not isinstance(row, dict):
                continue
            if row.get("@type") not in ("ProductGroup", "Product"):
                continue
            yield row


def parse_voidtr(url, html):
    """Join ikas public offers with sizes by variant ID, independent of order."""
    from urllib.parse import parse_qs

    marker = re.search(r"window\.__IKAS_DATA__\s*=\s*", html)
    if not marker:
        raise ValueError("İkas ürün bilgisi bulunamadı")
    data, _ = json.JSONDecoder().raw_decode(html, marker.end())
    info = data["pageSpecificData"] or {}
    categories = [
        name
        for c in info.get("categories") or []
        for name in [c["name"], *(c.get("categoryPath") or [])]
    ]
    tags = [t["name"] for t in info.get("tags") or []]
    values = {}
    for group in info.get("variantTypes") or []:
        kind = group["variantType"]
        for value in kind["values"]:
            values[value["id"]] = (kind["name"].lower(), value["name"])
    options = {
        v["id"]: dict(
            values[x["id"]] for x in v.get("variantValues") or [] if x["id"] in values
        )
        for v in info["variants"]
    }
    for row in structured_products(html):
        variants = []
        colors = []
        offers = row.get("offers") or []
        for offer in offers if isinstance(offers, list) else [offers]:
            vid = parse_qs(urlsplit(offer.get("url", "")).query).get("vid", [""])[0]
            choices = options.get(vid, {})
            stock = availability(offer)
            price = (
                offer.get("price")
                if offer.get("priceCurrency", "TRY") == "TRY"
                else None
            )
            variants.append((choices.get("beden") or choices.get("size"), price, stock))
            if stock is not False:
                colors.append(choices.get("renk") or choices.get("color"))
        image = row.get("image")
        if isinstance(image, list):
            image = next(iter(image), None)
        p = product(9, row["name"], url, image, variants)
        if p:
            return normalize(p, categories, tags, colors)
    return None


def parse_detail(url, html):
    for row in structured_products(html):
        variants = []
        image = row.get("image")
        for variant in row.get("hasVariant") or [row]:
            image = image or variant.get("image")
            offers = variant.get("offers") or row.get("offers") or {}
            for offer in offers if isinstance(offers, list) else [offers]:
                price = offer.get("price") or offer.get("lowPrice")
                variants.append((variant.get("size"), price, availability(offer)))
        if isinstance(image, list):
            image = next(iter(image), None)
        if isinstance(image, dict):
            image = image.get("url")
        p = product(
            3,
            row["name"],
            urljoin(url, row.get("url") or url),
            urljoin(url, image) if image else None,
            variants,
        )
        if p:
            return normalize(p, row.get("category", ""), variant=row.get("color", ""))
    return None


def sitemap_records(brand):
    from concurrent.futures import ThreadPoolExecutor
    import requests

    parser = parse_voidtr if brand == 9 else parse_detail
    links = list(sitemap_urls(f"https://{STORES[brand]}/sitemap.xml"))
    if not links:
        raise ValueError("Ürün haritası boş")
    print(STORES[brand], "ürün URL sayısı:", len(links), flush=True)

    def detail(url):
        try:
            r = fetch(url)
            return parser(url, r.content.decode("utf-8", "replace"))
        except requests.TooManyRedirects:
            print("Yönlendirme döngüsü", url)
            return None
        except requests.HTTPError as e:
            if e.response.status_code in (400, 404, 410):
                return None
            raise

    with ThreadPoolExecutor(5) as pool:
        for i, result in enumerate(pool.map(wrapped(detail), links), 1):
            if i % 250 == 0:
                print(STORES[brand], i, "/", len(links), flush=True)
            yield result


def wrapped(fn):
    def capture(arg):
        try:
            return fn(arg)
        except (ValueError, KeyError, TypeError, IndexError, AttributeError) as exc:
            if isinstance(exc, AttributeError):
                return ValueError(str(exc))
            return exc.with_traceback(None)

    return capture


def decode(result):
    if isinstance(result, Exception):
        raise result
    return result


def accessories():
    from bs4 import BeautifulSoup
    from urllib.parse import parse_qs

    root = "https://www.aksesuarix.com"
    rates = {}
    seen = set()
    for category in ("erkek", "kadin"):
        page = last = 1
        while page <= last:
            url = f"{root}/{category}?sayfa={page}"
            soup = BeautifulSoup(
                fetch(url).content, "html.parser", from_encoding="utf-8"
            )
            cards = soup.select(".product-item[data-id]")
            if not cards:
                raise ValueError("Liste boş: " + url)
            for a in soup.select('a[href*="sayfa="]'):
                link = urlsplit(a["href"])
                if link.path.rstrip("/") in ("", "/" + category):
                    n = parse_qs(link.query).get("sayfa", [""])[0]
                    if n.isdecimal():
                        last = max(last, int(n))
            print(category, page, "/", last, len(cards), flush=True)
            for card in cards:
                link = card.select_one("a.image-inner[href]")
                if not link:
                    yield None
                    continue
                target = urljoin(root, link["href"]).split("?")[0]
                if target in seen:
                    continue
                seen.add(target)
                img = link.select_one("img")
                price_box = card.select_one(".price") or card
                price = re.search(
                    r"([0-9.,]+[.,]\d{2})\s*(₺|TL|TRY|USD|EUR|GBP|[$€£])",
                    price_box.get_text(" ", strip=True),
                    re.I,
                )
                if not price or not img:
                    if page == 1 and card is cards[0]:
                        print(
                            "::warning::Eksik fiyat veya fotoğraf",
                            price_box.get_text(" ", strip=True)[:120],
                        )
                    yield None
                    continue
                digits = price[1]
                amount = float(re.sub("[.,]", "", digits[:-3]) + "." + digits[-2:])
                currency = {
                    "$": "USD",
                    "€": "EUR",
                    "£": "GBP",
                    "₺": "TRY",
                    "TL": "TRY",
                }.get(price[2].upper(), price[2].upper())
                original = amount
                if currency != "TRY":
                    if currency not in rates:
                        rates[currency] = fetch(
                            f"https://api.frankfurter.dev/v1/latest?base={currency}&symbols=TRY"
                        ).json()["rates"]["TRY"]
                    amount = round(amount * rates[currency], 2)
                sizes = [
                    s.get_text(strip=True)
                    for s in card.select("option:not([disabled])")
                ]
                title = img.get("alt") or link.get("title") or target.rsplit("/", 1)[-1]
                image = img.get("data-src") or img.get("src")
                p = product(
                    8,
                    title,
                    target,
                    urljoin(root, image) if image else None,
                    [(s, amount, None) for s in sizes or [None]],
                )
                if p:
                    normalize(p, category)
                    if currency == "USD":
                        p["price_usd"] = original
                yield p
            page += 1
