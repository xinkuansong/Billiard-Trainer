"""Check selected geometry in the saved English XCUITest trees."""
import argparse
from pathlib import Path
import re
import sys

FRAME = re.compile(r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}")


def nodes(path):
    for line in path.read_text(encoding="utf-8").splitlines():
        match = FRAME.search(line)
        if match:
            x, y, width, height = map(float, match.groups())
            yield line, (x, y, x + width, y + height)


def inside(outer, inner):
    return (outer[0] - 0.5 <= inner[0] < inner[2] <= outer[2] + 0.5
            and outer[1] - 0.5 <= inner[1] < inner[3] <= outer[3] + 0.5)


def sidebar(items):
    """Reserve the width of the leading selection marker in each selected button."""
    for index, (line, rect) in enumerate(items):
        if "Button," not in line or "identifier: 'angleHomeTab_" not in line or ", Selected" not in line:
            continue
        label = re.search(r"label: '([^']+)'", line)
        if not label:
            return False
        for child, box in items[index + 1:]:
            if "Button," in child:
                break
            if "StaticText," in child and label.group() in child:
                gap = box[0] - rect[0] - 3
                print(f"{label[1]} · 文字距选中条 {gap:.1f} pt")
                return gap > 0 and inside(rect, box) and min(rect[2] - rect[0], rect[3] - rect[1]) >= 44
        break
    return False


def risk(items):
    """Check the context of the final data column, even with an offscreen AX label."""
    window = next((r for line, r in items if "Window (Main)" in line), None)
    labels = ["Pressure", "Compare", "Look beyond", "Reliability", "Confidence alone"]
    rects = {name: [r for line, r in items if "StaticText," in line and f"label: '{name}'" in line]
             for name in labels}
    if not window or any(len(v) != 1 for v in rects.values()):
        return False
    row, compare, last, control, value = [rects[name][0] for name in labels]
    print(f"Pressure x={row[0]:.1f} pt · Confidence alone x={value[0]:.1f} pt")
    if not all(inside(window, v[0]) for v in rects.values()):
        return False
    return (abs(row[1] - value[1]) <= 2 and abs(control[1] - value[1]) <= 2
            and abs(compare[1] - last[1]) <= 2 and compare[2] < last[0]
            and row[2] < control[0] and control[2] < value[0])


def compact_empty(items):
    """The 360 × 639 compatibility fixture needs two visible lines of hint text."""
    def first(kind, label):
        return next((r for line, r in items if kind in line and label in line), None)

    window = first("Window (Main)", "")
    bar = first("TabBar,", "")
    hint = first("StaticText,", "label: 'Try another search or browse by category.'")
    if not window or not bar or not hint:
        return False
    width = window[2] - window[0]
    height = window[3] - window[1]
    if (round(width), round(height)) != (360, 639):
        return False
    # The magnifying-glass button has the same label and sits above the hint.
    action = next((r for line, r in items if "Button," in line
                   and "label: 'Browse all drills'" in line and r[1] >= hint[3]), None)
    if not action:
        return False
    print(f"说明高 {hint[3] - hint[1]:.1f} pt · 按钮距底栏 {bar[1] - action[3]:.1f} pt")
    return (inside(window, hint) and inside(window, action)
            and hint[3] - hint[1] >= 40 and action[3] <= bar[1])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    checks = {"sidebar": sidebar, "risk": risk, "compact-empty": compact_empty}
    parser.add_argument("scene", choices=checks)
    parser.add_argument("files", type=Path, nargs="+")
    args = parser.parse_args()
    check = checks[args.scene]
    results = []
    for path in args.files:
        ok = check(list(nodes(path)))
        print(path.name, "PASS" if ok else "FAIL / 缺证")
        results.append(ok)
    sys.exit(0 if all(results) else 1)
