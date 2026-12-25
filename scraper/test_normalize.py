import unittest
from normalize import normalize


class NormalizationTests(unittest.TestCase):
    def test_collection_and_variant(self):
        item = normalize({'brand': 3, 'title':'Basic Unisex'}, 'Erkek Tişört', variant='Siyah')
        self.assertEqual((item['category'],item['gender'],item['color']),('Tişört','Unisex','Siyah'))

    def test_fallbacks(self):
        item = normalize({'brand':4,'title':'Taşlanmış Geniş Paça Kot'})
        self.assertEqual((item['category'],item['gender'],item['color']),('Pantolon','Erkek','Diğer'))
        self.assertEqual(normalize({'brand':6,'title':'Kadın Gömlek'})['gender'],'Kadın')
