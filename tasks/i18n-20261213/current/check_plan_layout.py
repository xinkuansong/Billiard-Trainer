"""Check real SE 3 plan captures. Frame checks supplement visual and spoken review."""
from pathlib import Path
import hashlib
import json
import re
import sys


def check(base):
    frames = {f["file"]: f for f in json.loads((base / "frames.json").read_bytes())}

    def tree(scene, code="en"):
        name = f"lesson-{scene}-{code}"
        meta = frames[name + ".png"]
        texts = (base / (name + "-tree.txt")).read_bytes()
        image = (base / meta["file"]).read_bytes()
        assert (meta["width"], meta["height"]) == (750, 1334), name
        assert hashlib.sha256(texts).hexdigest() == meta["treeHash"]
        assert hashlib.sha256(image).hexdigest() == meta["sha256"]
        return texts.decode().splitlines()

    def find(lines, key, kind="Button", label=False):
        field = "label" if label else "identifier"
        line = next(row for row in lines if kind + "," in row and f"{field}: '{key}'" in row)
        match = re.search(r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}", line)
        x, y, width, height = map(float, match.groups())
        assert min(x, y) >= 0 and x + width <= 375 and y + height <= 667, line
        if kind == "Button":
            assert min(width, height) >= 44, line
        return y, y + height, line

    for code in ("zh-Hans", "zh-Hant", "en"):
        drill = tree("dose", code)
        top, _, _ = find(drill, "planDetail.primaryCTA")
        _, first, warm = find(drill, "planDrillRow-drill_c001")
        second, bottom, focus = find(drill, "planDrillRow-drill_c010")
        assert "5 × 10" in warm and "7 × 15" in focus and first <= second < bottom <= top
        arrange = tree("arrange", code)
        _, last, _ = find(arrange, "planDetail.select.plan_beginner.stage03.lesson01")
        start, end, _ = find(arrange, "planDetail.arrangementSummary", "StaticText")
        button, _, _ = find(arrange, "planDetail.addToToday")
        assert last <= start < end <= button
        _, _, source = find(tree("savedDetail", code), "trainingDetail.sourceBreadcrumb")
        assert "赛前热身" in source and "Disabled" not in source, source
        print(code, "doses visible, selection clear of summary, saved source enabled")
    start, end, _ = find(tree("largePlan"), "Fundamentals", "StaticText", label=True)
    assert end - start < 80, "Review title line break"
    large = tree("largeSelection")
    _, bottom, _ = find(large, "planDetail.arrangementSummary", "StaticText")
    top, _, _ = find(large, "planDetail.addToToday")
    assert bottom <= top
    print("AX5 title height", end - start, "pt, summary clearance", top - bottom, "pt")


if __name__ == "__main__":
    check(Path(sys.argv[1]))
