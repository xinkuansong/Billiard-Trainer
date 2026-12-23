"""Verify the quiz result links against original captures and XCUI element frames."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import json

from check_guide_clearance import intersection, rect

TITLES = {"zh-Hans": "角度练习", "zh-Hant": "角度練習", "en": "Angle practice"}


def measure(tree, code, both=False):
    lines = [line.strip() for line in tree.splitlines()]
    window = rect(next(line for line in lines if line.startswith("Window (Main),")))
    buttons = [line for line in lines if line.startswith("Button,")]
    result = {}
    expected = {"anglePractice": TITLES[code]}
    if both:
        expected["reviewAiming"] = "How aiming works"
    for name, title in expected.items():
        matches = [line for line in buttons if f"identifier: 'geometric.{name}'" in line]
        if len(matches) != 1 or f"label: '{title}'" not in matches[0]:
            raise ValueError(f"{name}: {matches}")
        left, top, right, bottom = rect(matches[0])
        if (not (window[0] <= left < right <= window[2] and window[1] <= top < bottom <= window[3])
                or min(right - left, bottom - top) < 44 - 1e-8):
            raise ValueError(f"Outside or undersized {name}: {matches[0]}")
        result[name] = [left, top, right, bottom]
    if not both and any("identifier: 'geometric.reviewAiming'" in line for line in buttons):
        raise ValueError("Unexpected remedial link")
    if both:
        a, b = result["reviewAiming"], result["anglePractice"]
        if intersection(a, b):
            raise ValueError("Links overlap")
        result["axis"] = "vertical" if a[3] <= b[1] else "horizontal"
    return result


def check(review):
    frames = json.loads((review / "frames.json").read_bytes())

    def tree(name):
        prefix = "language-quiz-" + name
        entry, = [r for r in frames if r["file"] == prefix + ".png"]
        contents = (review / (prefix + "-tree.txt")).read_bytes()
        if sha256(contents).hexdigest() != entry["treeHash"] or sha256((review / entry["file"]).read_bytes()).hexdigest() != entry["sha256"]:
            raise ValueError(f"{name}: attachment digest mismatch")
        return contents.decode()

    result = {}
    for code in TITLES:
        for phase in ("answer", "recent"):
            name = phase + "-" + code
            result[name] = measure(tree(name), code)
    for large in (False, True):
        suffix = "-large-en" if large else "-en"
        name = "links" + suffix
        result[name] = measure(tree(name), "en", both=True)
        if large and result[name]["axis"] != "vertical":
            raise ValueError("Expected vertical links at the largest accessibility size")
        destination = "How aiming works" if large else "Training settings"
        if not any(line.strip().startswith("NavigationBar,") and f"identifier: '{destination}'" in line
                   for line in tree("destination" + suffix).splitlines()):
            raise ValueError(f"Missing navigation destination {destination}")
        result[name]["destination"] = destination
    return result


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("review", type=Path)
    args = parser.parse_args()
    print(json.dumps(check(args.review), ensure_ascii=False, indent=2))
