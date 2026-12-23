"""Offline figure candidates. Default C00. Use --batch to select an offline group. Requires macOS and the Swift toolchain.

python3 -B tasks/i18n-20261213/current/export_figures.py --output output/x1/candidate
Repeat with --check to validate without writing. Only TutorialFigures/ contains assets.
"""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

from content import FIGURES, INDEX, ROOT, unique
from figure_inputs import RESOURCES, collect

PUBLICATION = ROOT / "content/tutorial-figures-manifest.json"
MASTERS = RESOURCES / "DrillTutorials"
DRILLS = ("drill_c001", "drill_c010")
NEXT_DRILLS = ("drill_c009", "drill_c012", "drill_c022", "drill_c023")
SCENE = [0, 0, 1440, 2560]
BATCHES = {"C00": (0, 0), "C01-C02": (1, 2), "C03-C10": (3, 10),
           "C11-C24": (11, 24), "C25-C35": (25, 35), "C36-C43": (36, 43)}


def batches(index=INDEX):
    """Partition frozen drill rows once, independent of translation progress."""
    result = {key: [] for key in BATCHES}
    seen = set()
    with index.open(encoding="utf-8-sig") as stream:
        for row in csv.DictReader(stream):
            name = row["ID"]
            if name in seen:
                raise ValueError(f"duplicate content ID: {name}")
            seen.add(name)
            if not name.startswith("drill_"):
                continue
            code = row["内容包"]
            group, = (key for key, (lo, hi) in BATCHES.items()
                      if code in {f"C{i:02}" for i in range(lo, hi + 1)})
            result[group].append(name)
    if len([name for name in seen if name.startswith("drill_")]) != 74:
        raise ValueError("v1 requires 74 distinct drills")
    if set(result["C00"]) != set(DRILLS) or set(result["C01-C02"]) != set(NEXT_DRILLS):
        raise ValueError("pilot or fundamentals group changed")
    return {key: tuple(sorted(names)) for key, names in result.items()}


def read_json(path):
    return json.loads(path.read_bytes(), object_pairs_hook=unique)


def inputs(drills=DRILLS):
    publication = read_json(PUBLICATION)
    figures = publication["figures"]
    quality = publication["quality"]
    if (type(quality) is not int or not 1 <= quality <= 100
            or publication["count"] != len(figures)
            or publication["total_bytes"] != sum(row["bytes"] for row in figures.values())):
        raise ValueError(f"{PUBLICATION}: invalid quality or totals")
    queue = {}
    for drill in drills:
        for stem, row in collect(drill, publication).items():
            if stem in queue:
                raise ValueError(f"{stem}: duplicate figure across drills")
            initial = stem.endswith("_initial")
            expected = "initial" if initial else "shot-with-footer-v1"
            if (row["layout"] != expected or (row["params"] is None) != initial
                    or row["scenePixels"] != SCENE or row["quality"] != quality):
                raise ValueError(f"{stem}: unexpected layout, crop, parameters or quality")
            filename = stem + ".heic"
            old = (FIGURES / filename).read_bytes()
            entry = figures[filename]
            if len(old) != entry["bytes"]:
                raise ValueError(f"{filename}: published byte count mismatch")
            digest = hashlib.sha256(old).hexdigest()
            if (entry.get("sha256") != digest or entry.get("pixels") != list(row["sourcePixels"])
                    or entry.get("outputLayout") != ("scene-only-v1" if initial else expected)):
                raise ValueError(f"{filename}: published layout or digest mismatch")
            queue[stem] = {**row, "sourcePixels": list(row["sourcePixels"]),
                           "src": entry["src"], "src_md5": entry["src_md5"],
                           "publishedSHA256": digest}
    return quality, queue


def compile_helper(path):
    subprocess.run(["xcrun", "swiftc", "-O", Path(__file__).with_name("X1Figures.swift"),
                    "-o", path], check=True)


def process(helper, directory, quality, queue, check):
    subprocess.run([helper, "check" if check else "build", MASTERS, FIGURES,
                    directory, str(quality), *queue], check=True)


def inventory(directory, quality, queue):
    names = {stem + ".heic" for stem in queue}
    actual = {p.name for p in directory.iterdir()}
    if names != actual:
        raise ValueError(f"unexpected or missing files: {sorted(names ^ actual)}")
    entries = {}
    for stem, source in queue.items():
        path = directory / (stem + ".heic")
        if path.is_symlink() or not path.is_file():
            raise ValueError(f"{path}: expected standalone file")
        data = path.read_bytes()
        if source["layout"] == "initial" and data != (FIGURES / path.name).read_bytes():
            raise ValueError(f"{path}: initial must be byte-identical")
        entries[path.name] = {**source, "outputLayout": "scene-only-v1", "pixels": SCENE[2:],
                              "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
    return dict(schema=1, quality=quality, count=len(entries),
                total_bytes=sum(e["bytes"] for e in entries.values()), figures=entries)


def run(output, check=False, drills=DRILLS):
    output = output.absolute()
    resolved = output.resolve()
    if not check:
        if output.exists() or output.is_symlink():
            raise FileExistsError(f"{output}: refusing to overwrite")
        if ROOT in resolved.parents and ROOT / "output" not in resolved.parents:
            raise ValueError("in-repository builds must be under output/")
    directory = output / "TutorialFigures"
    manifest = output / "manifest.json"
    quality, queue = inputs(drills)
    if check:
        if directory.is_symlink() or manifest.is_symlink():
            raise ValueError("expected standalone candidate")
    else:
        output.mkdir(parents=True)
        directory.mkdir()
    with tempfile.TemporaryDirectory() as temp:
        helper = Path(temp) / "X1Figures"
        compile_helper(helper)
        process(helper, directory, quality, queue, check)
    result = inventory(directory, quality, queue)
    if check:
        saved = read_json(manifest)
        if saved != result:
            changed = [name for name, row in result["figures"].items()
                       if saved.get("figures", {}).get(name) != row]
            raise ValueError(f"{manifest}: stale candidate manifest {changed}")
    else:
        with manifest.open("x") as stream:
            json.dump(result, stream, indent=2, sort_keys=True)
            stream.write("\n")
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--batch", choices=tuple(BATCHES), default="C00")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    try:
        report = run(args.output, args.check, batches()[args.batch])
    except (KeyError, ValueError, OSError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"X1: {exc}\n")
    print(f"Verified {report['count']} HEIC, q{report['quality']}, {report['total_bytes']} bytes")
