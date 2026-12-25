"""Refresh a bounded selection from the two public men's storefronts."""

import hashlib
import json
import re
import time
from datetime import date
from io import BytesIO
from urllib.parse import urljoin, urlsplit

import requests
from bs4 import BeautifulSoup
from PIL import Image

from normalize import normalize
from catalog import DATA

STORES = {
    3: "www.flawwears.com",
    4: "manchcollection.com",
    5: "atestudiostr.com",
    6: "giesto.com",
    7: "www.fakemood.com",
    8: "www.aksesuarix.com",
}
session = requests.Session()
session.headers.update(
    {
        "User-Agent": "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36",
        "Accept-Language": "tr-TR,tr;q=0.9",
    }
)


def fetch(url):
    time.sleep(0.35)
    response = session.get(url, timeout=18)
    response.raise_for_status()
    return response


def classify(title):
    text = title.lower().replace("ı", "i").replace("̇", "")
    if re.search("kadin|bayan|çocuk", text):
        return None
    if re.search("pantolon|jean|eşofman alti|jogger", text):
        return "Alt Giyim"
    if re.search("sweat|hoodie|tişört|t-shirt|tisort|gömlek|kazak|triko", text):
        return "Üst Giyim"
    return None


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


def product(brand, title, url, image, variants):
    if urlsplit(url).hostname.removeprefix("www.") != STORES[brand].removeprefix(
        "www."
    ):
        return None
    if not url.startswith("https://") or not image.startswith("https://"):
        return None
    variants = [
        (str(s).strip(), float(p), stock)
        for s, p, stock in variants
        if s and s != "Default Title" and p and isinstance(stock, bool)
    ]
    if not variants:
        return None
    available = [v for v in variants if v[2]]
    selected = available or variants
    with Image.open(BytesIO(fetch(image).content)) as photo:
        if max(photo.size) < 600 or photo.format not in ("JPEG", "PNG", "WEBP"):
            return None
        photo.verify()
    return normalize(
        dict(
            id=f"{brand}-" + hashlib.sha256(url.encode()).hexdigest()[:16],
            title=title,
            brand=brand,
            category=classify(title),
            cut_type=cut(title),
            fabric="Belirtilmemiş",
            gsm=None,
            image_url=image,
            product_url=url,
            price=min(v[1] for v in selected),
            sizes=ordered_sizes(v[0] for v in selected),
            in_stock=bool(available),
            added_at=date.today().isoformat(),
        )
    )


def shopify(row, brand=4):
    url = "https://" + STORES[brand] + "/products/" + row["handle"]
    response = fetch(url)
    from urllib.parse import unquote

    if unquote(urlsplit(response.url).path) != urlsplit(url).path:
        return None
    index = next(
        (
            o["position"]
            for o in row["options"]
            if o["name"].lower() in ("beden", "size")
        ),
        1,
    )
    variants = [
        (v[f"option{index}"], v["price"], v["available"]) for v in row["variants"]
    ]
    p = product(brand, row["title"], response.url, row["images"][0]["src"], variants)
    if p:
        color = next(
            (
                o["values"][0]
                for o in row["options"]
                if o["name"].lower() in ("renk", "color")
            ),
            "",
        )
        return normalize(p, row.get("product_type", ""), row.get("tags", []), color)


def flaw(featured=()):
    root = "https://www.flawwears.com/"
    seen = set()
    for slug in featured:
        url = root + slug
        if url not in seen:
            seen.add(url)
            yield url
    groups = []
    for path in ("erkek-pantolon", "erkek/ust-giyim/sweatshirt", "erkek-tisort"):
        soup = BeautifulSoup(
            fetch(root + path).content, "html.parser", from_encoding="utf-8"
        )
        group = []
        for a in soup.select(
            ".productItem a[href], a.detailLink[href], .productName a[href]"
        ):
            url = urljoin(root, a["href"]).split("?")[0].split("#")[0]
            if urlsplit(url).hostname == STORES[3] and url not in seen:
                group.append(url)
                seen.add(url)
        groups.append(group)
    for i in range(18):
        for group in groups:
            if len(group) > i:
                yield group[i]


def ticimax(url):
    soup = BeautifulSoup(fetch(url).content, "html.parser", from_encoding="utf-8")
    for script in soup.select('script[type="application/ld+json"]'):
        group = json.loads(script.get_text(), strict=False)
        if not isinstance(group, dict) or not group.get("hasVariant"):
            continue
        variants = []
        for v in group["hasVariant"]:
            offer = v["offers"]
            if isinstance(offer, list):
                offer = offer[0]
            stock = offer.get("availability", "").split("/")[-1]
            if (
                stock in ("InStock", "OutOfStock", "SoldOut")
                and offer.get("priceCurrency") == "TRY"
            ):
                variants.append((v.get("size"), offer["price"], stock == "InStock"))
        if not variants:
            print(
                "::warning::Variant fields",
                list(group["hasVariant"][0]),
                list(offer),
                stock,
            )
        p = product(3, group["name"], group["url"], group["image"][0], variants)
        if p:
            return normalize(
                p, group.get("category", ""), variant=group.get("color", "")
            )


def collect(source, adapter):
    rows = {}
    for i, candidate in enumerate(source):
        if i >= 70:
            break
        try:
            p = adapter(candidate)
            if p:
                rows[p["id"]] = p
        except (
            requests.RequestException,
            ValueError,
            KeyError,
            IndexError,
            TypeError,
            OSError,
        ) as exc:
            if i < 4:
                print(
                    "::warning::", adapter.__name__, type(exc).__name__, str(exc)[:120]
                )
        if len(rows) >= 45:
            break
    return list(rows.values())


def main():
    path = DATA / "products.json"
    old = json.loads(path.read_text())
    dates = {p["id"]: p["added_at"] for p in old}
    rows = []
    for brand, source, adapter in [(3, flaw, ticimax)]:
        from featured import inspect, key

        try:
            featured = inspect(brand)
            items = collect(source(featured), adapter)
            for p in items:
                p["featured_source"] = featured.get(key(p["product_url"]))
        except (requests.RequestException, ValueError, KeyError) as exc:
            print("::warning::", str(exc)[:140])
            items = []
        print("::notice::", source.__name__, len(items), "verified")
        previous = [p for p in old if p["brand"] == brand]
        if len(items) < 3:
            print("::warning::", source.__name__, "retaining prior records")
            items = previous
        for p in items:
            p["added_at"] = dates.get(p["id"], p["added_at"])
        rows.extend(items)
    rows.extend(p for p in old if p["brand"] != 3)
    if not any(p.get("product_url") for p in rows):
        raise RuntimeError("Doğrulanmış ürün yok")
    path.write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
