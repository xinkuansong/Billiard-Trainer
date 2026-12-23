"""Audit step-by-step native evidence, including offscreen titles and detail text."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import re

LANGS = ("zh-Hans", "zh-Hant", "en")
SECTIONS = {
    "theoryT05": ("chainFigure", "Steps", ("Last", "Zone", "Key", "Before", "Now")),
    "theoryT06": ("layerFigure", "Questions", ("Reach", "Angle", "Margin", "Risk")),
    "theoryT07": ("phaseFigure", "Steps", ("Identify", "Pair", "Timing")),
}
BOX = re.compile(r"\{\{([-\d.]+), ([-\d.]+)\}, \{([-\d.]+), ([-\d.]+)\}\}")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def strings(source):
    folder = source / "CuePhys/Core/Localization"
    table = json.loads((folder / "CueLanguagePilot.json").read_bytes())
    table["zh-Hans"] = dict(re.findall(
        r'case \.(theory\w+): return "([^"]+)"', (folder / "CueLanguage.swift").read_text()))
    return table


def rect(lines, marker):
    candidates = [line for line in lines if marker in line]
    if len(candidates) != 1 or not (box := BOX.search(candidates[0])):
        raise ValueError(f"Missing or ambiguous frame for {marker}")
    x, y, width, height = map(float, box.groups())
    if width <= 0 or height <= 0:
        raise ValueError(f"Empty frame for {marker}")
    return x, y, x + width, y + height


def locate(lines, label):
    x, y, right, bottom = rect(lines, "label: '" + label + "'")
    left, top, max_x, max_y = rect(lines, "Window (Main),")
    top = max(top, rect(lines, "NavigationBar,")[3])
    if not (left <= x and right <= max_x and top <= y and bottom <= max_y):
        raise ValueError(f"Not fully visible: {label}")
    return x, y, right, bottom


def check(base, table):
    frames = json.loads((base / "frames.json").read_bytes())
    inventory = {Path(f["file"]).stem: f for f in frames}
    if len(frames) != len(inventory):
        raise ValueError("Duplicate frames")
    rows = []

    def capture(scene, key):
        item = inventory[scene]
        image = base / (scene + ".png")
        tree = base / (scene + "-tree.txt")
        if digest(image) != item["sha256"] or digest(tree) != item["treeHash"]:
            raise ValueError(f"Changed evidence: {scene}")
        lines = tree.read_text().splitlines()
        box = locate(lines, table[lang][key])
        rows.append([lang, page, key, image.name, *box, table[lang][key]])
        return lines, box

    for lang in LANGS:
        for page, (fig, section, steps) in SECTIONS.items():
            prefix = f"language-theory-pattern-{lang}-{page}-{fig}"
            lines, _ = capture(prefix + "-steps", page + section)
            previous = -1
            for index, field in enumerate(steps, 1):
                scene = f"{prefix}-step-{index}"
                key = page + field
                title = key + ("Step" if page == "theoryT05" else "")
                body = key + "Detail"
                # The body sometimes requires a second scroll. Keep both positions.
                header_scene = scene + "-heading" if scene + "-heading" in inventory else scene
                capture(header_scene, title)
                detail_lines, detail = capture(scene, body)
                if rect(detail_lines, "label: '" + table[lang][title] + "'")[3] > detail[1]:
                    raise ValueError(f"Overlapping or reversed text in {scene}")
                for name in (title, body):
                    label = table[lang][name]
                    line = next(i for i, text in enumerate(lines) if "label: '" + label + "'" in text)
                    if line <= previous:
                        raise ValueError(f"Unexpected reading order: {name}")
                    previous = line
    return rows


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    records = check(args.base, strings(args.source))
    with args.output.open("w", newline="") as handle:
        writer = csv.writer(handle, delimiter="\t", lineterminator="\n")
        writer.writerow("language page key image left top right bottom text".split())
        writer.writerows(records)
    print(len(records), "full labels within native window and below navigation bar")
