"""Offline migration: python -m scraper.recategorize [--dry-run]."""

import argparse
from collections import Counter
import json

if __package__:
    from .catalog import DATA, bundle, validate
    from .categorizer import TYPES, assign_category, normalize_tr
    from .styling import build
else:
    from catalog import DATA, bundle, validate
    from categorizer import TYPES, assign_category, normalize_tr
    from styling import build


def reclassify(products):
    transitions = Counter()
    for product in products:
        old = product["category"]
        assign_category(product)
        if old != product["category"]:
            transitions[old, product["category"]] += 1
    return transitions


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="Report without writing files")
    args = parser.parse_args()
    products = json.loads((DATA / "products.json").read_bytes())
    brands = json.loads((DATA / "brands.json").read_bytes())
    transitions = reclassify(products)
    print(f"Kategori değişikliği: {sum(transitions.values())} / {len(products)}")
    for (old, new), count in transitions.most_common():
        print(f"{old} -> {new}: {count}")
    counts = Counter(p["category"] for p in products)
    for name in TYPES:
        print(f"{name}: {counts[name]}")

    trousers = [normalize_tr(p["title"]) for p in products if p["category"] == "Pantolon"]
    for word in ("çanta", "bere", "şapka", "kemer", "şort", "tişört", "hoodie", "ceket"):
        print(f"Pantolon / {word}: {sum(word in title for title in trousers)}")

    # Both build and validate derive styling traits in place. Keep those writes
    # off the original rows: this migration owns only category and department.
    rows = [p.copy() for p in products]
    outfits = build(rows)
    if len(outfits) < 8:
        raise ValueError("Yeterli eşleşme yok, önceki katalog korunuyor")
    validate(brands, rows, outfits)
    if args.dry_run:
        return
    (DATA / "outfits.json").write_text(
        json.dumps(outfits, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )
    bundle(products)


if __name__ == "__main__":
    main()
