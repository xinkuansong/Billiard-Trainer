"""Read-only comparison of W64 hand play and the W65 queue pair. Python 3, no device."""
from collections import Counter
from hashlib import sha256
from itertools import groupby
import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
RECORDS = ROOT / "tasks/performance-audit-20261209/implementation"


def verified(folder, manifest):
    hashes = json.loads((RECORDS / manifest).read_bytes())["sha256"]
    for name, digest in hashes.items():
        if sha256((folder / name).read_bytes()).hexdigest() != digest:
            raise ValueError(f"Evidence differs from manifest: {name}")
    return len(hashes)


def measure(blocks):
    actions = sorted((r["t"], r["action"]) for b in blocks for r in b["inputs"]
                     if r["action"] in ("strike", "contact", "stop"))
    if [k for _, k in actions] != ["strike", "contact", "stop"] * (len(actions) // 3):
        raise ValueError("Incomplete shot")
    shown = sorted(e["time"] for b in blocks for e in b["events"]
                   if e["event"] == "shown" and e["time"] > 0)
    if len(set(shown)) != len(shown):
        raise ValueError("Duplicate nonzero presentation")
    counts = Counter()
    spacing = Counter()
    longest = 0
    for i in range(0, len(actions), 3):
        start, contact, stop = [t for t, _ in actions[i:i+3]]
        for phase, lo, hi in (("shot", start, stop), ("stroke", start, contact),
                              ("roll", contact, stop), ("late", contact + 2, stop)):
            stamps = [t for t in shown if lo <= t < hi]
            if len(stamps) < 2:
                continue
            gaps = [b-a for a, b in zip(stamps, stamps[1:])]
            counts[phase, "intervals"] += len(gaps)
            counts[phase, "on_time"] += sum(x <= .020 for x in gaps)
            if phase != "late":
                continue
            # Exploratory cadence only. Do not pool across shot boundaries.
            slow = [j for j, x in enumerate(gaps) if x > .025]
            counts["late", "slow"] += len(slow)
            steps = [b-a for a, b in zip(slow, slow[1:])]
            spacing.update(steps)
            for step, run in groupby(steps):
                if step == 5:
                    longest = max(longest, sum(1 for _ in run))
    return {"shots": len(actions)//3,
            "within_20ms": {k: [counts[k, "on_time"], counts[k, "intervals"]]
                            for k in ("shot", "stroke", "roll", "late")},
            "late_slow": counts["late", "slow"],
            "late_five_apart": [spacing[5], sum(spacing.values())],
            "longest_consecutive_five_apart": longest}


def main():
    hand = ROOT / "output/performance-daily-wave63-20261214/rack/device/hands/complete"
    pair = ROOT / "output/performance-daily-wave65-20261214/rack/device"
    n_hand = verified(hand, "w63/game.json")
    n_pair = verified(pair, "w65/result.json")
    blocks = [json.loads((hand / "raw" / f"block-{i}.json").read_bytes())
              for i in range(0, 271, 5)]
    result = {"checked": [n_hand, n_pair], "hand": measure(blocks)}
    for arm in ("A", "B"):
        result[arm] = measure([json.loads((pair / arm / "block.json").read_bytes())])
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
