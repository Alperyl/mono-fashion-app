"""Validate and bundle the MONO feed."""

import argparse
from distribution import publish
import json
from normalize import COLORS, TYPES
from pathlib import Path
from shutil import copyfile

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"


def validate(brands, products, outfits):
    def require(condition, message):
        if not condition:
            raise ValueError(message)

    names = {b["id"]: b["name"] for b in brands}
    require(len(names) == len(brands), "Markalar eksik veya yinelenmiş")
    ids = {p["id"] for p in products}
    require(len(ids) == len(products), "Ürün kodları benzersiz olmalı")
    require(set(names) == {p["brand"] for p in products}, "Marka eşleşmesi hatalı")
    cuts = {
        "Straight",
        "Bootcut",
        "Flared",
        "Balloon",
        "Baggy",
        "Super Baggy",
        "Cropped Boxy",
        "Oversize",
        "Relaxed",
    }
    require(
        cuts
        <= {p["cut_type"] for p in products if p["cut_type"]}
        <= cuts | {"Regular", "Boxy"},
        "Kesimleri kontrol et",
    )
    require(
        {"Üst Giyim", "Alt Giyim", "Dış Giyim", "Aksesuar"}
        <= {p["department"] for p in products if names[p["brand"]] == "Aksesuarix"},
        "Aksesuarix kategorileri eksik",
    )
    for p in products:
        require(
            p["category"] in {*TYPES, "Diğer"}
            and p["color"] in {*COLORS, "Diğer"}
            and p["gender"] in ("Erkek", "Kadın", "Unisex"),
            p["id"],
        )
        if p["brand"] in (3, 4):
            domain = {3: "www.flawwears.com", 4: "manchcollection.com"}[p["brand"]]
            require(
                p["product_url"].startswith(f"https://{domain}/")
                and p["image_url"].startswith("https://"),
                p["id"],
            )
        require(
            p["sizes"]
            and p["price"] > 0
            and (p.get("gsm") is None or p["gsm"] > 0)
            and isinstance(p["in_stock"], bool),
            p["id"],
        )
    require(outfits, "Kombin bulunamadı")
    from styling import groups

    buckets = groups(products)
    expected = {rows[0]["id"]: [p["id"] for p in rows] for rows in buckets.values()}
    require(
        any(p.get("featured_source") and p["in_stock"] for p in products), "Vitrin boş"
    )
    for outfit in outfits:
        require(len(outfit["items"]) == len(outfit["options"]) == 2, outfit["title"])
        for key, choices in zip(outfit["items"], outfit["options"]):
            require(expected.get(key) == choices, outfit["title"])
    print(
        f"{len(names)} marka, {len(products)} ürün, {len(outfits)} kombin doğrulandı."
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle", action="store_true")
    args = parser.parse_args()
    files = [DATA / f"{key}.json" for key in ("brands", "products", "outfits")]
    validate(*(json.loads(path.read_text(encoding="utf8")) for path in files))
    if args.bundle:
        # Validation computes traits in memory. Preserve the original product fields.
        publish(DATA, json.loads(files[1].read_bytes()))
        destination = ROOT / "mobile/assets"
        destination.mkdir(exist_ok=True)
        for path in files:
            copyfile(path, destination / path.name)


if __name__ == "__main__":
    main()
