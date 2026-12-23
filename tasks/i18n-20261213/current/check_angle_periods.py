"""Compare rolling period names with the selected controls in actual history captures."""
from hashlib import sha256
import json
from pathlib import Path

from check_guide_clearance import rect
from check_intro_labels import languages

PERIODS = {
    "zh-Hans": ("近一周", "近一个月"),
    "zh-Hant": ("近一週", "近一個月"),
    "en": ("1 week", "1 month"),
}


def validate_strings(tables):
    for code, expected in PERIODS.items():
        actual = tuple(tables[code][k] for k in ("statsAngleWeek", "statsAngleMonth"))
        if actual != expected:
            raise ValueError(f"{code}: expected {expected!r}, got {actual!r}")


def stats_viewport(tree, code):
    """Intersect the main window with the scroll view and exclude both pinned bars."""
    lines = [line.strip() for line in tree.splitlines()]

    def frame(kind, marker=""):
        row, = (line for line in lines if line.startswith(kind + ",") and marker in line)
        return rect(row)

    left, top, right, bottom = frame("Window (Main)")
    title = {"en": "Stats", "zh-Hans": "统计", "zh-Hant": "統計"}[code]
    header = frame("Button", f"label: '{title}', Selected")
    history = {"en": "History", "zh-Hans": "历史", "zh-Hant": "歷史"}[code]
    previous, = (rect(line) for line in lines if line.startswith("Button,")
                 and f"label: '{history}'" in line and "Selected" not in line)
    # At the default type size both segments fit one line. A second line
    # on the small device raised only the Stats button from 49.5 to 52.1.
    if abs(previous[1] - header[1]) > 0.1 or abs(previous[3] - header[3]) > 0.1:
        raise ValueError(f"uneven segment heights: {history} {previous}, {title} {header}")
    scroll = frame("ScrollView", "identifier: 'pro.authorized'")
    tabs = frame("TabBar")
    return (max(left, scroll[0]), max(top, header[3], scroll[1]),
            min(right, scroll[2]), min(bottom, tabs[1], scroll[3]))


def check_period(tree, code, selected):
    window = stats_viewport(tree, code)
    bounds = []
    for i, title in enumerate(PERIODS[code]):
        button, = (line for line in tree.splitlines()
                   if line.strip().startswith("Button,") and f"label: '{title}'" in line)
        if ("Selected" in button) != (selected == i):
            raise ValueError(f"wrong selection for {title}")
        x, y, right, bottom = rect(button)
        if not (window[0] <= x < right <= window[2] and window[1] <= y < bottom <= window[3]):
            raise ValueError(f"{title} at {(x, y, right, bottom)} outside stats viewport {window}")
        if min(right - x, bottom - y) < 43.9:
            raise ValueError(f"button smaller than 44 pt at reported precision: {title}")
        bounds.append((x, y, right, bottom))
    if bounds[0][2] > bounds[1][0]:
        raise ValueError("time filters overlap")
    return bounds


def check_empty(tree, code, table):
    left, top, right, bottom = stats_viewport(tree, code)
    rows = []
    for key in ("statsAngleFiltered", "statsAngleFilterHint"):
        label = table[key]
        row, = (rect(line) for line in tree.splitlines() if line.strip().startswith("StaticText,")
                and f"label: '{label}'" in line)
        if not (left <= row[0] < row[2] <= right and top <= row[1] < row[3] <= bottom):
            raise ValueError(f"{label}: {row} outside visible content {(left, top, right, bottom)}")
        rows.append(row)
        top = row[3]
    return rows


def read_capture(folder, rows, name):
    for stem in (name, name + "-tree"):
        row, = (r for r in rows if r["name"] == stem)
        filename = row["fn"]
        if Path(filename).name != filename or not row["method"].startswith(
                "CuePhysUITests/CueLanguageUITests/testAngleStatistics"):
            raise ValueError(stem)
        raw = (folder / "all" / filename).read_bytes()
        if sha256(raw).hexdigest() != row["sha"]:
            raise ValueError(f"digest mismatch for {stem}")
    return raw.decode()


def inspect(folder):
    rows = json.loads((folder / "frames.json").read_bytes())
    tables = languages()
    for code in PERIODS:
        for index in range(2):
            name = f"language-angle-period-{index}-{code}"
            print(name, check_period(read_capture(folder, rows, name), code, index))
        name = f"language-angle-empty-{code}"
        print(name, check_empty(read_capture(folder, rows, name), code, tables[code]))


if __name__ == "__main__":
    import sys
    validate_strings(languages())
    if len(sys.argv) > 1:
        inspect(Path(sys.argv[1]))
