"""Verify captured foreground labels in addition to reviewing their original PNGs."""
from pathlib import Path
import csv
import hashlib
import re
import sys

# Independent expectations. Never use the application's own resolver for this check.
names = {
    "zh-Hans": ("半台直线球", "定杆停点", "基本功 · 第 1 课"),
    "zh-Hant": ("半檯直線球", "定桿停點", "基本功 · 第 1 課"),
    "en": ("Half-Table Straight Shots", "Stop Shots", "Fundamentals · Lesson 1"),
}
frame = re.compile(r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}")


def labels(tree):
    window = next(line for line in tree.splitlines() if "Window (Main)" in line and frame.search(line))
    _, _, width, height = map(float, frame.search(window).groups())
    # XCTest also exposes obscured navigation stacks. Restrict to the foreground
    # full-width scroll view, excluding the background page and horizontal strips.
    lines = tree.splitlines()
    scrolls = [(i, tuple(map(float, frame.search(line).groups()))) for i, line in enumerate(lines)
               if line.lstrip().startswith("ScrollView,") and frame.search(line)]
    index, (_, top, _, scroll_height) = next((i, rect) for i, rect in reversed(scrolls)
                                    if rect[2] >= width - 2 and rect[3] > height * 0.5)
    indent = len(lines[index]) - len(lines[index].lstrip())
    for line in lines[index+1:]:
        if len(line) - len(line.lstrip()) <= indent:
            break
        box = frame.search(line)
        if not box or "label: '" not in line:
            continue
        x, y, w, h = map(float, box.groups())
        if w > 0 and h > 0 and x >= -0.2 and x + w <= width + 0.2 and y >= top and y + h <= min(height, top + scroll_height):
            yield line.split("label: '", 1)[1].split("', value:")[0].rstrip("'")


def verify(catalog):
    verified = set()
    with catalog.open() as f:
        for row in csv.DictReader(f, delimiter="\t"):
            group = row["组"]
            if group not in {"summary", "history", "today", "retry"}:
                continue
            code = row["附件"].split("-")[-1]
            if code != "en":
                code = "zh-" + code
            warm, stop, plan = names[code]
            expected = {"summary": [warm], "history": [stop, "2/105"], "today": [plan, warm],
                        "retry": [stop, "2/105"]}[group]
            png = (catalog.parent / row["PNG"]).read_bytes()
            data = (catalog.parent / row["控件树"]).read_bytes()
            assert hashlib.sha256(png).hexdigest() == row["SHA256"]
            assert hashlib.sha256(data).hexdigest() == row["控件树SHA256"]
            onscreen = list(labels(data.decode()))
            for text in expected:
                assert text in onscreen, (row["附件"], text)
            if code != "zh-Hans":
                assert not any(word in label for word in names["zh-Hans"] for label in onscreen), row["附件"]
            verified.add((group, code))
    assert verified == {(group, code) for group in ("summary", "history", "today", "retry") for code in names}
    print(len(verified), "screens with verified images, tree hashes and visible-frame labels")


if __name__ == "__main__":
    verify(Path(sys.argv[1]))
