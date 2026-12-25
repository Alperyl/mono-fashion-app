"""Refresh the Shopify stores from their public product collections."""

import json
from concurrent.futures import ThreadPoolExecutor
from bs4 import BeautifulSoup
from stores import DATA, STORES, shopify, fetch
from featured import inspect, key
from normalize import match, TYPES


def selection(brand):
    items = []
    try:
        featured = inspect(brand)
        products = fetch(
            "https://" + STORES[brand] + "/products.json?limit=250"
        ).json()["products"]
        products.sort(key=lambda p: p["handle"] not in featured)
        print(
            "::notice::",
            brand,
            "sets",
            [p["title"] for p in products if "takım" in p["title"].lower()][:5],
        )
        for row in products[:110]:
            if (
                not row.get("images")
                or match(TYPES, row["title"], row.get("product_type")) == "Diğer"
            ):
                continue
            try:
                p = shopify(row, brand)
                if p and p["category"] != "Diğer":
                    p["featured_source"] = featured.get(key(p["product_url"]))
                    items.append(p)
            except (ValueError, KeyError, TypeError, IndexError, OSError) as e:
                if not items:
                    print("::warning::", brand, str(e)[:100])
            if len(items) >= 65:
                break
    except (ValueError, KeyError, OSError) as e:
        print("::warning::", brand, str(e)[:100])
    print("::notice::", brand, len(items), "verified")
    return items


def refresh():
    path = DATA / "products.json"
    old = json.loads(path.read_text())
    dates = {p["id"]: p["added_at"] for p in old}
    with ThreadPoolExecutor(4) as pool:
        for brand, items in zip([4, 5, 6, 7], pool.map(selection, [4, 5, 6, 7])):
            if len(items) < 3:
                continue
            for p in items:
                p["added_at"] = dates.get(p["id"], p["added_at"])
            old = items + [
                p for p in old if p["brand"] != brand or not p.get("product_url")
            ]
    path.write_text(json.dumps(old, ensure_ascii=False, indent=2) + "\n")


def accessories():
    import re
    import time
    from stores import product

    root = "https://www.aksesuarix.com"
    listing = BeautifulSoup(fetch(root + "/erkek").content, "html.parser")
    urls = list(
        dict.fromkeys(
            a["href"].split("?")[0]
            for a in listing.select("a[href]")
            if a["href"].startswith(root + "/u/")
            and re.search("esofman|pantolon|sweatshirt|tisort|ceket|gomlek", a["href"])
        )
    )
    print("::notice::", len(urls), "Aksesuarix links")
    items = []
    for url in urls[:4]:
        time.sleep(30)
        try:
            soup = BeautifulSoup(fetch(url).content, "html.parser")
            for script in soup.select('script[type="application/ld+json"]'):
                row = json.loads(script.get_text())
                if row.get("@type") != "Product":
                    continue
                offer = row["offers"]
                currency = offer["priceCurrency"]
                price = float(offer["price"])
                if currency == "USD":
                    rate = fetch(
                        "https://api.frankfurter.dev/v1/latest?base=USD&symbols=TRY"
                    ).json()
                    price = round(price * rate["rates"]["TRY"], 2)
                elif currency != "TRY":
                    continue
                sizes = [
                    o.get_text(strip=True).upper()
                    for o in soup.select("option:not([disabled])")
                    if re.fullmatch(
                        r"X{0,3}[SL]|M|[23][0-9]|4[0-8]", o.get_text(strip=True).upper()
                    )
                ]
                p = product(
                    8,
                    row["name"],
                    url,
                    row["image"],
                    [
                        (s, price, offer["availability"].endswith("InStock"))
                        for s in sizes
                    ],
                )
                if p:
                    if currency == "USD":
                        p.update(
                            price_usd=float(offer["price"]), rate_date=rate["date"]
                        )
                    items.append(p)
                print("::notice::", currency, len(sizes), bool(p))
        except (ValueError, KeyError, TypeError, OSError) as exc:
            print("::warning::", str(exc)[:150])
    if items:
        path = DATA / "products.json"
        old = json.loads(path.read_text())
        dates = {p["id"]: p["added_at"] for p in old}
        for p in items:
            p["added_at"] = dates.get(p["id"], p["added_at"])
        rows = items + [p for p in old if p["brand"] != 8 or not p.get("product_url")]
        path.write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    refresh()
    try:
        accessories()
    except (ValueError, KeyError, OSError) as exc:
        print("::warning::", str(exc)[:150])
