"""Shared catalog taxonomy for imports and bundled data."""

import re

if __package__:
    from .categorizer import assign_category
else:
    from categorizer import assign_category

COLORS = {
    "Lacivert": "lacivert|koyulaci|navy|laci",
    "Siyah": "siyah|black",
    "Beyaz": "beyaz|white|ekru|ecru",
    "Gri": "gri|grey|gray|antrasit|fume",
    "Bej": "bej|beige|tas|krem|cream",
    "Kahverengi": "kahverengi|kahve|brown|aci kahve|taba",
    "Haki": "haki|khaki|kamuflaj",
    "Bordo": "bordo|burgundy",
    "Mavi": "mavi|blue",
    "Yeşil": "yesil|green",
    "Kırmızı": "kirmizi|red",
    "Pembe": "pembe|pink",
    "Mor": "mor|purple",
    "Sarı": "sari|yellow",
    "Turuncu": "turuncu|orange",
}


def fold(value):
    return (
        str(value).lower().replace("̇", "").translate(str.maketrans("ıüöçşğ", "iuocsg"))
    )


def match(table, *values):
    for value in values:
        text = fold(value)
        hits = [
            (m.start(), key)
            for key, pattern in table.items()
            if (m := re.search(r"\b(?:" + pattern + r")\b", text))
        ]
        if hits:
            return min(hits)[1]
    return "Diğer"


def normalize(p, collection="", tags="", variant=""):
    title = p["title"]
    assign_category(p, collection)
    p["color"] = match(COLORS, title, variant, p.get("color", ""), tags)
    text = fold(f"{title} {collection} {tags}")
    p["gender"] = (
        "Unisex"
        if "unisex" in text
        else (
            "Kadın"
            if re.search(r"\b(kadin|women|bayan)", text)
            else (
                "Erkek"
                if p["brand"] in (3, 4, 6) or re.search(r"\b(erkek|men)\b", text)
                else p.get("gender", "Unisex")
            )
        )
    )
    return p
