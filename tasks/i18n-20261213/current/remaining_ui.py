"""Rescan display calls without changing the original ownership or content manifests."""
import argparse
import csv
import hashlib
import json
import subprocess
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[3]
TASK = Path(__file__).resolve().parents[1]
EXTRA = {
    "CuePhys/Data/Services/CueRecordText.swift": "T4",
    "CuePhys/Features/Profile/Views/ProOffer.swift": "E2",
    "CuePhys/Core/Components/BTShotHUDBar.swift": "G4",
    "CuePhys/Core/Localization/CueLanguage.swift": "P0",
    "CuePhys/Data/Services/CueDrillText.swift": "D0",
    "CuePhys/Features/AngleTraining/ViewModels/TeachingTableHost.swift": "G4",
    "CuePhys/Data/Models/ModelContainerFactory.swift": "P3",
}


def fingerprint():
    files = sorted(
        p.relative_to(ROOT).as_posix()
        for folder in ("CuePhys", "CuePhysLiveActivity", "Packages")
        for p in (ROOT / folder).rglob("*.swift") if ".build" not in p.parts
    )
    return {name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest() for name in files}


def scan(out, scanner=TASK / "strings.swift", output="swift.jsonl"):
    before = fingerprint()
    files = list(before)
    swift = Path(subprocess.check_output(["xcrun", "--find", "swiftc"], text=True).strip())
    host = swift.parent.parent / "lib/swift/host"
    with TemporaryDirectory() as temp:
        exe = Path(temp) / "scan"
        subprocess.run(["xcrun", "swiftc", "-I", host, "-L", host, "-Xlinker", "-rpath", "-Xlinker", host,
                        scanner, "-o", exe], check=True)
        with (out/output).open("wb") as stream:
            for n in range(0, len(files), 100):
                result = subprocess.run([exe, *files[n:n+100]], cwd=ROOT, stdout=stream,
                                        stderr=subprocess.PIPE, check=True)
                if result.stderr:
                    raise RuntimeError(result.stderr.decode())
    if before != fingerprint():
        raise RuntimeError("Inputs changed during the scan. Rerun after the edits finish.")
    (out/"files.json").write_text(json.dumps(before, indent=2, ensure_ascii=False) + "\n")


def review_display(rows, ledger=Path(__file__).with_name("visible-exceptions.tsv")):
    """Compare occurrences, ignoring only line shifts. A match does not prove reachability."""
    reviewed, reasons = Counter(), Counter()
    with ledger.open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream, delimiter="\t"):
            if not row["判定"].strip() or not row["入口与依据"].strip():
                raise ValueError(f"Missing review rationale for {row['源文件']}")
            reviewed[tuple(row[key] for key in ("批次", "源文件", "调用", "模板"))] += 1
            reasons[row["判定"]] += 1
    current = Counter((batch, name, call, text) for batch, name, _, call, text in rows)
    return dict(reasons=reasons, unreviewed=list((current-reviewed).elements()),
                obsolete=list((reviewed-current).elements()))


def report(out, baseline):
    with (TASK/"plan-v1/swift-owners.csv").open(encoding="utf-8-sig") as file:
        groups = {row["文件"]: row["主批"] for row in csv.DictReader(file)}
    def records(path):
        with path.open() as file:
            return [json.loads(line) for line in file]
    original, current = records(baseline), records(out/"swift.jsonl")
    if len(original) != 7113 or sum(r[2] == "ui" for r in original) != 1739:
        raise ValueError("Original scan required. The baseline must never be overwritten.")
    if any(row[0] not in groups for row in original):
        raise ValueError("Unexpected file in original scan")
    groups.update(EXTRA)
    def bucket(row):
        return groups.get(row[0], "UNASSIGNED")
    rows = sorted((bucket(r), r[0], int(r[1]), r[3], r[4]) for r in current if r[2] == "ui")
    with (out/"ui.csv").open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.writer(stream)
        writer.writerow(("批次", "源文件", "当前行", "调用", "模板"))
        writer.writerows(rows)
    def stats(entries):
        return Counter((bucket(r), r[2]) for r in entries)
    old, new = stats(original), stats(current)
    with (out/"batches.csv").open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.writer(stream)
        writer.writerow(("批次", "原 UI 候选", "现 UI 候选", "原枚举原值", "现枚举原值", "现其他调用", "现其余模板"))
        for group in sorted(set(groups.values()) | {bucket(r) for r in current}):
            writer.writerow((group, old[group,"ui"], new[group,"ui"], old[group,"raw"],
                             new[group,"raw"], new[group,"call"], new[group,"other"]))
    def raw(records):
        return Counter((f, text) for f, _, kind, _, text in records if kind == "raw")
    removed, added = raw(original)-raw(current), raw(current)-raw(original)
    summary = dict(files=len(json.loads((out/"files.json").read_text())), scanned=len(current),
                   ui=len(rows), uiBaseline=1739, displayReview=review_display(rows), owners=Counter(row[0] for row in rows),
                   raw=sum(raw(current).values()), rawRemoved=list(removed.elements()), rawAdded=list(added.elements()),
                   unassigned=sorted({r[0] for r in current if r[0] not in groups}))
    (out/"summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    print(summary["files"], summary["ui"], summary["raw"], summary["unassigned"])
    if any(summary["displayReview"][k] for k in ("unreviewed", "obsolete")):
        raise SystemExit("Review display call changes in summary.json before updating visible-exceptions.tsv")
    if removed or added or summary["unassigned"]:
        raise SystemExit("Review identifier or ownership changes in summary.json")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--baseline", type=Path, default=ROOT / "output/i18n-20261213/swift.jsonl")
    args = parser.parse_args()
    if (args.out/"swift.jsonl").resolve() == args.baseline.resolve():
        raise SystemExit("Use a separate output directory.")
    args.out.mkdir(parents=True, exist_ok=True)
    scan(args.out)
    report(args.out, args.baseline)
