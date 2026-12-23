"""Check expanded help answers against their frozen text, link and primary window."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re

from check_guide_clearance import rect


TOPICS = (
    ("helpScheduleAnswer", "helpBrowsePlans"),
    ("helpManualAnswer", "historyManual"),
    ("helpNotesAnswer", "helpViewNotes"),
    ("helpReminderAnswer", "helpSetReminders"),
    ("helpRestoreAnswer", "helpOpenSettings"),
)
LANGUAGES = ("zh-Hans", "zh-Hant", "en")


def expected_screens():
    for code in LANGUAGES:
        for i, keys in enumerate(TOPICS):
            yield f"help-{i}-{code}", code, keys
        yield f"help-account-{code}", code, TOPICS[-1]
        yield f"help-local-{code}", code, ("syncGuestLocalOnly", "helpOpenSettings")
    yield "help-offline-en", "en", TOPICS[-1]
    yield "help-age-en", "en", ("loginAgeLocal", "helpOpenSettings")


def main_window(text):
    lines = text.splitlines()
    start, = [i for i, line in enumerate(lines) if line.strip().startswith("Window (Main),")]
    window = rect(lines[start])
    content = []
    for line in lines[start+1:]:
        if line.strip().startswith(("Window,", "Window (Main),")):
            break
        if line.strip():
            content.append(line)
    return window, content


def check_membership_notice(text, message):
    """Check the sheet itself. The profile underneath can contain the same full text."""
    window, lines = main_window(text)

    def frame(rows, kind, token):
        line, = [row for row in rows if row.strip().startswith(kind + ",") and token in row]
        return rect(line)

    index, = [i for i, line in enumerate(lines)
              if line.strip().startswith("ScrollView,") and "identifier: 'subscription.scroll'" in line]
    scroll = rect(lines[index])
    depth = len(lines[index]) - len(lines[index].lstrip())
    content = []
    for line in lines[index + 1:]:
        # Embedded newlines in SwiftUI labels have no indentation in XCTest dumps.
        if "{{" not in line:
            continue
        if len(line) - len(line.lstrip()) <= depth:
            break
        content.append(line)
    notice = frame(content, "StaticText", f"label: '{message}'")
    product = frame(content, "Button", "identifier: 'subscription.product.")
    restore = frame(lines, "Button", "identifier: 'subscription.restore'")
    purchase = frame(lines, "Button", "identifier: 'subscription.purchase'")
    left, top, right, bottom = window
    if not (max(left, scroll[0]) <= notice[0] < notice[2] <= min(right, scroll[2])
            and max(top, scroll[1], restore[3]) <= notice[1] < notice[3]
            <= min(bottom, scroll[3], product[1], purchase[1])):
        raise ValueError(f"notice {notice}, product {product}, purchase {purchase}, restore {restore}, scroll {scroll}")
    return notice, product[1], purchase[1]


def check_tree(text, answer, action):
    window, rows = main_window(text)
    content = [line.strip() for line in rows]

    def match(kind, label=None):
        line, = [line for line in content if line.startswith(kind + ",")
                 and (label is None or f"label: '{label}'" in line)]
        return rect(line)

    nav = match("NavigationBar")
    body = match("StaticText", answer)
    link = match("Button", action)
    left, top, right, bottom = window
    if not (top <= nav[1] < nav[3] <= body[1] < body[3] <= link[1] < link[3] <= bottom
            and all(left <= x1 < x2 <= right for x1, _, x2, _ in (body, link))):
        raise ValueError(f"window {window}, nav {nav}, answer {body}, action {link}")
    return body[1] - nav[3], bottom - body[3], bottom - link[3]


def check(review, source):
    base = source / "CuePhys/Core/Localization"
    table = json.loads((base / "CueLanguagePilot.json").read_bytes())
    table["zh-Hans"] = dict(re.findall(r'case \.(\w+): return "([^"\n]*)"', (base / "CueLanguage.swift").read_text()))
    frames = json.loads((review / "frames.json").read_bytes())
    results = {}
    for scene, lang, (body, link) in expected_screens():
        name = "language-" + scene
        try:
            png = review / (name + ".png")
            entry, = [r for r in frames if r["file"] == png.name]
            tree = (review / (name + "-tree.txt")).read_bytes()
            if sha256(png.read_bytes()).hexdigest() != entry["sha256"] or sha256(tree).hexdigest() != entry["treeHash"]:
                raise ValueError("attachment digest mismatch")
            answer = table[lang][body].replace("{app}", "CuePhys")
            results[scene] = check_tree(tree.decode(), answer, table[lang][link])
        except (ValueError, KeyError, AttributeError, OSError) as exc:
            raise ValueError(f"{scene}: {exc}") from exc
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("review", type=Path, help="native review folder with frames.json and original attachments")
    parser.add_argument("source", type=Path, help="frozen source for this build")
    args = parser.parse_args()
    print(json.dumps(check(args.review, args.source), indent=2))
