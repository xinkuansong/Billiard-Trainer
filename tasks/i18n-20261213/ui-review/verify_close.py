"""Verify the archived build inputs and interactive English UI captures."""
import argparse
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
from urllib.parse import unquote
import re

from PIL import Image, ImageChops

from verify_fixes import frame, width, height
from verify_reading import inside, nodes


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verify_archive(root, job):
    evidence = root / ("remote-" + job) / "evidence"
    base = read(root / "rmain" / "manifest.json")
    snap = read(evidence / "snapshot-manifest.json")
    require(snap == read(root / job / "manifest.json"), f"{job} did not build the submitted snapshot")
    files = snap["files"]
    require(files.keys() == base["files"].keys(), "Changed project inventory")
    edits = {p for p in files if files[p] != base["files"][p]}
    ui = "CuePhysUITests/CueLanguageUITests.swift"
    spatial = "CuePhysUITests/SpatialQuizUITests.swift"
    stats = "CuePhys/Features/History/Views/StatisticsDashboard.swift"
    expected = {
        "rmain": set(), "rregular": set(), "rphone": {ui}, "rpad": {ui, spatial},
        "rcontrol": {ui}, "rfix": {ui, stats}, "rfix2": {ui, stats},
        "rproof": {"CuePhysTests/CueLanguageTests.swift", "CuePhysUITests/P8_ProfileSettingsUITests.swift"},
        "rpadfix": {ui, spatial, stats}, "rfinal": {stats},
    }[job]
    require(edits == expected, f"Unexpected source changes in {job}: {edits ^ expected}")
    require(base["snapshot_id"] == "dd1c8ca0ac78cf5b580af21c3ef06c300ad1a5daa367a048c4b91aed11e333f8",
            "Unexpected working tree baseline")
    if job in ("rpadfix", "rfinal"):
        tested = read(root / "rfix2" / "manifest.json")["files"][stats]
        require(files[stats] == tested, "Wrong statistics candidate")
    for path in edits:
        require(sha256((root / job / path).read_bytes()).hexdigest() == files[path]["sha256"], path)
    integrated = read(root.parent / "en-fixes-1222" / "integrated.json")
    require(len(integrated) == 12, "Incomplete integration manifest")
    for path, meta in integrated.items():
        require(base["files"][path]["sha256"] == meta["sha256"], f"Different integrated input: {path}")
    build = read(evidence / "build.command.json")
    require(build["exit_code"] == 0 and "TEST_ACTION=build-for-testing" in build["command"], f"{job} build")
    require(read(evidence / "result.json")["snapshot_id"] == snap["snapshot_id"], "Wrong result")
    hashes = read(evidence / "evidence-sha256.json")
    for path, digest in hashes.items():
        with (evidence / path).open("rb") as f:
            h = sha256()
            for data in iter(lambda: f.read(1048576), b""):
                h.update(data)
        require(h.hexdigest() == digest, f"Content changed in {job}: {path}")
    states = read(root / (job + "-views") / "states.json")
    selectors = read(root / ("remote-" + job) / "job.json")["spec"]["tests"]
    expected_tests = {test.split("/", 1)[1] for test in selectors if test.count("/") == 2}
    require(expected_tests.issubset(states), f"{job} missing selected tests: {expected_tests - set(states)}")
    summary = read(root / (job + "-views") / "summary.json")
    counts = Counter(states.values())
    for state, key in [("Passed", "passedTests"), ("Failed", "failedTests"), ("Skipped", "skippedTests")]:
        require(counts[state] == summary.get(key, 0), f"{job} count mismatch for {state}")
    captures = read(root / (job + "-views") / "shots.json")
    for row in captures:
        require((root / unquote(row["png"])).is_file(), row["label"])
        if row["tree"]:
            require((root / unquote(row["tree"])).is_file(), row["label"])
    print(job, len(captures), "images", sum(bool(r["tree"]) for r in captures), "paired")
    print(job, "build OK", len(hashes), "files verified", len(edits), "input files changed", dict(counts))
    for test, state in states.items():
        if state != "Passed":
            print(" ", state, test)
    return counts


