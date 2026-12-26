import json
import unittest

from unittest.mock import patch
from types import SimpleNamespace

import requests

from sitemap import parse_voidtr, sitemap_records
from stores import SoldOut


class VoidtrTests(unittest.TestCase):
    def fixture(self, stock):
        url = "https://voidtr.com/boxy-ceket"
        small = {"id": "s", "name": "S"}
        large = {"id": "l", "name": "L"}
        black = {"id": "black", "name": "Siyah"}
        info = {
            "categories": [{"name": "Kadın Ceket"}],
            "variantTypes": [
                {"variantType": {"name": "Beden", "values": [small, large]}},
                {"variantType": {"name": "Renk", "values": [black]}},
            ],
            "variants": [
                {"id": "v1", "variantValues": [small, black]},
                {"id": "v2", "variantValues": [large, black]},
            ],
        }
        schema = {
            "@type": "Product",
            "name": "Boxy Ceket",
            "image": ["https://voidtr.com/images/x/image_1080.webp"],
            "offers": [
                {
                    "url": url + "?vid=v2",
                    "availability": stock,
                    "price": "720.50",
                    "priceCurrency": "TRY",
                },
                {"url": url + "?vid=v1", "availability": "OutOfStock", "price": "600"},
            ],
        }
        html = (
            '<script type="application/ld+json">'
            + json.dumps(schema)
            + "</script><script>window.__IKAS_DATA__ = "
            + json.dumps({"pageSpecificData": info})
            + ";</script>"
        )
        return parse_voidtr(url, html)

    def test_offer_order_does_not_change_size(self):
        row = self.fixture("https://schema.org/InStock")
        self.assertEqual((row["brand"], row["price"], row["sizes"]), (9, 720.5, ["L"]))
        self.assertEqual((row["color"], row["gender"]), ("Siyah", "Kadın"))
        self.assertEqual(row["product_url"], "https://voidtr.com/boxy-ceket")

    def test_sold_out(self):
        with self.assertRaises(SoldOut):
            self.fixture("https://schema.org/OutOfStock")

    @patch(
        "sitemap.sitemap_urls",
        return_value=["https://voidtr.com/loop", "https://voidtr.com/good"],
    )
    @patch("sitemap.fetch")
    @patch("sitemap.parse_voidtr", return_value={"id": "test"})
    def test_redirect_loop_does_not_drop_other_products(self, parse, fetch, urls):
        def read(url):
            if url.endswith("/loop"):
                raise requests.TooManyRedirects()
            return SimpleNamespace(content=b"good")

        fetch.side_effect = read
        self.assertEqual(list(sitemap_records(9)), [None, {"id": "test"}])
