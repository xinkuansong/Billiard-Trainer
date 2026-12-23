"""Compare the SE 3 guide's actual text frames with both jump buttons at each reading position."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re


SECTIONS = {
    "Top": ("技术原理", 4),
    "Card": ("开局与击球顺序", 4),
    "First": ("第一杆：8号球 · 左下角袋", None),
    "Expanded": ("技术原理", 4),
    "End": ("继续练习", 2),
}


def first_texts(lines, section):
    # The SE frame includes the heading and its paragraph, not the caption below the table.
    # 11B also exposed a decorative "1". Current readers hide this redundant badge from AX.
    key = f"identifier: 'tutorialSection_{section}'"
    values = [(line, rect(line)) for line in lines if "StaticText," in line and key in line]
    visible = [(line, frame) for line, frame in values if frame[1] < 667]
    labels = [re.search(r"label: '([^']*)'", line)[1] for line, _ in visible]
    required = [section, ("这一杆距离较近，用中心以下的打点配合中力，就能让母球在碰到 8 号时接近定杆状态。"
                          "沿瞄准方向平顺出杆，母球撞开 8 号后基本停住，不需要靠突然收杆来制动。")]
    assert labels == required or labels == ["1", *required], labels
    return [frame for _, frame in visible]


def rect(line):
    x, y, w, h = map(float, re.search(
        r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}", line
    ).groups())
    return x, y, x + w, y + h


def intersection(a, b):
    return max(0, min(a[2], b[2]) - max(a[0], b[0])) * max(0, min(a[3], b[3]) - max(a[1], b[1]))


def check(base, scenes):
    figures = {row["file"]: row for row in json.loads((base / "frames.json").read_bytes())}
    for lang in ["zh-Hans", "zh-Hant", "en"]:
        for scene in scenes:
            name = f"lesson-missing{scene}-{lang}"
            png = name + ".png"
            meta = figures[png]
            tree = (base / (name + "-tree.txt")).read_bytes()
            assert sha256(tree).hexdigest() == meta["treeHash"]
            assert sha256((base / png).read_bytes()).hexdigest() == meta["sha256"]
            assert (meta["width"], meta["height"]) == (750, 1334)
            lines = tree.decode().splitlines()

            def frames(kind, key):
                return [rect(line) for line in lines if kind + "," in line and f"identifier: '{key}'" in line]

            top, = frames("Button", "tutorialScrollTopButton")
            bottom, = frames("Button", "tutorialScrollBottomButton")
            close, = frames("Button", "training.tutorial.close")
            for x1, y1, x2, y2 in [top, bottom]:
                assert x2 - x1 >= 44 and y2 - y1 >= 44 and 0 <= x1 < x2 <= 375 and 0 <= y1 < y2 <= 667
            assert top[3] <= bottom[1]
            section, count = SECTIONS[scene]
            texts = frames("StaticText", "tutorialSection_" + section)
            if scene == "First":
                texts = first_texts(lines, section)
            else:
                assert len(texts) == count, (name, texts)
            if scene in ("Top", "Expanded"):
                banner = frames("StaticText", "tutorialTranslationFallback")
                assert len(banner) == int(lang != "zh-Hans")
                assert all(close[3] <= frame[1] < frame[3] <= top[1] for frame in banner)
            area = sum(intersection(button, frame) for button in (top, bottom) for frame in texts)
            gap = top[1] - max(t[3] for t in texts)
            print(name, len(texts), "frames, arrow intersection", round(area, 1), "pt², gap", round(gap, 1), "pt")
            # Record the half sheet as observed, including overlaps and offscreen lines.
            if scene != "Top":
                assert area == 0 and gap >= 0
                assert all(0 <= x1 < x2 <= 375 and close[3] <= y1 < y2 <= 667 for x1, y1, x2, y2 in texts)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("expanded", type=Path, nargs="?")
    args = parser.parse_args()
    check(args.original, ["Top", "Card", "First"])
    if args.expanded:
        check(args.expanded, ["End", "Expanded"])
