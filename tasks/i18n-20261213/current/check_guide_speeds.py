"""Audit tutorial readouts against the recorded shots and T04 speed references.

Run on macOS with --source pointing at the frozen checkout and --output at a
fresh report folder. Never writes to the checkout or regenerates image files.
"""
from bisect import bisect_right
from collections import Counter
import argparse
import csv
import hashlib
import json
import math
from pathlib import Path
import subprocess
import tempfile

from check_content_map import check_board
from content import ROOT, SOURCES, fields, tutorial_groups, unique
from export_figures import batches

LANGUAGES = ("zh-Hans", "zh-Hant", "en")
BANDS = (1.2, 2.2, 3.6, 4.8)
NAMES = {
    "zh-Hans": ("轻推", "轻", "中", "中大", "大力"),
    "zh-Hant": ("輕推", "輕", "中", "中大", "大力"),
    "en": ("Very soft", "Soft", "Medium", "Firm", "Hard"),
}
ANCHORS = ("1.6", "2.4", "3.3", "4.4", "5.8")
LABELS = {
    "zh-Hans": ("轻", "中轻", "中", "中重", "大力"),
    "zh-Hant": ("輕", "中輕", "中", "中重", "大力"),
    "en": ("Soft", "Medium-soft", "Medium", "Medium-hard", "Hard"),
}


def recorded(source):
    resources = source / "CuePhys/Resources"
    shots = {}
    for group in batches().values():
        for identifier in group:
            path, _ = SOURCES[identifier]
            raw = (source / path.relative_to(ROOT)).read_bytes()
            fields(identifier, raw, figures=resources / "TutorialFigures")
            for token, lesson in tutorial_groups(identifier, json.loads(raw, object_pairs_hook=unique)):
                if token == "rules":
                    continue
                info = check_board(identifier, token, lesson, resources / "DrillBoards")
                recording = ROOT / "content/position_play/sequences" / info["file"]
                if hashlib.sha256(recording.read_bytes()).hexdigest() != info["sha256"]:
                    raise ValueError(f"recording mismatch: {recording.name}")
                for section in lesson["sections"]:
                    if "params" not in section:
                        continue
                    name = section["image"]
                    if name in shots:
                        raise ValueError(f"repeated image: {name}")
                    shots[name] = section["params"]
    if len(shots) != 612:
        raise ValueError(f"unexpected shot count: {len(shots)}")
    return shots


def fragment(text, start, end="\n}"):
    if text.count(start) != 1:
        raise ValueError(f"expected exactly one declaration: {start}")
    index = text.index(start)
    stop = text.index(end, index)
    return text[index:stop] + ("\n}" if end == "\n}" else "")


def read_swift(source, shots):
    app = source / "CuePhys"
    core = app / "Core"
    physics = (core / "Physics/BTPhysicsConstants.swift").read_text()
    spins = (core / "Components/BTSpinPad.swift").read_text()
    hud = (core / "Components/BTShotHUDBar.swift").read_text()
    dto = (app / "Data/Services/DrillContentService.swift").read_text()
    guide = (app / "Features/DrillLibrary/Views/TutorialReadout.swift").read_text()
    t04 = (app / "Features/AngleTraining/Theory/TheoryT04View.swift").read_text()
    loc = core / "Localization"
    program = "\n".join([
        "import Foundation",
        "enum CuePhysics {", fragment(physics, "static let miscueLimitFraction:", "\n"), "}",
        fragment(physics, "enum StrokePhysics {"),
        fragment(spins, "enum SpinDisplay {"), fragment(spins, "enum PowerDisplay {"),
        fragment(hud, "extension CueLanguage {"), fragment(dto, "struct TutorialShotParams:"),
        "enum TutorialReadout {", fragment(guide, "    static func tip(", "    var body:"), "}",
        fragment(t04, "private extension StrokePhysics.SpeedLevel {"),
        r"""
let input = try JSONDecoder().decode([String:TutorialShotParams].self,
                                      from: FileHandle.standardInput.readDataToEndOfFile())
let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
var errors = [String]()
let tables = CueLanguage.loadTranslations(read: { data }, report: { errors.append($0) })
precondition(errors.isEmpty, errors.joined(separator: "\n"))
var rows = [[String]]()
for language in CueLanguage.allCases {
    let code = language.rawValue
    let note = language.text(.theoryT04TableNote, in: tables)
    for level in StrokePhysics.SpeedLevel.allCases {
        let p = TutorialShotParams(spinX: 0, spinY: 0, velocity: Double(level.velocity))
        let speed = TutorialReadout.speed(p, language: language)
        rows.append([code, "anchor", level.t04Speed, level.t04Label(in: language), speed, note])
    }
    for (name, p) in input.sorted(by: { $0.key < $1.key }) {
        rows.append([code, "guide", name, TutorialReadout.tip(p, language: language),
                     TutorialReadout.speed(p, language: language)])
    }
}
FileHandle.standardOutput.write(try JSONEncoder().encode(rows))
"""])
    with tempfile.TemporaryDirectory() as temp:
        driver = Path(temp) / "main.swift"
        driver.write_text(program)
        binary = Path(temp) / "read-speeds"
        subprocess.run(["xcrun", "--sdk", "macosx", "swiftc", "-swift-version", "5", "-DDEBUG",
                        loc / "CueLanguage.swift", driver, "-o", binary], check=True)
        packet = loc / "CueLanguagePilot.json"
        # CueLanguage.text(_:) in the T04 extension reads the executable bundle.
        (Path(temp) / packet.name).write_bytes(packet.read_bytes())
        return json.loads(subprocess.check_output([binary, packet], input=json.dumps(shots).encode()))


