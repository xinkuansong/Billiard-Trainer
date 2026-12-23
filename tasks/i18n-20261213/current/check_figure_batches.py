"""Read-only reconciliation of separately verified X1 batches against the full v1 package."""
import argparse
import hashlib
import json
from pathlib import Path

from export_figures import PUBLICATION, batches, inputs, inventory, read_json


def verified_inventory(key, root, drills):
    """The candidate's own manifest must not be able to approve a swapped scene."""
    if root.is_symlink() or (root / "TutorialFigures").is_symlink() or (root / "manifest.json").is_symlink():
        raise ValueError(f"{key}: expected a standalone candidate root")
    quality, queue = inputs(drills)
    report = inventory(root / "TutorialFigures", quality, queue)
    if report != read_json(root / "manifest.json"):
        raise ValueError(f"{key}: source, parameters or output changed since verification")
    # These pins come from a separate, byte-for-byte rebuild from the PNG masters.
    # Re-verify a changed batch independently. Never update them from a staged package.
    approved = read_json(Path(__file__).with_name("x1-verified-batches.json"))
    canonical = json.dumps(report, sort_keys=True, separators=(",", ":")).encode()
    if hashlib.sha256(canonical).hexdigest() != approved.get(key):
        raise ValueError(f"{key}: does not match the independent master rebuild")
    return report


def checked_batches(roots):
    groups = batches()
    if set(roots) != set(groups):
        raise ValueError("expected one candidate root for every batch")
    originals = read_json(PUBLICATION)["figures"]
    seen = set()
    summary = {}
    checked = {}
    for key, drills in groups.items():
        root = roots[key]
        report = verified_inventory(key, root, drills)
        checked[key] = report
        rows = report["figures"]
        if seen.intersection(rows):
            raise ValueError(f"{key}: repeated figure across batches")
        seen.update(rows)
        initial = sum(x["layout"] == "initial" for x in rows.values())
        summary[key] = dict(drills=len(drills), initial=initial, shots=len(rows) - initial,
                            bytes=report["total_bytes"], quality=report["quality"])
    if seen != set(originals):
        raise ValueError("candidate and published figure sets differ")
    totals = {k: sum(row[k] for row in summary.values()) for k in ("drills", "initial", "shots", "bytes")}
    if (totals["drills"], totals["initial"], totals["shots"]) != (74, 92, 612):
        raise ValueError(f"v1 inventory changed: {totals}")
    totals["originalBytes"] = sum(x["bytes"] for x in originals.values())
    return dict(batches=summary, totals=totals), checked


def reconcile(roots):
    return checked_batches(roots)[0]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="directory with C03-C10 through C36-C43")
    parser.add_argument("--pilot", required=True, type=Path, help="verified C00 candidate")
    parser.add_argument("--fundamentals", required=True, type=Path, help="verified C01-C02 candidate")
    args = parser.parse_args()
    folders = {key: args.root / key for key in batches()}
    folders.update({"C00": args.pilot, "C01-C02": args.fundamentals})
    print(json.dumps(reconcile(folders), indent=2))
