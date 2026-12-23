"""Derive an ordinal index. Never rewrite the manifest used by saved games."""
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path


def build(directory):
    source = (directory / "manifest.json").read_bytes()
    manifest = json.loads(source)
    # Do not classify angles or rail distances here. The app uses its own
    # grid and geometry. One grid ID must have exactly one target and pocket.
    groups, seen = {}, set()
    for shard in manifest["shards"]:
        raw = (directory / shard["file"]).read_bytes()
        if hashlib.sha256(raw).hexdigest() != shard["sha256"]:
            raise ValueError(shard["file"])
        rows = json.loads(gzip.decompress(raw))
        if len(rows) != shard["count"]:
            raise ValueError("Wrong shard count")
        for row in rows:
            board = row["board"]
            points = [board["cue"], board["object"], board["aim"], row["second"], row["third"]]
            if (row["id"] in seen or board["pocket"] not in range(6)
                    or not all(len(p) == 2 and all(map(math.isfinite, p)) for p in points)):
                raise ValueError(row["id"])
            group = groups.setdefault(board["id"], dict(target=board["object"], pocket=board["pocket"], rows=[]))
            if (group["target"], group["pocket"]) != (board["object"], board["pocket"]):
                raise ValueError(board["id"])
            group["rows"].append(len(seen))
            seen.add(row["id"])
    if manifest["version"] != 1 or len(seen) != manifest["count"]:
        raise ValueError("Wrong bank version or count")
    index = dict(version=1, manifestSHA256=hashlib.sha256(source).hexdigest(),
                 groups=[dict(id=key, **value) for key, value in groups.items()])
    return json.dumps(index, allow_nan=False, separators=(",", ":")).encode()


def write_index(directory):
    target = directory / "selection-index.json.gz"
    target.write_bytes(gzip.compress(build(directory), mtime=0))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Regenerate instead of verifying")
    args = parser.parse_args()
    directory = Path(__file__).resolve().parents[1] / "CuePhys/Resources/ThreeBallBank"
    if args.write:
        write_index(directory)
    if gzip.decompress((directory / "selection-index.json.gz").read_bytes()) != build(directory):
        raise SystemExit("Three-ball index out of date")
    print("Three-ball selection index verified")