def expected_tip(shot, code):
    # Recorded offsets are in units of ball radius. The miscue limit is 0.5 R.
    english = code == "en"
    parts = []
    for axis, plus, minus in [("spinY", "High " if english else "高", "Low " if english else "低"),
                              ("spinX", "Left " if english else "左", "Right " if english else "右")]:
        value = shot[axis]
        magnitude = math.floor(abs(value) * 200 + 0.5)
        if magnitude:
            parts.append(f"{plus if value > 0 else minus}{magnitude}%")
    return " · ".join(parts) if parts else ("Center" if english else "中心球")


def paired(note, code, label, speed):
    # A note may contain both readouts yet assign each to the opposite reference.
    quoted = label if code == "en" else f"「{label}」"
    start = note.find(quoted)
    number = note.find(" m/s", start)
    return start >= 0 and number >= 0 and note[start:number + 4].endswith(speed)


def validate(rows, shots):
    expected = {(lang, kind, key) for lang in LANGUAGES
                for kind, names in (("anchor", ANCHORS), ("guide", shots)) for key in names}
    reports = {"anchor": [], "guide": []}
    for code, kind, key, label, speed, *extra in rows:
        if (code, kind, key) not in expected:
            raise ValueError(f"unexpected or duplicate {code}/{kind}/{key}")
        expected.remove((code, kind, key))
        if kind == "anchor":
            velocity = float(key)
            target = LABELS[code][ANCHORS.index(key)]
            note, = extra
            if key in ("2.4", "4.4") and not paired(note, code, label, speed):
                raise ValueError(f"missing guide comparison {code}/{key}: {note}")
        else:
            velocity = shots[key]["velocity"]
            target = expected_tip(shots[key], code)
        band = bisect_right(BANDS, velocity)
        want = f"{NAMES[code][band]} · {velocity:.1f} m/s"
        if (label, speed) != (target, want):
            raise ValueError(f"{code}/{key}: got {label}, {speed}, expected {target}, {want}")
        edge = band != bisect_right(BANDS, float(f"{velocity:.1f}"))
        reports[kind].append([key, code, label, velocity, speed, edge])
    if expected:
        raise ValueError(f"missing {len(expected)} readings including {min(expected)}")
    return reports


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    shots = recorded(args.source)
    reports = validate(read_swift(args.source, shots), shots)
    args.output.mkdir(parents=True, exist_ok=False)
    for kind, rows in reports.items():
        with (args.output / f"{kind}.tsv").open("w") as out:
            writer = csv.writer(out, delimiter="\t", lineterminator="\n")
            writer.writerow(["identity", "language", "label", "velocity", "guide", "roundedAcrossBoundary"])
            writer.writerows(rows)
        print(kind, len(rows), dict(Counter(row[1] for row in rows)))
    for row in reports["guide"]:
        if row[-1] and row[1] == "en":
            print(*row[:-1])


if __name__ == "__main__":
    main()
