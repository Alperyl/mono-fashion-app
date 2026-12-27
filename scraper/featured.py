"""Only products in a store's named new-season, drop or bestseller collections."""

import re
from urllib.parse import urljoin, urlsplit, unquote

from bs4 import BeautifulSoup

from stores import fetch, STORES


def key(url):
    return unquote(urlsplit(url).path).rstrip("/").split("/")[-1]


def campaign(path):
    slug = key(path).lower()
    if re.fullmatch(
        r"(?:kadin-|erkek-)?yeni(?:-gelenler|-sezon|-koleksiyon)?|new-(?:in|arrival[s]?|season|drop)(?:-\d+)?",
        slug,
    ):
        return "Yeni sezon" if "drop" not in slug else "New Drop"
    if re.fullmatch(
        r"(?:haftanin-)?(?:en-)?cok-satanlar[i]?|best-?sellers?(?:-\d+)?|populer(?:-urunler)?|popular(?:-products)?",
        slug,
    ):
        return "Popüler"
    if re.fullmatch(r"(?:tumunu-gor-)?(?:f-?w|s-?s)\d{2}", slug):
        return "Yeni sezon"
    return None


def inspect(brand, read=None):
    read = read or fetch
    root = "https://" + STORES[brand] + "/"
    soup = BeautifulSoup(read(root).content, "html.parser", from_encoding="utf-8")
    campaigns = {}
    for a in soup.select("a[href]"):
        url = urljoin(root, a["href"]).split("#")[0]
        path = urlsplit(url)
        if (
            path.scheme != "https"
            or path.netloc != STORES[brand]
            or "/products/" in path.path
        ):
            continue
        kind = campaign(path.path)
        if kind:
            campaigns[url] = kind

    selector = {
        3: ".productItem a[href], a.detailLink[href], .productName a[href]",
        8: '.product-item a.image-inner[href*="/u/"]',
        9: 'a[href^="/"], a[href^="https://voidtr.com/"]',
    }.get(brand, 'a[href*="/products/"]')
    result = {}
    for url, kind in campaigns.items():
        try:
            page = BeautifulSoup(
                read(url).content, "html.parser", from_encoding="utf-8"
            )
        except OSError as exc:
            print("Vitrin okunamadı", url, exc)
            continue
        content = page.find("main") or page
        for section in content.select("header, footer, nav, product-recommendations"):
            section.decompose()
        for a in content.select(selector):
            slug = key(a["href"])
            if slug:
                result.setdefault(slug, (url, kind))
    print("Vitrin", brand, len(result), list(campaigns))
    return result
