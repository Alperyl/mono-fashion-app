import unittest
from types import SimpleNamespace
from unittest.mock import patch
from featured import campaign, inspect


class FeaturedTests(unittest.TestCase):
    def test_collections(self):
        for url in [
            "/collections/cok-satanlar",
            "/new-drop",
            "/fw27",
            "/kadin-yeni",
            "/collections/new-in",
            "/haftanin-en-cok-satanlari",
        ]:
            self.assertIsNotNone(campaign(url))
        for url in ["/", "/yeni-uye", "/collections/tum-urunler", "/pages/iletisim"]:
            self.assertIsNone(campaign(url))

    @patch("featured.fetch")
    def test_only_named_collections(self, fetch):
        fetch.side_effect = [
            SimpleNamespace(content=page.encode())
            for page in [
                '<a href="/products/ordinary"></a><a href="/collections/new-in"></a><a href="/collections/bestsellers"></a>',
                '<main><a href="/products/a"></a></main><footer><a href="/products/other"></a></footer>',
                '<a href="/products/b"></a><a href="/products/a"></a>',
            ]
        ]
        result = inspect(7)
        self.assertEqual(set(result), {"a", "b"})
        self.assertEqual(result["b"][1], "Popüler")
