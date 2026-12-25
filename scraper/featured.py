"""Select only product cards explicitly placed on a storefront or new drop page."""

import re
from urllib.parse import urljoin, urlsplit, unquote
from bs4 import BeautifulSoup
from stores import fetch, STORES


def key(url):
    return unquote(urlsplit(url).path).rstrip("/").split("/")[-1]


def inspect(brand):
    root = "https://" + STORES[brand] + "/"
    soup = BeautifulSoup(fetch(root).content, "html.parser", from_encoding="utf-8")
    links = list(dict.fromkeys(a["href"] for a in soup.select("a[href]")))
    campaigns = [
        a
        for a in links
        if re.search("yeni|drop|new-|kombin|lookbook|takim|en-cok|best-seller", a, re.I)
    ]
    print(
        "::notice::",
        brand,
        campaigns[:12],
        [h.get_text(strip=True)[:45] for h in soup.select("h1,h2")][:10],
    )

    def cards(page):
        selector = {
            3: ".productItem a[href], a.detailLink[href], .productName a[href]",
            8: 'a[href*="/u/"]',
        }.get(brand, 'a[href*="/products/"]')
        return [key(a["href"]) for a in page.select(selector) if key(a["href"])]

    result = dict.fromkeys(cards(soup), root)
    for link in campaigns:
        url = urljoin(root, link)
        if urlsplit(url).hostname != STORES[brand] or not re.search(
            "yeni-gelen|new-drop|new-in|new-arrival|yeni-sezon|yeni-koleksiyon",
            link,
            re.I,
        ):
            continue
        try:
            result.update(
                dict.fromkeys(
                    cards(BeautifulSoup(fetch(url).content, "html.parser")), url
                )
            )
        except OSError:
            continue
        break
    print("::notice::", brand, len(result), "storefront cards", list(result)[:3])
    return result
