"""Validate the 23 planned/new-v47 rows and existing source/image references only."""
import csv
import hashlib
import json
import re
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parents[3]
with (root / "docs/design/v47/route-coverage.csv").open() as stream:
    placeholder_rows = {row["view"]: row for row in csv.DictReader(stream)
                        if re.search(r"planned:|new-v47-", str(row))}
with (here / "placeholders.tsv").open() as stream:
    rows = list(csv.DictReader(stream, delimiter="\t"))
assert len(rows) == len(placeholder_rows) == 23
assert set(placeholder_rows) == {row["view"] for row in rows}
sources = sorted(p for folder in ("CuePhysTests", "CuePhysUITests") for p in (root / folder).rglob("*.swift"))
results = []
for row in rows:
    result = dict(row)
    symbol = row["test_symbol"]
    if symbol:
        suite, method = symbol.split("/")
        matches = []
        for p in sources:
            contents = p.read_text()
            for block in re.finditer(rf"(?:class|extension) {suite}\b.*?\n}}", contents, re.S):
                declaration = re.search(rf"\bfunc {method}\(", block.group())
                if declaration:
                    line = contents.count("\n", 0, block.start() + declaration.start()) + 1
                    matches.append({"path": str(p.relative_to(root)), "line": line})
        assert len(matches) == 1, (symbol, matches)
        result["test_declaration"] = matches[0]
    image = row["screenshot"]
    if image:
        data = (root / image).read_bytes()
        assert data.startswith(b"\x89PNG\r\n\x1a\n"), image
        result["png_sha256"] = hashlib.sha256(data).hexdigest()
        result["png_dimensions"] = [int.from_bytes(data[i:i+4], "big") for i in (16, 20)]
        frame_file = (root / image).parent / "frames.json"
        if frame_file.exists():
            frames = [f for f in json.loads(frame_file.read_text()) if f.get("file") == Path(image).name]
            if frames:
                assert len(frames) == 1, image
                assert frames[0].get("sha256") == result["png_sha256"], image
                result["frame_manifest_verified"] = True
    results.append(result)
print(json.dumps({"scope": "reference existence and byte hashes, not runtime or image semantic acceptance",
                  "rows": results, "symbol_count": sum(bool(r["test_symbol"]) for r in rows),
                  "image_count": sum(bool(r["screenshot"]) for r in rows)}, ensure_ascii=False, indent=2))
