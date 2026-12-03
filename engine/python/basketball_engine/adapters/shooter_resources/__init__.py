"""Pinned desktop resources shared by the offline adapter and packaging step."""
import hashlib
import json
from pathlib import Path

RESOURCES = Path(__file__).resolve().parent
MODELS = json.loads((RESOURCES / "models.json").read_text(encoding="utf-8"))


def valid(path, spec):
    if not path.is_file() or path.stat().st_size != spec["size"]:
        return False
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest() == spec["sha256"]