def reader(root, job):
    shots = read(root / (job + "-views") / "shots.json")

    def scene(label):
        records = [row for row in shots if row["label"] == label and row["tree"]]
        require(len(records) == 1, label)
        record = records[0]
        require(record["result"] == "Passed", label + " did not pass")
        return list(nodes(root / unquote(record["tree"])))

    return scene


def search(scene, pad):
    for page, query, target, pair in [
        ("Drills", "Ghost Game", "drillCard_drill_c065", ("drillCard_drill_c012", "drillCard_drill_c009")),
        ("Practice", "Aiming adjustments", "瞄准修正", ("瞄准原理", "瞄准方法")),
    ]:
        key = ("Pad-" if pad else "Query-") + page
        for state in ["typing", "submitted", "cleared"]:
            items = scene(key + "-" + state)
            window = frame(items, "Window (Main)", "{{")
            field = frame(items, "TextField,", "'librarySearchField'")
            x = field[0] - window[0]
            require(width(window) == 375 and inside(window, field), key + " viewport")
            require(x >= 100 if pad else abs(x - 56.5) < 1, key + " text origin")
            keyboards = [r for line, r in items if line.strip().startswith("Keyboard,")]
            if state == "typing":
                require(keyboards, key + " keyboard not present")
            else:
                require(not keyboards, key + " keyboard still present")
            if state != "cleared":
                clear = frame(items, "Button,", "label: 'Clear search'")
                require(min(width(clear), height(clear)) >= 44 and field[2] <= clear[0] and inside(window, clear), key)
                require(frame(items, "TextField,", "value: " + query) == field, key)
                result = frame(items, "Button,", "identifier: '" + target + "'")
                require(inside(window, result), key + " card outside window")
                if keyboards:
                    require(result[3] <= keyboards[0][1], key + " search result covered by keyboard")
                    print(key, "keyboard gap", round(keyboards[0][1] - result[3], 1))
            else:
                require(not any("label: 'Clear search'" in line for line, _ in items), key + " still filtered")
                a, b = [frame(items, "Button,", "identifier: '" + name + "'") for name in pair]
                require(inside(window, a) and inside(window, b), key + " row")
                require(a[2] <= b[0] and abs(a[1] - b[1]) <= 0.5, key + " not two columns")
                print(key, "restored", width(a), width(b), "field origin", x)
        if pad:
            restored = scene("Pad-restored-" + page)
            full = frame(restored, "Window (Main)", "{{")
            field = frame(restored, "TextField,", "'librarySearchField'")
            require(width(full) > 1000 and abs(field[0] - full[0] - 56.5) < 1, key + " full screen")


def gestures(scene):
    for period in ("Week", "Month", "Year"):
        values = []
        for step in ("start", "first", "last"):
            items = scene(f"Stats-{period}-{step}")
            chart = frame(items, "Other,", "'statistics.chart'")
            require(inside(frame(items, "Window (Main)", "{{"), chart), period + " chart outside window")
            values.append(next(s.split("value: ")[1] for s, _ in items if "'statistics.chart'" in s))
            reset = any("'statistics.reset'" in s for s, _ in items)
            require(reset == (step != "start"), period + " wrong selection")
        require(len(set(values)) == 3, period + " repeated values")
        print(period, values)
    for state, action in [("expanded", "Collapse all"), ("collapsed", "Expand all")]:
        items = scene("Stats-" + state)
        button = frame(items, "Button,", "'statistics.expandAll'")
        require(button == frame(items, "Button,", f"label: '{action}'"), action)
        require(height(button) >= 44, action)


