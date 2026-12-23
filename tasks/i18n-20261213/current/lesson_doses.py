"""Check the frozen lesson references against the ordered XCTest dose attachment."""
import hashlib
import json
import sys
from pathlib import Path

from content import SOURCES, unique


def projection(sets, dose):
    # This revision lists every formation once, or uses an aggregate multiplier.
    config = sets.get("perFormation", [])
    if not config:
        if "formations" in dose or dose["roundsPerFormation"] < 1:
            raise ValueError("invalid aggregate dose")
        return [f"-/{sets['defaultSets'] * dose['roundsPerFormation']}/{sets['defaultBallsPerSet']}"], []
    refs = {row["token"]: row for row in dose["formations"]}
    if len(refs) != len(dose["formations"]) or sorted(refs) != sorted(row["token"] for row in config):
        raise ValueError("formation mismatch")
    groups, floors = [], []
    for row in config:
        token, mode = row["token"], row["mode"]
        ref = refs[token]
        requested, balls = ref["rounds"], row["ballsPerRound"]
        if mode not in ("repetition", "sequence") or min(requested, balls, row["defaultRounds"]) < 1:
            raise ValueError("unknown mode or nonpositive dose")
        if mode == "repetition" and dose.get("decay"):
            balls = min(balls, ref.get("ballsPerRound", balls))
        rounds = requested if mode == "sequence" and dose.get("decay") else max(requested, row["defaultRounds"])
        if rounds != requested:
            floors.append([token, requested, rounds, balls])
        groups.append(f"{token if len(config) > 1 else '-'}/{rounds}/{balls}")
    return groups, floors


def source_data():
    result = {}
    for identifier, (path, digest) in SOURCES.items():
        raw = path.read_bytes()
        data = json.loads(raw, object_pairs_hook=unique)
        if data["id"] != identifier or hashlib.sha256(raw).hexdigest() != digest:
            raise ValueError(f"inventory changed: {identifier}")
        result[identifier] = data
    return result


def inventory():
    sources = source_data()
    plans = sorted(key for key in sources if key.startswith("plan_"))
    rows, floors, lessons = [], [], set()
    for plan in plans:
        for stage in sources[plan]["stages"]:
            for lesson in stage["lessons"]:
                key = lesson["id"]
                if key in lessons:
                    raise ValueError(key)
                lessons.add(key)
                for phase in lesson["phases"]:
                    for ref in phase["drills"]:
                        drill = ref["drillId"]
                        groups, adjusted = projection(sources[drill]["sets"], ref["dose"])
                        prefix = [key, phase["type"], drill]
                        rows.append(prefix + groups)
                        floors.extend(prefix + entry for entry in adjusted)
    if (len(plans), len(lessons), len(rows)) != (12, 129, 365):
        raise ValueError("recheck plan revision")
    return rows, floors


def compare(rows, swift):
    for n, (expected, actual) in enumerate(zip(rows, swift, strict=True), 1):
        if expected != actual:
            raise ValueError(f"reference {n}: {expected} vs {actual}")


if __name__ == "__main__":
    rows, floors = inventory()
    attachment = None
    if len(sys.argv) > 1:
        raw = Path(sys.argv[1]).read_bytes()
        compare(rows, json.loads(raw))
        attachment = hashlib.sha256(raw).hexdigest()
    print(json.dumps(dict(references=len(rows), groups=sum(len(row)-3 for row in rows),
                          clamped=len(floors), swiftSHA256=attachment, changes=floors, rows=rows), indent=2))
