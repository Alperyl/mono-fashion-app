"""Refresh complete feeds. Never publish a half-read shop on a network error."""

import json
import sys
from concurrent.futures import ThreadPoolExecutor
from stores import DATA, STORES, SoldOut, shopify, shopify_pages
from featured import inspect, key

HEADER = "Mağaza Adı | Bulunan Ham Ürün | Elenen (Stoksuz/Hatalı) | Kaydedilen Ürün"


def collect(brand, candidates, parse, featured):
    rows = {}
    total = sold = invalid = 0
    for candidate in candidates:
        total += 1
        try:
            item = parse(candidate)
        except SoldOut:
            sold += 1
            continue
        except (ValueError, IndexError, KeyError, TypeError) as e:
            print(brand, "veri hatası", str(e)[:100])
            item = None
        if not item or item["id"] in rows:
            invalid += 1
            continue
        placement = featured.get(key(item["product_url"]))
        if placement:
            item["featured_source"], item["featured_kind"] = placement
        rows[item["id"]] = item
    if not total or invalid == total:
        raise ValueError("Ürün kaynağı okunamadı")
    names = json.loads((DATA / "brands.json").read_text())
    name = next(b["name"] for b in names if b["id"] == brand)
    print(
        f"::notice::{name} | {total} | {sold+invalid} ({sold}/{invalid}) | {len(rows)}"
    )
    return list(rows.values())


def scan(brand):
    if brand == 8:
        from aksesuarix import turkey_reader
        from sitemap import accessories, decode

        with turkey_reader() as read:
            try:
                featured = inspect(brand, read)
            except OSError:
                featured = {}
            return collect(brand, accessories(read), decode, featured)

    try:
        featured = inspect(brand)
    except OSError:
        featured = {}
    if brand in (3, 9):
        from sitemap import sitemap_records, decode

        return collect(
            brand,
            sitemap_records(brand),
            decode,
            featured,
        )
    return collect(
        brand, shopify_pages(brand), lambda row: shopify(row, brand), featured
    )


def refresh(brands):
    path = DATA / "products.json"
    old = json.loads(path.read_text())
    dates = {p["id"]: p["added_at"] for p in old}
    print(HEADER, flush=True)
    failed = []
    with ThreadPoolExecutor(len(brands)) as pool:
        jobs = {brand: pool.submit(scan, brand) for brand in brands}
        for brand, job in jobs.items():
            try:
                items = job.result()
            except Exception as exc:
                print(
                    f"::warning::{brand} tarama tamamlanamadı, önceki kayıtlar korundu: {exc}"
                )
                failed.append(brand)
                continue
            for p in items:
                p["added_at"] = dates.get(p["id"], p["added_at"])
            old = items + [
                p for p in old if p["brand"] != brand or not p.get("product_url")
            ]
    if len(failed) == len(brands):
        raise RuntimeError("Tüm mağazalar başarısız")
    path.write_text(json.dumps(old, ensure_ascii=False, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    refresh([int(x) for x in sys.argv[1:]] or list(STORES))
