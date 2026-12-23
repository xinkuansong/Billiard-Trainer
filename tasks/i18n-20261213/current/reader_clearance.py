"""Independently check rendered guide controls in paired, hash-verified native captures."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import struct

from check_guide_clearance import intersection, rect


def analyze(lines, initial):
    def button(key):
        frame, = [rect(row) for row in lines if "Button," in row and "identifier: '" + key + "'" in row]
        return frame
    top = button("tutorialScrollTopButton")
    bottom = button("tutorialScrollBottomButton")
    close = button("training.tutorial.close")
    window, = [rect(row) for row in lines if 'Window (Main),' in row]
    for control in (top, bottom):
        x, y, right, end = control
        if not (window[0] <= x <= right-44 and right <= window[2] and
                close[3] <= y <= end-44 and end <= window[3]):
            raise ValueError("navigation frame")
    if top[3] > bottom[1]:
        raise ValueError("arrows overlap")
    # Evaluate against actual identifier-bearing descendants, clipping away the
    # background training page. The sheet may not occupy the device's full height.
    texts = [rect(row) for row in lines if 'StaticText,' in row and "identifier: 'tutorialSection_" in row]
    visible = [t for t in texts if t[3] > close[3] and t[1] < bottom[3]]
    if initial and len(visible) < 2:
        raise ValueError("missing intro")
    gaps = []
    for control in (top, bottom):
        for text in texts:
            if intersection(control, text):
                raise ValueError(f"arrow {control} covers text {text}")
            if text[1] < control[3] and text[3] > control[1]:
                gaps.append(max(control[0]-text[2], text[0]-control[2]))
    return dict(textFrames=len(visible), minSideGap=round(min(gaps), 2) if gaps else None,
                arrowFrames=[top, bottom], window=window)


def check(root, languages, stages):
    index = {r['file']: r for r in json.loads((root/'frames.json').read_bytes())}
    report = {}
    for lang in languages:
        for stage in stages:
            key = f"lesson-reader{stage}-{lang}"
            meta = index[key+'.png']
            png = (root/meta["file"]).read_bytes()
            tree = (root/(key+'-tree.txt')).read_bytes()
            if sha256(tree).hexdigest() != meta['treeHash'] or sha256(png).hexdigest() != meta['sha256']:
                raise ValueError(f"{key} version mismatch")
            result = analyze(tree.decode().splitlines(), stage == "Initial")
            x, y, right, end = result['window']
            width, height = struct.unpack(">II", png[16:24])
            if x or y or width * end != height * right:
                raise ValueError(f"{key} window/image mismatch")
            report[key] = result
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--languages", nargs='+', default=["zh-Hans", "zh-Hant", "en"])
    parser.add_argument("--initial-only", action="store_true")
    args = parser.parse_args()
    stages = ["Initial"] if args.initial_only else ["Initial", "FirstDrag", "SecondDrag"]
    print(json.dumps(check(args.root, args.languages, stages), indent=2))
