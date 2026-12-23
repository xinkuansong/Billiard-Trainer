"""Review direct AX, Latin Text/Button literals and Han text in custom BT components."""
import argparse
import csv
import json
import re
from collections import Counter
from pathlib import Path

import remaining_ui as ui

HERE = Path(__file__).resolve().parent
FIELDS = ("file", "scope", "guards", "call", "parameter", "value")
LEDGER = HERE / "display-call-review.tsv"


def focus(row):
    if row["preview"]:
        return False
    if row["call"].startswith("BT"):
        return bool(re.search(r"[\u3400-\u9fff\uf900-\ufaff\U00020000-\U000323af]", row["value"]))
    if row["guards"] or row["wrappers"]:
        return False
    if row["call"] in ("Text", "Button") and row["parameter"] in ("", "verbatim"):
        return bool(re.search("[a-zA-Z]", row["value"]))
    return row["call"].startswith("accessibility")


def identity(row):
    return tuple(" / ".join(row[k]) if k == "guards" else row[k] for k in FIELDS)


def compare(rows, ledger=LEDGER):
    notes = {}
    reviewed = Counter()
    with ledger.open(encoding="utf-8", newline="") as stream:
        for row in csv.DictReader(stream, delimiter="\t"):
            key = tuple(row[k] for k in FIELDS)
            if not row["reason"].strip():
                raise ValueError(f"Missing rationale for {key}")
            notes[key] = row["reason"]
            reviewed[key] += 1
    current = Counter(identity(r) for r in rows if focus(r))
    return notes, list((current - reviewed).elements()), list((reviewed - current).elements())


def report(out):
    rows = [json.loads(line) for line in (out / "hits.jsonl").read_text().splitlines()]
    with (ui.TASK / "plan-v1/swift-owners.csv").open(encoding="utf-8-sig") as stream:
        owners = {r["文件"]: r["主批"] for r in csv.DictReader(stream)}
    owners.update(ui.EXTRA)
    notes, new, old = compare(rows)
    undecided = sorted({r["file"] for r in rows if r["file"] not in owners})
    with (out / "calls.tsv").open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(("batch", "line", *FIELDS, "wrappers", "review"))
        for r in rows:
            key = identity(r)
            review = "预览" if r["preview"] else notes.get(key, "待核") if focus(r) else "仅索引"
            writer.writerow((owners.get(r["file"], "?"), r["line"], *key, "/".join(r["wrappers"]), review))
    summary = dict(files=len(json.loads((out / "files.json").read_text())), hits=len(rows),
                   previews=sum(r["preview"] for r in rows), checked=sum(map(focus, rows)),
                   unassigned=undecided, unreviewed=new, obsolete=old)
    (out / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    print(summary)
    if new or old or undecided:
        raise SystemExit("Review changes in calls.tsv and summary.json")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    ui.scan(args.out, HERE / "display_calls.swift", "hits.jsonl")
    report(args.out)
