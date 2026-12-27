"""Publish the validated feed in legacy and compressed formats."""

import gzip
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path


def publish(directory: Path, products: list[dict]) -> dict:
    if not products:
        raise ValueError("Boş katalog yayımlanamaz")
    # Even empty fit/detail/neckline fields are consumed by existing clients.
    raw = json.dumps(products, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    compressed = gzip.compress(raw, compresslevel=9, mtime=0)
    manifest = {
        "sha256": hashlib.sha256(raw).hexdigest(),
        "product_count": len(products),
        "json_size_bytes": len(raw),
        "gzip_size_bytes": len(compressed),
        "gzip_file": "products.json.gz",
        "json_file": "products.json",
    }
    path = directory / "manifest.json"
    # Keep the publication timestamp stable on a no-op daily refresh.
    previous = {}
    if path.is_file():
        try:
            previous = json.loads(path.read_bytes())
        except (ValueError, OSError):
            pass
    if isinstance(previous, dict) and all(previous.get(k) == v for k, v in manifest.items()):
        manifest["updated_at"] = previous.get("updated_at")
    if not manifest.get("updated_at"):
        manifest["updated_at"] = datetime.now(timezone.utc).isoformat(timespec="seconds")

    for name, content in (
        ("products.json", raw),
        ("products.json.gz", compressed),
        ("manifest.json", (json.dumps(manifest, indent=2) + "\n").encode()),
    ):
        temp = directory / (name + ".tmp")
        temp.write_bytes(content)
        temp.replace(directory / name)
    return manifest
