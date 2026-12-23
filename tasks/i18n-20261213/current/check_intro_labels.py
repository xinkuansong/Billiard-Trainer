"""Check text on the selected tour page, including independently scrolled captions."""
import json
from pathlib import Path
import re

from check_guide_clearance import rect
from check_intro_inputs import ROOT

CHAPTERS = ("Aim", "Separation", "Spin", "Position", "Runout", "Plans")


def languages(location=ROOT / "CuePhys/Core/Localization"):
    tables = json.loads((location / "CueLanguagePilot.json").read_bytes())
    tables["zh-Hans"] = dict(re.findall(r'case \.(\w+): return "([^"\n]*)"',
                                       (location / "CueLanguage.swift").read_text()))
    return tables


def check_page(tree, table, index, has_caption, scrolled=False, *, film=False, code=None):
    key = "intro" + CHAPTERS[index]
    lines = tree.splitlines()
    main, = (rect(row) for row in lines if row.strip().startswith("Window (Main),"))

    def element(identifier, label):
        matches = [row for row in lines if f"identifier: 'onboarding.{identifier}'" in row]
        if len(matches) != 1 or f"label: '{label}'" not in matches[0]:
            raise ValueError(f"{identifier} expected {label!r}, found {matches!r}")
        bounds = rect(matches[0])
        if not main[0] <= bounds[0] < bounds[2] <= main[2]:
            raise ValueError(f"{identifier} outside window {bounds}")
        return bounds

    if film:
        prefix = "introFilm" + CHAPTERS[index]
        title = element(f"title.{index}", table[prefix + "Title"])
        body = element(f"message.{index}", table[prefix + "Body"])
        element(f"image.{index}", table[prefix + "Title"])
        element("skip", table["introSkip" if code == "zh-Hans" else "introSkipTour"])
        if index:
            element("back", table["back"])
        button = element("continue", table["introAboutYou" if index == 5 else "introContinue"])
        if not (title[3] <= body[1] and main[1] <= body[1] < body[3] <= button[1]):
            raise ValueError(f"tour title {title}, message {body}, button {button}")
        return

    element(f"title.{index}", f"{index + 1:02} / " + table[key])
    message = element(f"message.{index}", table[key + "Message"])
    art = element(f"image.{index}", table[key + "Image"])
    element("skip", table["introSkipTour"])
    element("back", table["back"])
    button = element("continue", table["introAboutYou" if index == 5 else "introContinue"])
    if message[3] >= art[1]:
        raise ValueError("message touches artwork")
    caption_id = f"caption.{index}"
    if has_caption:
        caption = element(caption_id, table[key + "Caption"])
        if art[3] >= caption[1] or (scrolled and not main[1] <= caption[1] < caption[3] <= button[1]):
            raise ValueError(f"caption {caption} artwork {art} button {button}")
    elif any(f"identifier: 'onboarding.{caption_id}'" in row for row in lines):
        raise ValueError(f"unexpected {caption_id}")


def check_tour(fetch, tables, *, film=True):
    checked = 0
    for code in ("zh-Hans", "zh-Hant", "en"):
        for index in range(len(CHAPTERS)):
            caption = not film and code != "zh-Hans" and index in (0, 1, 5)
            for step in (["tour", "caption"] if caption else ["tour"]):
                tree = fetch(f"language-{step}-{index}-{code}-accessibility").decode()
                check_page(tree, tables[code], index, caption, step == "caption", film=film, code=code)
                checked += 1
    return checked


def check_review(folder, tables, *, film=True):
    from hashlib import sha256

    rows = json.loads((folder / "frames.json").read_bytes())

    def fetch(name):
        row, = (item for item in rows if item["name"] == name)
        if (row["method"] != "CuePhysUITests/AccountLanguageUITests/testFirstRunTourAndCaptions"
                or Path(row["fn"]).name != row["fn"]):
            raise ValueError(f"unexpected capture source for {name}")
        data = (folder / "all" / row["fn"]).read_bytes()
        if sha256(data).hexdigest() != row["sha"]:
            raise ValueError(f"capture digest mismatch for {name}")
        return data

    return check_tour(fetch, tables, film=film)


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--legacy-art", action="store_true")
    parser.add_argument("--localization", type=Path, default=ROOT / "CuePhys/Core/Localization")
    args = parser.parse_args()
    print(check_review(args.folder, languages(args.localization), film=not args.legacy_art), "tour accessibility captures match")
