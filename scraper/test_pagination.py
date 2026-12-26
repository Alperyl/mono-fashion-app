import json
import unittest
from types import SimpleNamespace
from unittest.mock import Mock, patch

from sitemap import parse_detail, sitemap_urls, accessories
from stores import SoldOut, product, shopify, shopify_pages
from sources import collect


class FeedTests(unittest.TestCase):
    @patch("stores.fetch")
    def test_paging_stops_only_on_empty(self, get):
        def page(ids):
            return Mock(json=lambda: {"products": [{"id": i} for i in ids]})

        get.side_effect = [page(range(250)), page([249, 250]), page([251]), page([])]
        self.assertEqual(len(list(shopify_pages(4))), 252)
        self.assertEqual(
            [c.args[0] for c in get.call_args_list],
            [
                f"https://manchcollection.com/products.json?limit=250&page={n}"
                for n in range(1, 5)
            ],
        )

    @patch("stores.fetch")
    def test_repeated_page_is_not_a_success(self, get):
        get.return_value.json.return_value = {"products": [{"id": 1}]}
        with self.assertRaisesRegex(ValueError, "Repeated page"):
            list(shopify_pages(5))

    def test_unknown_values_are_not_sold_out(self):
        row = {
            "title": "Mono",
            "handle": "x",
            "variants": [{"price": "20", "available": False}, {"price": "21"}],
            "images": [{"src": "https://example.org/1.jpg"}],
        }
        item = shopify(row, 5)
        self.assertEqual(
            (item["color"], item["category"], item["price"]), ("Diğer", "Diğer", 21)
        )
        row["variants"][1]["available"] = False
        with self.assertRaises(SoldOut):
            shopify(row, 5)

    def test_sitemap_index_and_deduplication(self):
        root = "https://www.flawwears.com/"
        pages = {
            root
            + "sitemap.xml": '<sitemapindex xmlns="urn:sm"><sitemap><loc>'
            + root
            + "sitemap_products.xml</loc></sitemap><sitemap><loc>"
            + root
            + "categories.xml</loc></sitemap></sitemapindex>",
            root
            + "sitemap_products.xml": "<urlset>"
            + "".join(f"<url><loc>{root}{i}</loc></url>" for i in [1, 2, 2])
            + "</urlset>",
        }
        self.assertEqual(
            list(
                sitemap_urls(
                    root + "sitemap.xml",
                    lambda u: SimpleNamespace(content=pages[u].encode()),
                )
            ),
            [root + "1", root + "2"],
        )

    def test_ticimax_variants(self):
        data = {
            "@type": "ProductGroup",
            "name": "Ceket",
            "image": ["https://example.org/p.webp"],
            "hasVariant": [
                {
                    "size": "M",
                    "offers": {
                        "price": 500,
                        "availability": "https://schema.org/OutOfStock",
                    },
                },
                {
                    "size": "L",
                    "offers": [
                        {"price": 550, "availability": "https://schema.org/InStock"}
                    ],
                },
            ],
        }
        p = parse_detail(
            "https://www.flawwears.com/ceket",
            '<script type="application/ld+json">' + json.dumps(data) + "</script>",
        )
        self.assertEqual((p["price"], p["sizes"]), (550, ["L"]))

    @patch("sitemap.fetch")
    def test_category_pages(self, get):
        def response(i):
            html = f'<a href="/erkek?sayfa=2"></a><div class="product-item" data-id="{i}"><a class="image-inner" href="/u/{i}/item"><img data-src="//cdn.example.com/i.jpg" alt="Test"></a>1.259,95 ₺</div>'
            return SimpleNamespace(content=html.encode())

        get.side_effect = [response(1), response(2), response(2)]
        self.assertEqual([p["price"] for p in accessories()], [1259.95, 1259.95])

    @patch("sitemap.fetch")
    def test_discounted_usd_listing(self, get):
        card = SimpleNamespace(content=b"""
            <div class="product-item" data-id="123">
            <a class="image-inner" href="/u/123/jacket?c=1">
            <img data-src="//cdn.aksesuarix.com/photo.webp" src="/spacer.gif" alt="Ceket">
            </a>
            <div class="price"><div>52,50 <span>$</span></div><div>75,00 $</div></div>
            </div>""")
        get.side_effect = [card, Mock(json=lambda: {"rates": {"TRY": 40}}), card]
        (item,) = accessories()
        self.assertEqual(item["price"], 2100)
        self.assertEqual(item["price_usd"], 52.5)
        self.assertEqual(item["image_url"], "https://cdn.aksesuarix.com/photo.webp")
        self.assertEqual(item["sizes"], ["Belirtilmemiş"])

    def test_report(self):
        def parse(i):
            return product(
                4,
                "Test",
                f"https://manchcollection.com/{i}",
                "https://example.org/x" if i != 2 else None,
                [("M", 10, i != 1)],
            )

        with patch("builtins.print") as out:
            self.assertEqual(len(collect(4, range(3), parse, {})), 1)
            self.assertIn("Manch Collection | 3 | 2 (1/1) | 1", out.call_args.args[0])
