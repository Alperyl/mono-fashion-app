import json
import unittest
from pathlib import Path

from categorizer import categorize, normalize_tr
from normalize import normalize
from recategorize import reclassify


class TitleTests(unittest.TestCase):
    def test_turkish(self):
        self.assertEqual(normalize_tr("  IŞIK   İNDİRİM!! T_SHIRT  "), "ışık indirim t shırt")

    def test_accessories(self):
        for title in (
            "Siyah Kargo Çanta", "Baggy Denim Omuz Çantası", "Deri Bel Çantası",
            "Lebina Mini Bayan Sırt ÇantasıMC2425SY", "Denim Essential Premium Hobo Bag",
            "Erkek Pantolon Zinciri FT2547GM", "Triko Balıkçı Bere", "Denim Şapka",
            "Kargo Pantolon Kemeri", "Vintage Tekli Çorap", "Tişört Anahtarlık",
            "Urban Crossbody Backpack", "Klasik Güneş Gözlüğü", "Deri Kart Cüzdanı",
            "Siyah Atkı Eldiven Set", "Denim Baseball Cap", "Gümüş Yüzük",
        ):
            with self.subTest(title=title):
                self.assertEqual(categorize(title), "Aksesuar")

    def test_garments(self):
        cases = {
            "Kargo Şort": "Şort",
            "Oversize Kargo Pantolon": "Pantolon",
            "Triko Kazak": "Kazak / Triko",
            "Bermuda Şort": "Şort",
            "Heavyweight Boxy T-Shirt": "Tişört",
            "Half-Zip Sweatshirt": "Sweatshirt",
            "Eşofman Takımı": "Takım",
            "Deri Ceket": "Ceket / Mont",
            "Denim Gömlek": "Gömlek",
            "Denim Jort": "Şort",
            "Baggy Mavi Erkek Kargo Jean Şortolon": "Şort",
            "Denim Ceket": "Ceket / Mont",
            "Zincir Detaylı Baggy Kot Pantolon": "Pantolon",
            "Kapüşonlu Rüzgarlık": "Ceket / Mont",
            "Teknik Antrenman Pantalonu": "Pantolon",
            "Flanel Oduncu Overshirt": "Gömlek",
            "Uzun Kollu TİŞÖRT": "Tişört",
            "Baskılı TSHIRT": "Tişört",
            "Short Sleeve T-Shirt": "Tişört",
            "Acid Wash Sweat Shirt": "Sweatshirt",
            "Side Stripe Track Pants": "Eşofman",
            "Kargo Jogger Pantolon": "Eşofman",
            "Kombin Kontrast Yaka Worker Ceket Wide Leg Baggy Jean": "Takım",
            "Oversize Hoodie Set": "Takım",
            "Asset Logolu T-Shirt": "Tişört",
            "Offset Denim Jeans": "Pantolon",
            "Reset Fermuarlı Üst": "Sweatshirt",
            "Polo Yaka Triko": "Kazak / Triko",
            "Monte Alto Baskılı Tişört": "Tişört",
            "Cropped Basic": "Diğer",
        }
        for title, expected in cases.items():
            with self.subTest(title=title):
                self.assertEqual(categorize(title), expected)


class SignalTests(unittest.TestCase):
    def test_modifiers_require_support(self):
        for title in ("Kargo", "Cargo", "Denim", "Baggy", "Paraşüt", "Wide Leg", "Pileli"):
            with self.subTest(title=title):
                self.assertEqual(categorize(title), "Diğer")
                self.assertEqual(categorize(title, "Alt Giyim"), "Pantolon")
                self.assertEqual(categorize(title, url="/alt-giyim/model"), "Pantolon")
                self.assertEqual(categorize(title + " Hoodie", "Alt Giyim"), "Sweatshirt")

    def test_signal_order(self):
        self.assertEqual(categorize("Kargo Şort", "Çanta", url="/pants"), "Şort")
        self.assertEqual(categorize("Classic", "Gömlek", ["Şapka"], "/hoodie"), "Gömlek")
        self.assertEqual(categorize("Basic", category_path=["Kadın", "Triko"], url="/bag"), "Kazak / Triko")
        self.assertEqual(categorize("Urban", handle="bol-kesim-jean"), "Pantolon")
        self.assertEqual(categorize("Classic", url="/bel-%C3%A7antas%C4%B1"), "Aksesuar")
        self.assertEqual(categorize("Basic", url="https://bag.com/basic?q=pants#tee"), "Diğer")

    def test_no_description_tags_or_stale_category(self):
        product = {
            "title": "Urban", "brand": 3, "category": "Pantolon",
            "description": "Kargo pantolon ve çanta ile kombinleyin.",
        }
        normalize(product, [{"name": "Yeni", "description": "Çanta"}], tags=["Şort"])
        self.assertEqual(product["category"], "Diğer")

    def test_store_normalization(self):
        for brand in range(3, 10):
            with self.subTest(brand=brand):
                row = normalize({"title": "Urban", "brand": brand, "product_url": "/pants"})
                self.assertEqual(row["category"], "Pantolon")
                normalize(row, ["Üst Giyim", "Gömlek"])
                self.assertEqual(row["category"], "Gömlek")

    def test_migration_is_idempotent(self):
        row = {"title": "Denim Çanta", "category": "Pantolon", "price": 79}
        self.assertEqual(reclassify([row]), {("Pantolon", "Aksesuar"): 1})
        self.assertEqual(row, dict(title="Denim Çanta", category="Aksesuar", department="Aksesuar", price=79))
        self.assertEqual(reclassify([row]), {})

    def test_catalog_trousers(self):
        path = Path(__file__).resolve().parents[1] / "data/products.json"
        titles = [normalize_tr(p["title"]) for p in json.loads(path.read_bytes())
                  if p["category"] == "Pantolon"]
        self.assertTrue(titles)
        for word in ("çanta", "bere", "şapka", "kemer", "şort", "tişört", "hoodie", "ceket"):
            with self.subTest(word=word):
                self.assertEqual([t for t in titles if word in t], [])
