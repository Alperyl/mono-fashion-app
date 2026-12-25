"""Shared catalog taxonomy for imports and bundled data."""

import re

TYPES = {
    "Takım": "takim|tracksuit",
    "Eşofman": "esofman|jogger|sweatpant",
    "Sweatshirt": "sweat(?!pant)|hoodie|kapusonlu ust",
    "Tişört": r"tisort|t-shirt|t shirt|tshirt|tee\b|long[ -]sleeve",
    "Ceket / Mont": "ceket|mont|kaban|parka|jacket|trenckot",
    "Pantolon": "pantolon|kot$|jean|denim|trouser|pants",
    "Kazak / Triko": "kazak|triko|hirka|suveter|knit",
    "Gömlek": "gomlek|shirt",
    "Şort": "sort|shorts",
    "Aksesuar": "bere|aksesuar|kolye|sapka|bileklik|kemer|canta|yuzuk|gozluk|corap",
}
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
        if table is TYPES and re.search(r"\b(takim|tracksuit)\b", text):
            return "Takım"
        hits = [
            (m.start(), key)
            for key, pattern in table.items()
            if (
                m := re.search(
                    r"\b(?:" + pattern + r")" + (r"\b" if table is COLORS else ""), text
                )
            )
        ]
        if hits:
            return min(hits)[1]
    return "Diğer"


def normalize(p, collection="", tags="", variant=""):
    title = p["title"]
    p["category"] = match(TYPES, title, collection, p.get("category", ""))
    p["department"] = {
        "Takım": "Takım",
        "Eşofman": "Alt Giyim",
        "Pantolon": "Alt Giyim",
        "Şort": "Alt Giyim",
        "Aksesuar": "Aksesuar",
        "Ceket / Mont": "Dış Giyim",
    }.get(p["category"], "Üst Giyim")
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
