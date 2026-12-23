"""Build Debug-only display packets from the verified, immutable v1 inventory."""
import argparse
import hashlib
import json
from pathlib import Path

from check_figure_batches import checked_batches
from content import ROOT, SOURCES, unique, validate
from crossrefs import audit
from landscape_review import HERE, LANGS, review, audit as orientations
from progress import rows
from record_glossary import glossary, merged


def sha(data):
    return hashlib.sha256(data).hexdigest()


def encode(value):
    return (json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode()


def verify_files(folder, files):
    """Catch renamed, missing, stale and unregistered teaching packets without writing a copy."""
    present = {p.name for p in folder.glob("*.json")}
    missing = sorted(files.keys() - present)
    extra = sorted(present - files.keys())
    changed = sorted(name for name in present & files.keys() if (folder / name).read_bytes() != files[name])
    if missing or extra or changed:
        raise ValueError(f"Catalog mismatch: missing={missing}, extra={extra}, changed={changed}")


def build(output, *, check=False):
    base = ROOT / "output/i18n-20261213"
    groups = {key: base / "wave21/x1" / key for key in ("C03-C10", "C11-C24", "C25-C35", "C36-C43")}
    groups.update({"C00": base / "wave2/x1/candidate", "C01-C02": base / "wave9/x1"})
    summary, reports = checked_batches(groups)
    print(summary["totals"], flush=True)
    posters = {Path(name).stem: dict(scene=row["sha256"], original=row["publishedSHA256"],
                                    shot=row["params"] is not None)
               for group in reports.values() for name, row in group["figures"].items()}
    manifest = encode(posters)
    if sha(manifest) != "8810f6a700dd898e5b061cca3d230bf3c94c02925cad7bc58f498fc847a745b6":
        raise ValueError("X1 inventory changed")
    report = audit(required={r["内容包"] for r in rows("content-queue.csv")})
    if report["blocked"] or report["deferred"]:
        raise ValueError("Unresolved references")
    rotations = review(orientations()["fields"], json.loads((HERE / "landscape-fields.json").read_bytes()))
    rotated = {}
    for row in rotations:
        for code in LANGS:
            rotated.setdefault((row["drill"], code), {})[row["path"]] = row["texts"][code]["landscape"]
    roles = json.loads((HERE / "section-keys.json").read_bytes(), object_pairs_hook=unique)
    entries, files = {}, {}
    for key, (path, revision) in sorted(SOURCES.items()):
        source = path.read_bytes()
        if sha(source) != revision:
            raise ValueError("Source changed " + key)
        dto = json.loads(source, object_pairs_hook=unique)
        if key.startswith("plan_"):
            prefix = "CuePlan" if key == "plan_beginner" else "CuePlan-" + key
            ids = sorted({ref["drillId"] for stage in dto["stages"] for lesson in stage["lessons"]
                          for phase in lesson["phases"] for ref in phase["drills"]})
            if not ids or any(i not in SOURCES or not i.startswith("drill_") for i in ids):
                raise ValueError("Unknown plan reference " + key)
            item = dict(drills=ids)
        else:
            prefix = "CueDrill-" + key
            guide = dto["tutorial"]
            headings = {s["title"] for group in guide.get("formations", [guide])
                        for s in group["sections"] if not s.get("image")}
            item = dict(category=path.parent.name, roles={h: roles[h] for h in sorted(headings)})
        item.update(source=revision, languages={})
        for code in LANGS:
            packet = (HERE / "drafts" / code / (key + ".json")).read_bytes()
            validate(key, code, packet)
            if sha(packet) != report["candidateSHA256"][code + "/" + key]:
                raise ValueError("Packet changed " + key)
            item["languages"][code] = dict(sha256=sha(packet), landscape=rotated.get((key, code), {}))
            files[f"{prefix}-{code}.json"] = packet
        entries[key] = item
    if len(files) != 172 or len(rotations) != 139:
        raise ValueError((len(files),len(rotations)))
    index = encode(entries)
    files.update({"CueContentIndex.json": index, "CueTutorialFigures.json": manifest})
    files["CueRecordText.json"] = encode(merged(glossary(files), append=not check))
    if check:
        verify_files(output, files)
        print(len(files), "JSON files verified")
    else:
        output.mkdir(exist_ok=False, parents=True)
        for name, data in files.items():
            (output / name).write_bytes(data)
    print("ID count", len(entries), "directions", len(rotations), "index", sha(index))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("output", type=Path, nargs="?", help="create a new directory of verified packets")
    mode.add_argument("--check", action="store_true", help="compare the registered Debug catalog in place")
    args = parser.parse_args()
    build(ROOT / "CuePhys/Resources/LanguagePilot" if args.check else args.output, check=args.check)
