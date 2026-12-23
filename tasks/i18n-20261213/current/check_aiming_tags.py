"""Measure both sets of localized diagram captions in the 375/402 pt portrait galleries."""
import argparse
import hashlib
import itertools
import json
from pathlib import Path
import re

from check_guide_clearance import intersection, rect

TAGS = {
    "zh-Hans": ("母球", "目标球", "假想球", "瞄准线", "进球线", "接触点", "瞄准点"),
    "zh-Hant": ("母球", "目標球", "假想球", "瞄準線", "進球線", "接觸點", "瞄準點"),
    "en": ("Cue ball", "Object ball", "Ghost ball", "Aim line", "OB line", "Contact", "Aim point"),
}


def measure(tree, code, figure):
    lines = [line.strip() for line in tree.splitlines()]
    window = rect(next(line for line in lines if line.startswith("Window (Main),")))
    if window[2] not in (375, 402) or window[3] <= window[2]:
        raise ValueError("Recheck card margins for this viewport")
    # The two document cards have 16 pt outer and 16 pt inner margins.
    labels = [(re.search(r"label: '([^']*)'", line)[1], rect(line), line)
              for line in lines if line.startswith("StaticText,") and "label: '" in line]
    anchors = [r[1] for name, r, _ in labels if name == "θ 32°" and 0 <= r[1] < window[3]]
    if len(anchors) != 1:
        raise ValueError(f"Expected one visible angle: {anchors}")
    # Exclude the term definitions under the figure and the other drawing off screen.
    expected = TAGS[code][:5 if figure == "cut" else 7] + ("θ 32°",)
    capsules = {}
    for tag in expected:
        frames = [(r, line) for name, r, line in labels if name == tag and -120 < r[1] - anchors[0] < 80]
        if len(frames) != 1:
            raise ValueError(f"{tag}: {frames}")
        (x, y, right, bottom), line = frames[0]
        if not (x < right and y < bottom):
            raise ValueError(f"Empty tag {tag}")
        # With an identifier on BTFigureTag, AX exposes the padded capsule.
        # Older trees and other labels expose just the Text inside it.
        if "identifier: 'aim." in line:
            expected_id = "aim.cut.cue" if figure == "cut" else "aim.terms.cue"
            if tag != TAGS[code][0] or f"identifier: '{expected_id}'" not in line or abs(bottom - y - 15) > 0.5:
                raise ValueError(f"Unexpected caption bounds: {line}")
            capsules[tag] = [x, y, right, bottom]
        else:
            if abs(bottom - y - 12) > 0.5:
                raise ValueError(f"Unexpected text bounds: {line}")
            capsules[tag] = [round(v, 2) for v in (x - 5, y - 1.5, right + 5, bottom + 1.5)]
    margin = min(min(r[0] - 32, window[2] - 32 - r[2]) for r in capsules.values())
    overlaps = [pair for pair in itertools.combinations(capsules, 2)
                if intersection(*(capsules[tag] for tag in pair)) > 0]
    if margin < 0 or overlaps or any(r[1] < 0 or r[3] > window[3] for r in capsules.values()):
        raise ValueError(f"margin={margin:.2f} overlaps={overlaps} capsules={capsules}")
    return {"minSideMargin": round(margin, 2), "capsules": capsules}


def check(review, quiz_review):
    result = {}
    for code in TAGS:
        for figure in ("terms", "cut", "quiz") if code == "en" else ("terms", "cut"):
            name = "language-quiz-destination-large-en" if figure == "quiz" else f"aim-{figure}-{code}"
            source = quiz_review if figure == "quiz" else review
            frames = json.loads((source / "frames.json").read_bytes())
            row, = [r for r in frames if r["file"] == name + ".png"]
            tree = (source / (name + "-tree.txt")).read_bytes()
            if (hashlib.sha256(tree).hexdigest() != row["treeHash"]
                    or hashlib.sha256((source / row["file"]).read_bytes()).hexdigest() != row["sha256"]):
                raise ValueError(f"{name}: attachment digest mismatch")
            result[name] = measure(tree.decode(), code, figure)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("review", type=Path)
    parser.add_argument("--quiz-review", type=Path)
    args = parser.parse_args()
    print(json.dumps(check(args.review, args.quiz_review or args.review), ensure_ascii=False, indent=2))
