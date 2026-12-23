"""Recompute clearance from archived rail-practice XCTest geometry in landscape points."""
from argparse import ArgumentParser
import ast
import csv
from hashlib import sha256
import json
from math import hypot, isclose, isfinite
from pathlib import Path
import re


def check_frames(tree, identifier, prompt, stage):
    # XCTest prints AX frames to a tenth of a point. Never pair a portrait probe
    # or an expired notice with a later landscape screenshot.
    for name, expected in ((identifier, prompt), ('table.scene', stage)):
        rows = [line for line in tree.splitlines() if f"identifier: '{name}'" in line]
        if len(rows) != 1:
            raise ValueError(f"Expected exactly one frame for {name}")
        found = re.search(r"\{\{([\d.-]+), ([\d.-]+)\}, \{([\d.-]+), ([\d.-]+)\}\}", rows[0])
        if not found or not all(isclose(float(a), b, abs_tol=0.051) for a, b in zip(found.groups(), expected)):
            raise ValueError(f"Unmatched capture for {name}")


def distances(text, *, tree=None, identifier=None):
    lines = text.splitlines()
    if not lines:
        raise ValueError("Empty geometry")
    header = re.fullmatch(r'text (\(.*?\)) scene (\(.*?\)) probeBytes (\d+)', lines[0])
    if not header or not int(header[3]):
        raise ValueError("Missing scene or probe")
    x, y, w, h = ast.literal_eval(header[1])
    sx, sy, sw, sh = ast.literal_eval(header[2])
    if sw <= sh:
        raise ValueError(f"Expected a landscape stage, found {sw} × {sh}")
    if min(w, h, sw, sh) <= 0 or not all(isfinite(v) for v in (x, y, w, h, sx, sy, sw, sh)):
        raise ValueError("Invalid geometry")
    viewport = None
    if tree is not None:
        check_frames(tree, identifier, (x, y, w, h), (sx, sy, sw, sh))
        if identifier == "twoBall.result":
            rows = [row for row in tree.splitlines() if "ScrollView," in row
                    and "identifier: 'teaching.informationViewport'" in row]
            if len(rows) != 1:
                raise ValueError("Expected one score viewport")
            bounds = re.search(r"\{\{([\d.-]+), ([\d.-]+)\}, \{([\d.-]+), ([\d.-]+)\}\}", rows[0])
            if not bounds:
                raise ValueError("Missing viewport bounds")
            viewport = tuple(map(float, bounds.groups()))
            vx, vy, vw, vh = viewport
            if min(vw, vh) < 44 or not (sx <= vx <= x and sy <= vy <= y and
                                        x + w <= vx + vw <= sx + sw and y + h <= vy + vh <= sy + sh):
                raise ValueError("Score outside its viewport or incomplete hit area")
    measured = {}
    for line in lines[1:]:
        match = re.fullmatch(r'(\w+) at ([^,]+),([^ ]+) diameter ([^ ]+) gap ([^ ]+)', line)
        if not match or match[1] in measured:
            raise ValueError("Missing or duplicate ball projection")
        a, b, diameter, stated = map(float, match.groups()[1:])
        if not all(isfinite(v) for v in (a, b, diameter, stated)) or diameter <= 0:
            raise ValueError("Invalid ball")
        gap = hypot(max(x - a, a - x - w, 0), max(y - b, b - y - h, 0)) - diameter / 2
        if not isclose(gap, stated, abs_tol=1e-5):
            raise ValueError("Projected clearance differs from reported value")
        if gap < 3:
            raise ValueError(f"{match[1]} has only {gap:.4f} pt clearance")
        if viewport:
            vx, vy, vw, vh = viewport
            full_gap = hypot(max(vx - a, a - vx - vw, 0), max(vy - b, b - vy - vh, 0)) - diameter / 2
            if full_gap < 3:
                raise ValueError(f"Score viewport clears {match[1]} by only {full_gap:.4f} pt")
        measured[match[1]] = gap
    if identifier == "twoBall.result":
        if set(measured) != {"cueBall", "_4", "_8"}:
            raise ValueError("Expected the cue ball and both fixed object balls")
    elif len(measured) != 2 or 'cueBall' not in measured or not any(re.fullmatch(r'_\d+', k) for k in measured):
        raise ValueError("Expected one cue ball and one object ball")
    return measured


def check(folder, topic):
    frames = json.loads((folder / 'frames.json').read_bytes())
    for code in ('zh-Hans', 'zh-Hant', 'en'):
        for phase in ('rails', 'result'):
            stem = f'language-{topic}-{code}-{phase}'
            image, = [f for f in frames if f['file'] == stem + '.png']
            for suffix, key in (('.png', 'sha256'), ('-tree.txt', 'treeHash')):
                if sha256((folder / (stem + suffix)).read_bytes()).hexdigest() != image[key]:
                    raise ValueError(f"Changed attachment for {stem}")
            geometry = folder / (stem + '-clearance-tree.txt')
            tree = (folder / (stem + '-tree.txt')).read_text()
            name = topic + ('.question' if phase == 'rails' else '.result')
            for key, gap in distances(geometry.read_text(), tree=tree, identifier=name).items():
                yield (folder.name, topic, code, phase, key, gap, sha256(geometry.read_bytes()).hexdigest())


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('reviews', type=Path, nargs='+')
    args = parser.parse_args()
    rows = []
    for review in args.reviews:
        for subject in ('bank', 'kick'):
            result = list(check(review, subject))
            print(review.name, subject, len(result), 'minimum', min(r[5] for r in result))
            rows.extend(result)
    with args.output.open('w', newline='') as file:
        writer = csv.writer(file, delimiter='\t', lineterminator='\n')
        writer.writerow(['批次', '页面', '语言', '阶段', '球', '净距 pt', '实测附件 SHA256'])
        writer.writerows(rows)
