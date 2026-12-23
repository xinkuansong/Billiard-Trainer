"""Check English layout using exported XCUITest trees. Run with an evidence folder and a job."""
import argparse
import json
from pathlib import Path
from urllib.parse import unquote

from verify_reading import inside, nodes, risk


def frame(items, role, token):
    matches = [rect for line, rect in items if role in line and token in line]
    if len(matches) != 1:
        raise ValueError(f"{role} {token}: found {len(matches)}")
    return matches[0]


def width(rect):
    return round(rect[2] - rect[0], 2)


def height(rect):
    return round(rect[3] - rect[1], 2)


def composer(read):
    for state in ("readonly", "free"):
        items = read(f"language-composer-{state}-en")
        row = frame(items, "Button,", "'tryout.mode'")
        title, sequence, free = [frame(items, "StaticText,", f"label: '{word}'")
                                 for word in ("Shot mode", "Sequence", "Free")]
        yield state, [width(row), height(sequence), height(free), round(free[0] - sequence[2], 1)], (
            min(width(row), height(row)) >= 44 and all(inside(row, x) for x in (title, sequence, free))
            and title[2] + 8 <= sequence[0] and sequence[2] + 10 <= free[0]
            and abs(height(sequence) - height(free)) < 1)


def statistics(read):
    for state in ("week", "month", "year"):
        items = read(f"language-stats-{state}-en")
        rects = [frame(items, "Button,", f"label: '{w}'") for w in ("Week", "Month", "Year")]
        date = frame(items, "StaticText,", "'statistics.ready'")
        yield state, [width(r) for r in rects], (
            rects[-1][2] < date[0] and width(rects[1]) >= 60
            and all(min(width(r), height(r)) >= 44 for r in rects)
            and all(a[2] <= b[0] + 0.1 for a, b in zip(rects, rects[1:])))

    for state in ("language-angles-en", "check-all-en"):
        rect = frame(read(state), "Button,", "'statistics.quizFilter.all'")
        yield state, [width(rect), height(rect)], min(width(rect), height(rect)) >= 44

    items = read("routine-en-risk-last")
    yield "last column", [], risk(items)
    xs = [frame(read("routine-en-risk-" + state), "StaticText,", "label: 'Pressure'")[0]
          for state in ("first", "last", "back")]
    yield "row header", xs, min(xs) >= 0 and max(xs) - min(xs) <= 0.5


def membership(read):
    for state in ("large", "price-large", "legal-large"):
        items = read(f"language-membership-{state}-en")
        bar = max(frame(items, "Button,", f"'subscription.{key}'")[3] for key in ("restore", "close"))
        body = frame(items, "ScrollView,", "'subscription.scroll'")
        cta = frame(items, "Button,", "'subscription.purchase'")
        yield state, [bar, body[1], body[3], cta[1]], bar <= body[1] < body[3] <= cta[1] + 0.1


def pad(read):
    for page in ("Drills", "Practice"):
        for state in ("portrait", "landscape", "window", "restored"):
            items = read(f"R-pad-{page}-{state}")
            window = frame(items, "Window (Main)", "{{")
            field = frame(items, "TextField,", "'librarySearchField'")
            x = round(field[0] - window[0], 1)
            # At the recorded 375 pt window the three buttons end at x=62.
            # The search icon precedes the text by about 40.5 pt including the leading inset.
            safe = (width(window) == 375 and x - 40.5 >= 62) if state == "window" else abs(x - 56.5) < 1
            yield (page, state), [width(window), x, width(field)], inside(window, field) and safe


def preview(read):
    items = read("lesson-summaryPreview-en")
    colors = [frame(items, "Button,", f"label: '{word}'")
              for word in ("Black & white", "Midnight blue", "Deep purple")]
    gaps = [round(b[0] - a[2], 1) for a, b in zip(colors, colors[1:])]
    window = frame(items, "Window (Main)", "{{")
    yield "theme gaps", gaps, min(gaps) >= 7.5 and all(inside(window, x) for x in colors)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("job")
    checks = {"composer": composer, "statistics": statistics, "membership": membership,
              "pad": pad, "preview": preview}
    parser.add_argument("group", choices=checks)
    args = parser.parse_args()
    rows = json.loads((args.folder / (args.job + "-views") / "shots.json").read_text())
    def read(label):
        matches = [r for r in rows if r["label"] == label and r["tree"]]
        if len(matches) != 1:
            raise ValueError(f"{label}: found {len(matches)} trees")
        return list(nodes(args.folder / unquote(matches[0]["tree"])))

    failures = 0
    for label, values, ok in checks[args.group](read):
        print("PASS" if ok else "FAIL", label, values)
        failures += int(not ok)
    return int(failures > 0)


if __name__ == "__main__":
    raise SystemExit(main())
