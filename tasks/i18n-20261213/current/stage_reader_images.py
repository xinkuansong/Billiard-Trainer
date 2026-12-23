"""Create a new, simulator-only X1 fixture from a frozen copy. Never patch an existing checkout."""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess
from check_figure_batches import checked_batches
from content import ROOT, SOURCES, FIGURES
from export_figures import batches, read_json

HERE = Path(__file__).resolve().parent
REGISTRY = Path("CuePhys/Data/Services/CueDrillText.swift")
MANIFEST = Path("CuePhys/Resources/LanguagePilot/CueTutorialFigures.json")
TEST = Path("CuePhysTests/CueDrillTextTests.swift")
PILOT = {"drill_c001", "drill_c010", "drill_c076"}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def overlay(source, destination, groups):
    """Apply the already reconciled groups to a fresh APFS clone, never to the supplied base."""
    work = (ROOT / "output/i18n-20261213/wave14/work").resolve()
    if (source.resolve().parent != work or source.is_symlink() or not source.is_dir()
            or not source.name.startswith("src-") or destination.parent.resolve() != work
            or not destination.name.startswith("src-") or destination.is_symlink() or destination.exists()):
        raise ValueError("expected a frozen source and a fresh sibling under wave14/work")
    summary, reports = checked_batches(groups)
    images = {}
    for key, root in groups.items():
        for filename, row in reports[key]["figures"].items():
            if Path(filename).name != filename or not filename.endswith(".heic"):
                raise ValueError(filename)
            images[Path(filename).stem] = (root / "TutorialFigures" / filename, row)
    posters = {key: dict(original=row["publishedSHA256"], scene=row["sha256"], shot=row["params"] is not None)
               for key, (_, row) in images.items()}
    old = read_json(source / MANIFEST)
    if len(old) != 44 or any(posters.get(k) != v for k, v in old.items()):
        raise ValueError("pilot image identity drift")
    if len(posters) != 704 or sum(e["shot"] for e in posters.values()) != 612:
        raise ValueError("figure coverage")
    paths = [REGISTRY, TEST, MANIFEST, Path("CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift"),
             Path("CuePhys/Features/DrillLibrary/Views/TutorialReadout.swift")]
    for path in paths:
        if (source / path).is_symlink() or digest(source / path) != digest(ROOT / path):
            raise ValueError(f"frozen input changed: {path}")
    data = (json.dumps(posters, indent=2, sort_keys=True) + "\n").encode()
    registry = (source / REGISTRY).read_text()
    anchor = 'return Registry(posterSHA256: "' + digest(source / MANIFEST) + '", lessons: ['
    if registry.count(anchor) != 1:
        raise ValueError("registry anchor changed")
    lines = []
    for key in sorted(set().union(*batches().values())):
        path, sha = SOURCES[key]
        if digest(source / path.relative_to(ROOT)) != sha:
            raise ValueError(f"frozen tutorial changed: {key}")
        if key not in PILOT:
            lines.append(f'            "{key}": Lesson(category: "{path.parent.name}", sourceSHA256: "{sha}", tables: [:]),')
    if len(lines) != 71:
        raise ValueError("incorrect scope")
    replacement = 'return Registry(posterSHA256: "' + hashlib.sha256(data).hexdigest() + '", lessons: [\n' + '\n'.join(lines)
    # The test snapshot grants artwork eligibility only. It has no additional translation tables.
    subprocess.run(["cp", "-cR", source, destination], check=True)
    def write(path, raw):
        target = destination / path
        if (not target.is_file() or target.resolve() != destination.resolve() / path
                or target.samefile(source / path)):
            raise ValueError(f"unsafe target: {path}")
        target.write_bytes(raw)
    write(REGISTRY, registry.replace(anchor, replacement).encode())
    write(MANIFEST, data)
    write(TEST, (source / TEST).read_bytes() + b"\n" + (HERE / "X1ReaderTests.swift").read_bytes())
    for key, (file, row) in images.items():
        path = FIGURES.relative_to(ROOT) / file.name
        if digest(source / path) != row["publishedSHA256"]:
            raise ValueError(f"frozen figure changed: {key}")
        if posters[key]["shot"]:
            write(path, file.read_bytes())
        if digest(destination / path) != row["sha256"]:
            raise ValueError(f"scene mismatch: {key}")
    return summary["totals"]


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("source", type=Path)
    ap.add_argument("destination", type=Path)
    ap.add_argument("--evidence", type=Path, default=ROOT / "output/i18n-20261213")
    a = ap.parse_args()
    groups = {key: a.evidence / "wave21/x1" / key for key in batches()}
    groups.update({"C00": a.evidence / "wave2/x1/candidate", "C01-C02": a.evidence / "wave9/x1"})
    print(json.dumps(overlay(a.source, a.destination, groups)))
