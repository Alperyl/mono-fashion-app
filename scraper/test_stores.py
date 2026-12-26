import unittest
from unittest.mock import patch


from stores import cut, product, ordered_sizes


class StoreTests(unittest.TestCase):
    def test_sizes(self):
        self.assertEqual(ordered_sizes(["L", "s", "m", "M"]), ["S", "M", "L"])

    def test_cut(self):
        for name in ("Baggy", "Oversize", "Boxy", "Regular"):
            self.assertEqual(cut(name + " Model"), name)

    @patch("stores.fetch")
    def test_variant_and_image_checks(self, fetch):
        args = (
            4,
            "Siyah Regular Pantolon",
            "https://manchcollection.com/products/test",
            "https://cdn.example.com/test.jpg",
            [("M", 900, False), ("L", 950, True)],
        )
        row = product(*args)
        self.assertEqual(row["sizes"], ["L"])
        self.assertEqual(row["price"], 950)
        self.assertTrue(row["in_stock"])
        fetch.assert_not_called()

    def test_missing_price(self):
        for price in (None, "", 0, "NaN"):
            self.assertIsNone(
                product(
                    4,
                    "Test",
                    "https://manchcollection.com/products/test",
                    "https://cdn.example.com/x.jpg",
                    [("M", price, True)],
                )
            )