def compare_controls(root, job):
    before, after = (reader(root, k) for k in ("rcontrol", job))

    def image_path(name, label):
        rows = read(root / (name + "-views") / "shots.json")
        row, = [item for item in rows if item["label"] == label]
        return root / unquote(row["png"])

    def controls(items):
        return [(re.sub(r"0x[0-9a-fA-F]+", "", line.strip()), rect) for line, rect in items
                if line.strip().startswith(("Button,", "StaticText,", "Other,", "TabBar,", "ScrollView,"))]

    for code in ("zh-Hans", "zh-Hant", "en"):
        for size in (("AX", "standard", "XXXL") if code == "en" else ("AX", "standard")):
            for period in ("week", "month", "year"):
                key = f"Compare-{code}-{size}-{period}"
                a, b = before(key), after(key)
                if code == "en" and size == "AX":
                    original = frame(a, "Button,", "label: 'Week'")
                    window = frame(b, "Window (Main)", "{{")
                    options = [frame(b, "Button,", f"label: '{text}'") for text in ("Week", "Month", "Year")]
                    date = frame(b, "StaticText,", "'statistics.ready'")
                    print(key, "button height", height(original), "to", [height(r) for r in options])
                    require(all(inside(window, r) and 44 <= height(r) < 80 for r in options), key)
                    require(all(r[3] <= t[1] + 0.5 for r, t in zip(options, options[1:])), key)
                    require(inside(window, date) and options[-1][3] <= date[1], key)
                    continue
                require(controls(a) == controls(b), f"Control differences in {key}")
                old = Image.open(image_path("rcontrol", key)).convert("RGB")
                new = Image.open(image_path(job, key)).convert("RGB")
                require(old.size == new.size, key)
                box = ImageChops.difference(old, new).getbbox()
                print(key, "controls equal, RGB difference", box)
                # This baseline is an SE3 @2x. Report the actual box, including the clock.
                require(not box or (old.size == (750, 1334) and box[1] >= 0 and box[3] <= 40
                                    and box[0] >= 294 and box[2] <= 456), key + " image changed")


def large_chart(scene, compact):
    values = []
    for side in ("first", "last"):
        items = scene("AX-Drag-" + side)
        chart = frame(items, "Other,", "'statistics.chart'")
        require(inside(frame(items, "Window (Main)", "{{"), chart), side + " chart outside window")
        require(any("'statistics.reset'" in s for s, _ in items), side + " no overview")
        values.append(next(s.split("value: ")[1] for s, _ in items if "'statistics.chart'" in s))
    require(len(set(values)) == 2, "Same year range at both ends")
    if compact:
        items = [(s.replace("\u00a0", " "), rect) for s, rect in scene("Compare-en-AX-month-kinds")]
        window = frame(items, "Window (Main)", "{{")
        training = frame(items, "StaticText,", "label: 'Table training · 2 days'")
        practice = frame(items, "StaticText,", "label: 'Cognitive practice · 1 day'")
        require(inside(window, training) and inside(window, practice) and training[3] <= practice[1],
                "Training kind and day count obscured")


def wide_periods(root, scene):
    for interval in ("week", "month", "year"):
        items = scene("Compare-en-AX-" + interval)
        window = frame(items, "Window (Main)", "{{")
        buttons = [frame(items, "Button,", f"label: '{label}'") for label in ("Week", "Month", "Year")]
        require(all(inside(window, b) and height(b) >= 44 for b in buttons), interval + " button bounds")
        require(all(a[2] <= b[0] and abs(a[1] - b[1]) <= 0.5 for a, b in zip(buttons, buttons[1:])),
                interval + " horizontal layout")
        date = frame(items, "StaticText,", "'statistics.ready'")
        require(inside(window, date) and max(b[3] for b in buttons) <= date[1], interval + " date placement")
    log = (root / "remote-rpadfix/evidence/tests.log").read_text()
    for shot in (1, 2):
        require(f"PAD-SHOT {shot} prediction 1 enabled true" in log, f"Recheck shot {shot} prediction")
        scene(f"language-spatial-masseJump-stroke-{shot}-en")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("jobs", nargs="+")
    args = parser.parse_args()
    counts = Counter()
    for job in args.jobs:
        counts.update(verify_archive(args.root, job))
        scene = reader(args.root, job)
        if job in ("rphone", "rpad"):
            search(scene, job == "rpad")
        if job in ("rphone", "rpad", "rfix", "rfix2", "rpadfix"):
            gestures(scene)
        if job in ("rfix", "rfix2"):
            compare_controls(args.root, job)
        if job in ("rfix2", "rpadfix"):
            large_chart(scene, job == "rfix2")
        if job == "rpadfix":
            wide_periods(args.root, scene)
    print("All attempts", dict(counts))
    return 1 if counts["Failed"] or counts["Skipped"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
