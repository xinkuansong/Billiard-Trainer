"""Audit the captured template card in the SE 3 failure state, including its floating action."""
from pathlib import Path
from hashlib import sha256
import json
import re
import sys

PREFIX = "trainingHome.template.edit.11111111-2222-3333-4444-555555555555"
EXPECT = {
    "zh-Hans": ("编辑模版，测试名字", "已在今日安排", "已练 3 次"),
    "zh-Hant": ("編輯範本，测试名字", "已排入今日訓練", "已練習 3 次"),
    "en": ("Edit template, 测试名字", "Scheduled today", "Practiced 3 times"),
}


def check(base):
    frames = {row["file"]: row for row in json.loads((base / "frames.json").read_bytes())}
    obscured = []
    for locale, (edit, scheduled, count) in EXPECT.items():
        name = f"lesson-templateFailure-{locale}"
        image = frames[name + ".png"]
        tree = (base / (name + "-tree.txt")).read_bytes()
        assert sha256(tree).hexdigest() == image["treeHash"]
        assert sha256((base / image["file"]).read_bytes()).hexdigest() == image["sha256"]
        assert (image["width"], image["height"]) == (750, 1334)
        lines = tree.decode().splitlines()

        def frame(identifier, text=""):
            line, = [line for line in lines if f"identifier: '{identifier}'" in line and text in line]
            x, y, w, h = map(float, re.search(
                r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}", line
            ).groups())
            assert 0 <= x < x + w <= 375 and 0 <= y < y + h <= 667, line
            return x, y, x + w, y + h

        action = frame("trainingHome.startTraining")
        cover = frame(PREFIX + ".cover", edit)
        assert cover[2] - cover[0] == cover[3] - cover[1] >= 44
        card = frame(PREFIX, edit)
        for label in (scheduled, count):
            status = frame(PREFIX + ".status", label)
            dx = min(action[2], status[2]) - max(action[0], status[0])
            dy = min(action[3], status[3]) - max(action[1], status[1])
            print(locale, label, "floating action intersection", round(max(0, dx) * max(0, dy), 1), "pt²")
            if dx > 0 and dy > 0:
                obscured.append((locale, label))
        if card[3] > action[1]:
            obscured.append((locale, "scroll farther to clear whole card"))
    if obscured:
        raise ValueError(obscured)


if __name__ == "__main__":
    check(Path(sys.argv[1]))
