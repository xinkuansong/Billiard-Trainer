"""Execute the actual practice and quiz string projections and bundle reader, without a simulator or a network."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

from content import ROOT, unique


def check(manifest=None):
    app = ROOT / "CuePhys"
    features = app / "Features"
    language = app / "Core/Localization/CueLanguage.swift"
    pilot = language.with_name("CueLanguagePilot.json")
    inputs = [language, pilot]

    def source(name):
        file = features / name / (name + "View.swift")
        inputs.append(file)
        return file.read_text()

    # Use the Swift methods as written, including their fall-through paths.
    def method(view, name):
        start = view.index("    func " + name + "(")
        return view[start:view.index("\n    }", start)] + "\n    }"

    position = method(source("TwoBallPractice"), "positionMessage")
    shot = method(source("AccuracyPractice"), "shotPracticeMessage")
    defense_view = source("DefensePractice")
    defense_start = defense_view.index("    private func defenseReason(")
    defense = defense_view[defense_start:defense_view.index("    func defenseMessage(", defense_start)]
    defense += method(defense_view, "defenseMessage")
    spatial = source("SpatialQuiz")
    start = spatial.rindex("private extension CueLanguage {", 0, spatial.index("static let spatialQuizKeys:"))
    quiz = spatial[start:spatial.index("\n}", start)] + "\n}"
    if manifest:
        origin = json.loads(manifest.read_bytes())["files"]
        for file in inputs:
            name = str(file.relative_to(ROOT))
            if origin[name]["sha256"] != sha256(file.read_bytes()).hexdigest():
                raise ValueError(f"Input has changed since the simulator snapshot: {name}")

    def mappings(body):
        return re.findall(r'case "([^"\n]+)": (?:return text\(\.(\w+)\)|\.(\w+))', body)

    def fixed(body):
        return [(raw, label or reason) for raw, label, reason in mappings(body)]

    position_pairs = fixed(position)
    # Defense maps a scratch directly as well as through the shared fallback.
    # Deduplicate identical pairs only. Conflicting keys must fail below.
    defense_pairs = list(dict.fromkeys(fixed(defense) + position_pairs))
    quiz_keys = re.findall(r'\.(\w+)', quiz.split("let keys: [Key] = [", 1)[1].split("]", 1)[0])
    labels = dict(re.findall(r'case \.(\w+): return "([^"\n]+)"', language.read_text()))
    tables = json.loads(pilot.read_bytes(), object_pairs_hook=unique)
    routes = {"position": position_pairs, "shot": fixed(shot) + position_pairs,
              "defense": defense_pairs, "quiz": [(labels[key], key) for key in quiz_keys]}
    required = {"position": "positionSaveShotFailed", "shot": "accuracyAimBlocked",
                "defense": "defensePathFailed", "quiz": "spatialResave"}
    for route, entries in routes.items():
        keys = {key for _, key in entries}
        if len(dict(entries)) != len(entries) or not {"multiQuotaFailed", required[route]} <= keys:
            raise ValueError(f"Missing or ambiguous keys in {route}")
    cases = []
    for route, entries in routes.items():
        for original, key in entries:
            cases.append([route, original, key, original, tables["zh-Hant"][key], tables["en"][key]])
        for original in ("", "未识别 · raw {key}  ", "暂时无法更新练习次数，请重试。 "):
            cases.append([route, original, "unmapped", original, original, original])

    main = "import Foundation\nextension CueLanguage {\n" + "\n".join([position, shot, defense]) + "\n}\n" + quiz + r'''
let cases = try JSONDecoder().decode([[String]].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
for row in cases {
    for (index, language) in [CueLanguage.simplified, .traditional, .english].enumerated() {
        let value: String
        switch row[0] {
        case "position": value = language.positionMessage(row[1])
        case "shot": value = language.shotPracticeMessage(row[1])
        case "defense": value = language.defenseMessage(row[1])
        case "quiz": value = language.spatialQuizMessage(row[1])
        default: fatalError("Unexpected message family")
        }
        guard value.utf8.elementsEqual(row[index + 3].utf8) else {
            fatalError("Unexpected \(row[0]) \(row[2]) in \(language.rawValue)")
        }
    }
}
print("Swift assertions", cases.count * 3)
'''
    with TemporaryDirectory() as folder:
        work = Path(folder)
        (work / pilot.name).write_bytes(pilot.read_bytes())
        (work / "main.swift").write_text(main)
        (work / "cases.json").write_text(json.dumps(cases, ensure_ascii=False))
        subprocess.run(["swiftc", "-swift-version", "5", "-DDEBUG", language, work / "main.swift",
                        "-o", work / "notices"], check=True)
        subprocess.run([work / "notices", work / "cases.json"], check=True)
    print("Mapped messages", {route: len(entries) for route, entries in routes.items()},
          "plus 3 unknown inputs per route in 3 languages")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path)
    check(parser.parse_args().manifest)
