import gzip
import hashlib
import json
import unittest
from datetime import datetime, timedelta
from pathlib import Path
from tempfile import TemporaryDirectory

from distribution import publish


class PublicationTest(unittest.TestCase):
    def test_round_trip_and_idempotence(self):
        with TemporaryDirectory() as tmp:
            dest = Path(tmp)
            rows = [{"title": "İnce gömlek", "fit": "", "price": 42.5}]
            first = publish(dest, rows)
            raw = (dest / first["json_file"]).read_bytes()
            zipped = (dest / first["gzip_file"]).read_bytes()
            self.assertEqual(json.loads(raw), rows)
            self.assertEqual(raw, gzip.decompress(zipped))
            self.assertEqual(raw.decode(), '[{"title":"İnce gömlek","fit":"","price":42.5}]')
            self.assertEqual(first["sha256"], hashlib.sha256(raw).hexdigest())
            self.assertEqual(first["json_size_bytes"], len(raw))
            self.assertEqual(first["gzip_size_bytes"], len(zipped))
            self.assertEqual(first["product_count"], len(rows))
            self.assertEqual(datetime.fromisoformat(first["updated_at"]).utcoffset(), timedelta())
            self.assertEqual(publish(dest, rows), first)
            self.assertEqual((dest / first["gzip_file"]).read_bytes(), zipped)
            with self.assertRaises(ValueError):
                publish(dest, [])
            self.assertEqual(json.loads((dest / "manifest.json").read_bytes()), first)
