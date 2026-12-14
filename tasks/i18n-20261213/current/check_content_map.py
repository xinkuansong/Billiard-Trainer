"""Audit frozen D0 display paths against the bundled board snapshots, without editing either."""
from collections import Counter
from pathlib import Path
import hashlib
import json
import sys

from content import ROOT, SOURCES, PLAIN, fields, tutorial_groups, unique

BOARDS = ROOT / "CuePhys/Resources/DrillBoards"


def check_board(identifier, token, group, boards=BOARDS):
    matches = list(boards.glob(f"{identifier}__{token}-*.json"))
    if len(matches) != 1:
        raise ValueError(f"{identifier}/{token}: expected a unique board")
    board = matches[0].read_bytes()
    steps = json.loads(board, object_pairs_hook=unique)["steps"]
    images = [section for section in group["sections"] if section.get("image")]
    if not steps or len(images) != len(steps) + 1 or images[0].get("params") is not None:
        raise ValueError(f"{identifier}/{token}: initial or step count mismatch")
    for image, step in zip(images[1:], steps):
        expected = {key: step["shot"][key] for key in ("spinX", "spinY", "velocity")}
        if image.get("params") != expected:
            raise ValueError(f"{image['image']}: shot parameters differ")
    return dict(file=matches[0].name, sha256=hashlib.sha256(board).hexdigest(), steps=len(steps))


def audit():
    totals = Counter()
    mapping = {}
    used = set()
    for identifier, (source, sha) in SOURCES.items():
        raw = source.read_bytes()
        obj = json.loads(raw, object_pairs_hook=unique)
        table = fields(identifier, raw)
        kind = "drill" if "tutorial" in obj else "plan"
        totals[kind + "Fields"] += len(table)
        groups = []
        mapping[identifier] = dict(sourceSHA256=sha, fieldCount=len(table), groups=groups)
        if kind == "plan":
            continue
        for token, group in tutorial_groups(identifier, obj):
            display_id = group.get("id")
            keys = [s.get("image") or PLAIN[s["title"]] for s in group["sections"]]
            if len(keys) != len(set(keys)):
                raise ValueError(f"{identifier}/{token}: duplicate section identity")
            info = dict(displayID=display_id, sectionKeys=keys)
            groups.append(info)
            totals["sections"] += len(keys)
            if token == "rules":
                totals["rules"] += 1
                continue
            info["token"] = token
            info["board"] = board = check_board(identifier, token, group)
            if board["file"] in used:
                raise ValueError(f"{identifier}/{token}: repeated board")
            used.add(board["file"])
            totals["boards"] += 1
            totals["steps"] += board["steps"]
            totals["images"] += board["steps"] + 1
            if display_id is not None and display_id != token:
                totals["distinctDisplayID"] += 1
            if display_id is None and token != "manual01":
                totals["nonDefaultSingleToken"] += 1
    return dict(totals=dict(totals), sources=mapping)


if __name__ == "__main__":
    result = audit()
    if len(sys.argv) > 1:
        Path(sys.argv[1]).write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps(result["totals"]))
