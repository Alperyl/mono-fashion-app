import unittest
from styling import alphabet, groups


class StylingTests(unittest.TestCase):
    def test_sort(self):
        names = ["Ümit", "İpek", "Çiçek", "Ilık", "Cem"]
        self.assertEqual(
            sorted(names, key=lambda title: alphabet(dict(title=title, id=title))),
            ["Cem", "Çiçek", "Ilık", "İpek", "Ümit"],
        )

    def test_neckline_and_cut(self):
        rows = [
            dict(
                id=i,
                brand=4,
                category="Sweatshirt",
                cut_type=fit,
                title=title,
                image_url="photo",
                product_url="url",
                in_stock=True,
            )
            for i, (title, fit) in enumerate(
                [
                    ("Z Kapüşonlu", "Boxy"),
                    ("A Kapüşonlu", "Boxy"),
                    ("Dik Yaka", "Boxy"),
                    ("Kapüşonlu", "Regular"),
                ]
            )
        ]
        self.assertEqual(
            [[p["id"] for p in group] for group in groups(rows).values()], [[1, 0]]
        )
