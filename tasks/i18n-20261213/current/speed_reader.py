"""Prepare a single-language reading check from the guide and T04 native screens."""
import argparse
import base64
import csv
import json
from pathlib import Path

from check_theory_steps import locate, strings
from content import ROOT
from reader_review import digest, inputs, read, write_sheet
from rule_reader import passed

KEYS = ("guide", "spectrum", "reference")
METHOD = "TheorySpeedLanguageUITests/testFiveCueTipSpeedsInAllLanguages"


def prompts(code):
    if code == "en":
        return [
            ("guide", "The fourth shot", [],
             "What does 2.2 m/s measure in this picture? What does 48% describe?"),
            ("spectrum", "The five bars", [],
             "Which two speeds are immediately below and above Medium? What would you call those strokes at your table?"),
            ("reference", "Finding a matching speed", [],
             "How would those two speeds appear in a drill guide? If two shots read “Soft · 2.2 m/s” and "
             "“Medium · 2.2 m/s”, how would you explain the difference? Mark any confusing wording."),
        ]
    if code == "zh-Hant":
        return [
            ("guide", "第 4 桿", [],
             "圖中的 2.2 m/s 量的是什麼？48% 代表什麼？"),
            ("spectrum", "圖中的五段力道", [],
             "圖中「中」的左右兩邊各是多少？平常打球時怎麼稱呼這兩種力道？"),
            ("reference", "對照力道", [],
             "剛才那兩種力道在精講裡會怎麼顯示？如果一桿寫「輕 · 2.2 m/s」，另一桿寫「中 · 2.2 m/s」，你覺得名稱為什麼不同？哪些地方讓你看不懂？"),
        ]
    raise ValueError(code)


def names(code):
    return [f"lesson-sectionSwitch-{code}.png", f"language-theory-t04-{code}-spectrum.png",
            f"language-theory-t04-{code}-table-note.png"]


def validate_topics(meta):
    code = meta["locale"]
    if (meta.get("stage") != "speeds" or meta["questions"] != json.loads(json.dumps(prompts(code)))
            or list(meta["captures"]) != list(KEYS)
            or [item["file"] for item in meta["captures"].values()] != names(code)):
        raise ValueError("Wrong speed questions or screenshots")


def generate(root, batch, out, code):
    source = root / "work" / f"queue-{batch}" / "source"
    manifest = read(root / f"manifest-{batch}.json")
    receipt = read(root / f"remote-{batch}/fetch-verification.json")
    folder = root / f"review-{batch}"
    if (not receipt["verified"] or not receipt["evidence_available"] or
            receipt["job_id"] != "cue-lang-wave14-1215" + batch or
            receipt["snapshot_id"] != manifest["snapshot_id"] or
            not passed(read(folder / "tests.json")["testNodes"], METHOD)):
        raise ValueError("T04 needs a verified passing run")
    for file in ("Core/Localization/CueLanguage.swift", "Core/Localization/CueLanguagePilot.json",
                 "Features/AngleTraining/Theory/TheoryT04View.swift",
                 "Features/DrillLibrary/Views/TutorialReadout.swift", "Core/Components/BTSpinPad.swift",
                 "Core/Physics/BTPhysicsConstants.swift", "Core/Components/BTShotHUDBar.swift"):
        path = "CuePhys/" + file
        if any(digest((base / path).read_bytes()) != manifest["files"][path]["sha256"] for base in (source, ROOT)):
            raise ValueError(f"Recheck changed source {file}")
    _, frames, pilot = inputs(root, code, batch="zai")
    guide, graph, ref = names(code)
    proof = pilot["captures"]["sectionSwitch"]
    if proof["file"] != guide:
        raise ValueError(guide)
    lines = (root / "review-zai" / guide.replace(".png", "-tree.txt")).read_text().splitlines()
    locate(lines, "Low 48%, Medium · 2.2 m/s" if code == "en" else "低48%, 中 · 2.2 m/s")
    note = strings(source)[code]["theoryT04TableNote"]
    with Path(__file__).with_name("theory-speeds.tsv").open() as f:
        row, = [row for row in csv.DictReader(f, delimiter="\t") if row["key"] == "theoryT04TableNote"]
    if row[code] != note:
        raise ValueError("T04 note changed")
    intro = (["Reading shot speeds", "Use the three app screenshots and answer in your own words."] if code == "en"
             else ["怎麼看力道", "請對照三張 App 截圖，用自己的話回答。"])
    captures = dict(guide=proof)
    images = dict(guide=frames["sectionSwitch"])
    for key, name in (("spectrum", graph), ("reference", ref)):
        meta, = [m for m in read(folder / "frames.json") if m["file"] == name]
        image = (folder / name).read_bytes()
        tree = (folder / name.replace(".png", "-tree.txt")).read_bytes()
        if digest(image) != meta["sha256"] or digest(tree) != meta["treeHash"]:
            raise ValueError(f"Changed T04 image or tree {name}")
        lines = tree.decode().splitlines()
        if key == "spectrum":
            label, = [line.split("label: '", 1)[1].rstrip("'") for line in lines
                      if "identifier: 'theoryT04.spectrumFigure', label: '" in line]
            if not all(value in label for value in ("1.6", "2.4", "3.3", "4.4", "5.8")):
                raise ValueError("Incomplete reference series")
            locate(lines, label)
        else:
            locate(lines, note)
        captures[key] = dict(batch=batch, snapshot=receipt["snapshot_id"], **meta)
        images[key] = base64.b64encode(image).decode()
    write_sheet(code, prompts(code), images, dict(stage="speeds", locale=code, intro=intro,
                                                 captures=captures), out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("batch")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    for locale in ("en", "zh-Hant"):
        generate(args.root, args.batch, args.output, locale)
