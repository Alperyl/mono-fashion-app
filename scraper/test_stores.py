import unittest
from io import BytesIO
from unittest.mock import patch

from PIL import Image

from stores import classify, cut, product, ordered_sizes


class StoreTests(unittest.TestCase):
    def test_sizes(self):
        self.assertEqual(ordered_sizes(['L', 's', 'm', 'M']), ['S', 'M', 'L'])

    def test_mens_selection(self):
        self.assertEqual(classify('Baggy Pantolon'), 'Alt Giyim')
        self.assertEqual(classify('Oversize Sweatshirt'), 'Üst Giyim')
        self.assertIsNone(classify('Kadın Boxy Tişört'))
        for name in ('Baggy', 'Oversize', 'Boxy', 'Regular'):
            self.assertEqual(cut(name+' Model'), name)

    @patch('stores.fetch')
    def test_variant_and_image_checks(self, fetch):
        args = (4, 'Siyah Regular Pantolon', 'https://manchcollection.com/products/test',
                'https://cdn.example.com/test.jpg', [('M', 900, False), ('L', 950, True)])
        for width in (100, 900):
            buf = BytesIO()
            Image.new('RGB', (width, width)).save(buf, 'JPEG')
            fetch.return_value.content = buf.getvalue()
            row = product(*args)
            if width == 100:
                self.assertIsNone(row)
            else:
                self.assertEqual(row['sizes'], ['L'])
                self.assertEqual(row['price'], 950)
                self.assertTrue(row['in_stock'])
