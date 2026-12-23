"""Extract native evidence from a review copy of an xcresult without changing the original."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

# xcresulttool filters suggested names. A legacy dotted scene ID can take the
# place of the extension even when the exported attachment is PNG or text.
FILTERS = {"png": "*.png", "txt": "*.txt", "theory-figures": "language-theory-*.*Figure*"}


def collect(source, dest):
    out = dest / "all"
    if out.exists() or not source.is_dir():
        raise ValueError("Expected an existing review copy and a new output directory")
    cmd = ["xcrun", "xcresulttool", "export", "attachments"]
    filtered = "--filter" in subprocess.check_output(cmd + ["--help"], text=True)
    index = {}
    with tempfile.TemporaryDirectory(dir=dest) as tmp:
        root = Path(tmp)
        keep = root / "retained"
        keep.mkdir()
        for name, pattern in FILTERS.items():
            folder = root / name
            options = ["--filter", pattern] if filtered else []
            subprocess.run(cmd + ["--path", str(source), "--output-path", str(folder)] + options,
                           check=True)
            raw = (folder / "manifest.json").read_bytes()
            (dest / f"manifest-{name}.json").write_bytes(raw)
            for test in json.loads(raw):
                row = index.setdefault(test["testIdentifierURL"], dict(test, attachments=[]))
                if row["testIdentifier"] != test["testIdentifier"]:
                    raise ValueError("Inconsistent test identifier")
                for item in test["attachments"]:
                    fn = item["exportedFileName"]
                    path = folder / fn
                    if Path(fn).name != fn or path.is_symlink() or not path.is_file():
                        raise ValueError(f"Invalid attachment {fn}")
                    if path.suffix not in {".png", ".txt"}:
                        continue
                    target = keep / fn
                    if target.exists():
                        if item not in row["attachments"] or target.read_bytes() != path.read_bytes():
                            raise ValueError(f"Conflicting attachment {fn}")
                        continue
                    path.rename(target)
                    row["attachments"].append(item)
            if not filtered:
                break
        (keep / "manifest.json").write_text(json.dumps(list(index.values()), indent=2))
        keep.rename(out)
    return sum(len(row["attachments"]) for row in index.values())


if __name__ == "__main__":
    print("media retained in original; png/txt count", collect(*map(Path, sys.argv[1:])))
