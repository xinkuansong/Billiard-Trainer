"""Check English phone grids from XCUITest accessibility trees at the top of each list."""

import re
import sys
from pathlib import Path

FRAME = re.compile(r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}")
IDENTIFIER = re.compile(r"identifier: '([^']+)'")
SCENES = ("library", "intro", "practice", "position")


def verify(directory, scene, practice_ids):
    path = directory / f"grid-{scene}-en-tree.txt"
    cards = []
    headers = []
    bottom = None
    for line in path.read_text(encoding="utf-8").splitlines():
        frame = FRAME.search(line)
        if not frame:
            continue
        x, y, w, h = map(float, frame.groups())
        if "TabBar," in line:
            bottom = y
        match = IDENTIFIER.search(line)
        if not match:
            continue
        key = match.group(1)
        if key.startswith("librarySectionHeader_"):
            headers.append(y + h)
        if "Button," not in line:
            continue
        is_card = (key.startswith("drillCard_drill_") if scene in ("library", "intro")
                   else key in practice_ids)
        if is_card:
            cards.append((x, y, w, h))

    if not headers or bottom is None:
        raise ValueError(f"{scene} 缺少分组标题或底栏")
    top = min(headers)
    visible = [(x, y, w) for x, y, w, h in cards if top <= y and y + h <= bottom]
    columns = sorted({x for x, _, _ in visible})
    print(f"{scene} 完整卡 {len(visible)}，横坐标 {columns}")
    if len(columns) != 2 or len(visible) < 2:
        return False
    left, right = visible[:2]
    return (abs(left[1] - right[1]) < 0.5 and left[0] + left[2] < right[0]
            and abs(left[2] - right[2]) < 0.5)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Usage: python3 verify_grid.py <directory with grid-*-en-tree.txt>")
    catalog = Path(__file__).with_name("cards.tsv").read_text(encoding="utf-8")
    identifiers = {row.split("\t")[3] for row in catalog.splitlines() if row.startswith("G2\t")}
    results = [verify(Path(sys.argv[1]), scene, identifiers) for scene in SCENES]
    sys.exit(0 if all(results) else 1)
