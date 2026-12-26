"""Build ready looks only from verified in-stock pieces, keeping alternatives stable."""

import re
import json
from collections import defaultdict
from pathlib import Path
from normalize import fold

DATA = Path(__file__).resolve().parents[1] / "data"
ALPHABET = " abcçdefgğhıijklmnoöprsştuüvyz"


def alphabet(p):
    text = p["title"].replace("I", "ı").replace("İ", "i").lower()
    text = re.sub(r"^[^a-zçğıöşü]+", "", text)
    return (
        tuple(ALPHABET.index(c) if c in ALPHABET else 50 + ord(c) for c in text),
        p["id"],
    )


def traits(p):
    text = fold(p["title"])
    if p["category"] == "Takım":
        p["department"] = "Takım"
    neck = next(
        (
            name
            for term, name in [
                ("polo", "Polo yaka"),
                ("bisiklet", "Bisiklet yaka"),
                ("v yaka", "V yaka"),
                ("kapuson|hoodie", "Kapüşonlu"),
                ("half zip|yarim fermuar", "Yarım fermuarlı"),
                ("dik yaka", "Dik yaka"),
                ("balikci", "Balıkçı yaka"),
                ("acik yaka", "Açık yaka"),
                ("hakim yaka", "Hakim yaka"),
                ("gomlek yaka", "Gömlek yaka"),
            ]
            if re.search(term, text)
        ),
        "",
    )
    cut = p["cut_type"] or next(
        (
            name
            for term, name in [
                ("bootcut", "Bootcut"),
                ("flared", "Flared"),
                ("slim", "Slim"),
                ("wide leg|genis paca", "Wide"),
                ("crop", "Cropped"),
                ("boyfriend", "Boyfriend"),
                ("balon|barrel", "Balloon"),
                ("bol kesim", "Baggy"),
            ]
            if re.search(term, text)
        ),
        "",
    )
    kind = next(
        (
            name
            for term, name in [
                ("kargo", "Kargo"),
                ("jean|kot|denim", "Denim"),
                ("pileli", "Pileli"),
                ("keten", "Keten"),
                ("deri", "Deri"),
                ("kase", "Kaşe"),
                ("orgu", "Örgü"),
                ("fermuar|zip", "Fermuarlı"),
                ("sisme", "Şişme"),
                ("cizgili", "Çizgili"),
                ("ekose", "Ekose"),
            ]
            if re.search(term, text)
        ),
        "",
    )
    p.update(neckline=neck, fit=cut, detail=kind)
    return p["category"], cut, neck, kind


def groups(products):
    buckets = defaultdict(list)
    for p in products:
        shape = traits(p)
        if p.get("image_url") and p.get("product_url") and p["in_stock"]:
            buckets[shape].append(p)
    return {k: sorted(v, key=alphabet) for k, v in buckets.items() if len(v) > 1}


def build(products):
    choices = groups(products)
    by_type = defaultdict(list)
    for key, rows in choices.items():
        by_type[key[0]].append(key)
    for keys in by_type.values():
        keys.sort(key=lambda k: (-sum(bool(x) for x in k), -len(choices[k]), k))
    recipes = [
        (
            "Şehir molası",
            "Sweatshirt",
            "Pantolon",
            "Yumuşak üstü pantolonun belirgin paça çizgisiyle dengele.",
        ),
        (
            "Sakin pazar",
            "Sweatshirt",
            "Eşofman",
            "Benzer dokularla rahat bir takım kur. Ayakkabıda sade bir ton seç.",
        ),
        (
            "Galeri günü",
            "Gömlek",
            "Pantolon",
            "Gömleğin önünü hafifçe içeri alarak bel çizgisini belirginleştir.",
        ),
        (
            "Sahil yolu",
            "Tişört",
            "Pantolon",
            "Tişörtün kolunu tek kat kıvırarak sade kesime hareket kat.",
        ),
        (
            "Serin akşam",
            "Kazak / Triko",
            "Pantolon",
            "Trikonun dokusunu öne çıkarmak için kemeri ve ayakkabıyı aynı tonda tut.",
        ),
        (
            "Gece hattı",
            "Ceket / Mont",
            "Pantolon",
            "Ceketi açık bırakıp boyuna bir çizgi oluştur. İçine düz bir tişört seç.",
        ),
        (
            "Hafta sonu",
            "Tişört",
            "Eşofman",
            "Yumuşak alt parçayı sade bir üst ve spor ayakkabıyla tamamla.",
        ),
        (
            "Yaz rotası",
            "Tişört",
            "Şort",
            "Kısa paçanın yarattığı boşluğu sade bir spor ayakkabıyla koru.",
        ),
        (
            "Katmanlar",
            "Gömlek",
            "Pantolon",
            "Gömleği ince bir iç katman üzerine açık giyerek iki farklı uzunluk oluştur.",
        ),
    ]
    names = [
        "Kampüs yolu",
        "Güne yavaş başla",
        "Sergi açılışı",
        "Marina",
        "Kahve arası",
        "Film gecesi",
        "Kaykay parkı",
        "Gün batımı",
        "Açık hava",
        "Şehir turu",
        "Pazar kahvesi",
        "Ortak çalışma",
        "Kıyı şeridi",
        "Soğuk sabah",
        "Akşamüstü",
        "Spor sonrası",
        "Tatil günü",
        "Konser çıkışı",
    ]
    result = []
    seen = set()
    usage = defaultdict(int)
    for turn in range(8):
        for n, (name, top, bottom, note) in enumerate(recipes):
            a, b = by_type[top], by_type[bottom]
            if not a or not b:
                continue
            # Rotate silhouettes before reusing a cover in another outfit.
            pair = min(
                ((x, y) for x in a for y in b if (x, y) not in seen),
                key=lambda xy: usage[xy[0]] + usage[xy[1]],
                default=None,
            )
            if not pair:
                continue
            seen.add(pair)
            for shape in pair:
                usage[shape] += 1
            options = [[p["id"] for p in choices[k]] for k in pair]
            if turn in (1, 2):
                name = names[(turn - 1) * len(recipes) + n]
            elif turn > 2:
                name += f" · {turn+1}"
            result.append(
                dict(
                    title=name,
                    note=note,
                    items=[ids[0] for ids in options],
                    options=options,
                )
            )
            if len(result) == 24:
                return result
    return result


if __name__ == "__main__":
    products = json.loads((DATA / "products.json").read_text())
    for item in products:
        item.pop("rate_date", None)
        item.pop("url", None)  # Legacy samples use the link from brands.json.
    outfits = build(products)
    if len(outfits) < 8:
        raise ValueError("Yeterli eşleşme yok, önceki katalog korunuyor")
    for name, rows in [("products", products), ("outfits", outfits)]:
        (DATA / f"{name}.json").write_text(
            json.dumps(
                rows,
                ensure_ascii=False,
                separators=(",", ":") if len(products) > 1000 else None,
                indent=None if len(products) > 1000 else 2,
            )
            + "\n"
        )
