"""Reject screenshots taken mid-rotation even if XCTest reports a landscape frame.

Only for the fixed bank and kick fixtures, where the object ball is yellow #1.
Use the full, orientation-correct native image. Compare a high-saturation yellow
core with the projected 1 ball in window points, independently of the AX tree.
"""
from argparse import ArgumentParser
from pathlib import Path
from math import hypot, ceil, floor
import json
import re
import subprocess

from check_rail_clearance import check


def verify_core(points, center, radius, scale):
    if scale not in (2, 3) or not 3 <= radius <= 10:
        raise ValueError("Unknown test scale or ball size")
    inner = radius * 0.7
    x, y = center
    mask = {(i, j) for i in range(floor((x - inner) * scale), ceil((x + inner) * scale))
            for j in range(floor((y - inner) * scale), ceil((y + inner) * scale))
            if hypot((i + 0.5) / scale - x, (j + 0.5) / scale - y) < inner}
    fraction = len(mask.intersection(map(tuple, points))) / len(mask)
    if fraction < 0.6:
        raise ValueError(f'Yellow ball absent at the projected position ({fraction:.2%})')
    return fraction


def measure(folder, item):
    path = Path(item['file'])
    if path.parent != folder:
        raise ValueError('Wrong image folder')
    stem = path.stem
    tree = (folder / (stem + '-tree.txt')).read_text()
    window, = [s for s in tree.splitlines() if s.strip().startswith('Window (Main),')]
    size = re.search(r'\{\{0.0, 0.0\}, \{([\d.]+), ([\d.]+)\}\}', window)
    scale = item['width'] / float(size[1])
    if scale != item['height'] / float(size[2]):
        raise ValueError('Image and AX window differ')
    text = (folder / (stem + '-clearance-tree.txt')).read_text()
    matched = re.search(r'^_1 at ([\d.]+),([\d.]+) diameter ([\d.]+) ', text, re.M)
    if not matched:
        raise ValueError('No 1 ball in probe')
    x, y, diameter = map(float, matched.groups())
    return verify_core(item['yellow'], (x, y), diameter / 2, scale)


def verify(folder):
    images = []
    for topic in ('bank', 'kick'):
        rows = list(check(folder, topic))
        images.extend(sorted({folder / f'language-{r[1]}-{r[2]}-{r[3]}.png' for r in rows}))
    if len(images) != 12:
        raise ValueError('Expected both prompts in three languages for both pages')
    source = Path(__file__).with_name('rail_pixels.swift')
    lines = subprocess.check_output(['xcrun', 'swift', source, *images], text=True).splitlines()
    if [Path(json.loads(line)['file']) for line in lines] != images:
        raise ValueError('Missing or reordered native image')
    failed = []
    for line in lines:
        item = json.loads(line)
        try:
            print(folder.name, Path(item['file']).stem, round(measure(folder, item), 3))
        except ValueError as e:
            print(folder.name, Path(item['file']).stem, e)
            failed.append(item['file'])
    if failed:
        raise ValueError(f'{len(failed)} screenshots are inconsistent with their projections')


if __name__ == '__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('folders', nargs='+', type=Path)
    for folder in cli.parse_args().folders:
        verify(folder)
