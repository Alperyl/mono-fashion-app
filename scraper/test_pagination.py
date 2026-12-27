import json
import unittest
from types import SimpleNamespace
from unittest.mock import Mock, patch

from sitemap import parse_detail, sitemap_urls, _accessory_pages
from bs4 import BeautifulSoup
from aksesuarix import PriceError, prices, validate_region, storefront, select_turkey
from stores import SoldOut, product, shopify, shopify_pages
from sources import collect, scan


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

    def test_category_pages(self):
        def response(i):
            html = f'<a href="/erkek?sayfa=2"></a><div class="product-item" data-id="{i}"><a class="image-inner" href="/u/{i}/item"><img data-src="//cdn.example.com/i.jpg" alt="Test"></a>1.259,95 ₺</div>'
            return BeautifulSoup(html, "html.parser")

        get = Mock(side_effect=[response(1), response(2), response(2)])
        self.assertEqual([p["price"] for p in _accessory_pages(get)], [1259.95, 1259.95])

    def test_discounted_usd_listing(self):
        card = SimpleNamespace(content=b"""
            <div class="product-item" data-id="123">
            <a class="image-inner" href="/u/123/jacket?c=1">
            <img data-src="//cdn.aksesuarix.com/photo.webp" src="/spacer.gif" alt="Ceket">
            </a>
            <div class="price"><div>52,50 <span>$</span></div><div>75,00 $</div></div>
            </div>""")
        with self.assertRaisesRegex(PriceError, "yabancı"):
            next(_accessory_pages(lambda url: BeautifulSoup(card.content, "html.parser")))

    def test_turkish_prices(self):
        html = """
        <div class="price">
          <div class="old-price">2.250,00 <i class="fa fa-try"></i></div>
          <div class="discounted-price">1.575,00 <i class="fa fa-try"></i></div>
          <span class="discount">%30 İndirim</span>
        </div>"""
        self.assertEqual(prices(BeautifulSoup(html, "html.parser")), (1575, 2250))
        for text in ("1.499,90 TL", "TRY 1.499,90", "₺1499,90"):
            self.assertEqual(str(prices(BeautifulSoup(text, "html.parser"))[0]), "1499.90")

    def test_unverified_prices(self):
        for text in ("52 USD", "99 TL 12 $", "1,499.90 TL", "12", "0 ₺", "19,90 EUR"):
            with self.subTest(text=text), self.assertRaises(PriceError):
                prices(BeautifulSoup(text, "html.parser"))

    def test_territory(self):
        client = Mock()
        client.get.return_value.json.return_value = {"result": [{"id": 1, "ulke": "Türkiye"}]}
        client.post.return_value.content = b'{"ParaBirimi":"TRY","GecerliUlke":1}'
        self.assertEqual(select_turkey(client), "1")
        self.assertEqual(client.post.call_args.kwargs["data"]["ParaBirimiDegistir"], "TRY")
        for body in (b'{"ParaBirimi":"USD","GecerliUlke":1}',
                     b'{"ParaBirimi":"TRY","GecerliUlke":3}', b''):
            with self.assertRaises(PriceError):
                validate_region(SimpleNamespace(content=body), "1")

    @patch.dict("os.environ", {"AKSESUARIX_PROXY_URL": "http://proxy.example"})
    def test_proxy(self):
        with storefront() as client:
            self.assertEqual(client.headers["Accept-Language"], "tr-TR,tr;q=0.9")
            self.assertEqual(client.proxies["https"], "http://proxy.example")

    @patch("aksesuarix.throttle")
    @patch("aksesuarix.storefront")
    def test_live_session_contract(self, factory, throttle):
        client = factory.return_value.__enter__.return_value
        region = b'<script>site={"ParaBirimi":"TRY","GecerliUlke":"1"}</script>'
        client.post.return_value.content = region
        countries = Mock()
        countries.json.return_value = {"result": [{"ulke": "Turkey", "id": 1}]}
        card = b"""
        <div class="product-item" data-id="123">
          <a class="image-inner" href="/u/123/jacket">
            <img data-src="//cdn.aksesuarix.com/j.webp" alt="Ceket">
          </a>
          <div class="price">
            <div class="discounted-price">1.575,00 <i class="fa fa-try"></i></div>
            <div class="old-price">2.250,00 <i class="fa fa-try"></i></div>
          </div>
        </div>"""
        listing = Mock(content=region + card)
        for last_page in (listing, Mock(content=region.replace(b"TRY", b"USD") + card)):
            client.get.side_effect = [Mock(), countries, Mock(content=region), listing, last_page]
            if last_page is listing:
                (row,) = scan(8)
                self.assertEqual(row["price"], 1575)
                self.assertNotIn("price_usd", row)
            else:
                with self.assertRaisesRegex(PriceError, "USD"):
                    scan(8)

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
