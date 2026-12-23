"""Compare CueLanguage Swift callers with the three runtime tables. No simulator writes."""
import argparse
import csv
import hashlib
import json
import re
import shutil
import subprocess
import tempfile
from collections import Counter
from pathlib import Path

import remaining_ui as ui

HERE = Path(__file__).resolve().parent
LOCAL = ui.ROOT / "CuePhys/Core/Localization"
PILOT = LOCAL / "CueLanguagePilot.json"
TOKEN = re.compile(r"\{[A-Za-z]+\}")
WRAPPERS = {
    "countText": ["{count}"], "progress": ["{count}", "{index}"], "timeLabel": ["{time}"],
    "historyNumber": ["{count}"], "journalCount": ["{count}"], "named": ["{name}"],
    "libraryTitle": ["{title}"], "average": ["{score}"], "modeText": ["{mode}"],
    "ghostMillimeters": ["{value}"], "adjustmentValue": ["{value}"], "multiAmount": ["{amount}"],
}
# Variable keys selected outside the immediate method call. Only parameterized
# branches are listed. The file must both reference the key and contain the slot.
DYNAMIC = {
    ("TrainingHomeView", "countText", "key"): "homeCarryOne homeCarryOther homeEarlierOne homeEarlierOther",
    ("CueLanguage", "text", "body"): "weeklyNoticeBody",
    ("CueLanguage", "timeLabel", "action"): "skipRest expandRest",
    ("CueLanguage", "countText", "duration"): "secondOne secondOther",
    ("AccountDataCoordinator", "countText", "sessionKey"): "syncSessionOne syncSessionMany",
    ("AccountDataCoordinator", "countText", "scoreKey"): "syncScoreOne syncScoreMany",
    ("SubscriptionView", "text", "purchaseMessage"): "proSwitched",
    ("TrainingShareView", "text", "errorMessage"): "sharePhotoDenied",
    ("DrillSceneView", "countText", "stoppedShot.key"): "replayStoppedCue replayStoppedObject replayStoppedBoard",
    ("BTDailyLimitGate", "text", "key"): "practiceDaily practiceRemaining practiceRemainingMulti",
    ("TrainingProject", "text", "key"): "sceneRackOne sceneRackMany sceneQuestionOne sceneQuestionMany",
    ("TrainingQuestionBank", "text", "key"): "sceneFewLayouts sceneFewLayoutsOne",
    ("FreePlayView", "text", "key"): "multiPlanStatus multiTargetStatus",
    ("DefensePracticeView", "text", "label"): "defenseSafetyAX defensePathAX",
    ("DefensePracticeView", "text", "short"): "defenseRefBall defenseShotBall",
    ("DefensePracticeView", "text", "full"): "defenseRefBallAX defenseShotBallAX",
    ("DefensePracticeView", "countText", "title"): "defenseRoute",
    ("DailyHUDPanel", "form", "placement"): "dailyRuleWithHand dailyRuleWithHead",
    ("DrillTryoutBrief", "countText", "key"): "tryoutContinuous tryoutRepeat",
    ("HistorySummaryRow", "historyNumber", "language == .english ? label : .historyPlayedCount"):
        "historyPlayedCount historyQuestionOne historyQuestionMany",
    ("HistorySummaryRow", "historyNumber", "countKey"): "historyQuestionOne historyQuestionMany",
}
# Some callers consume a token in a later statement or share an extra argument
# with a second branch. Require the other statement, not a global key exemption.
SPECIAL = {
    ("GeometricAngleQuizView", "quizResult"): ('("{guess}°", Int(record.userAngle))',
                                               '("{actual}°", Int(round(record.actualAngle)))',
                                               "result.replaceSubrange(range, with: reading)"),
    ("TrainingReminderView", "homeWeekday"): ('template.replacingOccurrences(of: "{day}", with: abbreviation)',),
    ("SolverStageChrome", "solverContactNamed"): ('label.replacingOccurrences(of: "{thickness}", with: dynamicThickness(thickness))',),
    ("FreePlayView", "freeIllegalBall"): ('template.components(separatedBy: "{number}")',),
    ("TrainingQuestionBank", "sceneFewLayouts"): ('reason.replacingOccurrences(of: "{count}", with: String(count))',),
}
SPECIAL["TrainingQuestionBank", "sceneFewLayoutsOne"] = SPECIAL["TrainingQuestionBank", "sceneFewLayouts"]


def pairs(value):
    return sorted(TOKEN.findall(value))


def check_helpers(rows, root=ui.ROOT):
    """A caller cannot count the slots of a helper that stopped filling them."""
    found = Counter()
    variadic = {
        "form": r'replacingOccurrences(of: "{\($1.0)}", with: $1.1)',
        "styleText": 'replacingOccurrences(of: "{" + part.0 + "}", with: language.text(part.1))',
    }
    for row in rows:
        name = row["scope"]
        if row["argument"] != "key" or row["function"] not in ("text", "countText"):
            continue
        if name in WRAPPERS:
            supplied = WRAPPERS.get(row["function"], []) + row["replacements"]
            if sorted(supplied) != sorted(WRAPPERS[name]):
                raise ValueError(f"{name} changed its supplied slots: {supplied}")
        elif name in variadic:
            if variadic[name] not in (root / row["file"]).read_text():
                raise ValueError(f"Review the replacement loop in {name}")
        else:
            continue
        found[name] += 1
    if found != Counter([*WRAPPERS, *variadic]):
        raise ValueError(f"Missing or ambiguous template helper: {found}")
    return len(found)


def inspect_calls(rows, tables, root=ui.ROOT):
    primary = tables["zh-Hans"]
    expected = {k: pairs(v) for k, v in primary.items()}
    if set(tables) != {"zh-Hans", "zh-Hant", "en"}:
        raise ValueError("Wrong languages")
    for code, table in tables.items():
        if set(table) != set(primary):
            raise ValueError(f"Wrong keys: {code}")
        for k, value in table.items():
            if pairs(value) != expected[k]:
                raise ValueError(f"{code}/{k}: wrong placeholders")
    entries, seen, direct, dynamic, issues = [], set(), set(), set(), []
    files = {}
    for row in rows:
        path = row["file"]
        stem = Path(path).stem
        fn = row["function"]
        route = (stem, fn, row["argument"])
        via = "direct"
        keys = row["keys"]
        if route == ("FreePlayView", "text", "key") and row["scope"] != "selection":
            continue  # freeTableNotice also looks up plain messages
        if not keys and route in DYNAMIC:
            keys = DYNAMIC[route].split()
            via = "branch"
            dynamic.add(route)
        if not keys:
            continue
        slots = sorted(WRAPPERS.get(fn, []) + [s for s in row["replacements"] if "{" in s or s == "?"])
        for key in keys:
            need = expected.get(key)
            if need is None:
                if via == "branch" or slots:
                    issues.append(f"{path}:{row['line']} unknown {key}")
                continue
            if not (need or slots):
                continue
            if path not in files:
                files[path] = (root / path).read_text()
            source = files[path]
            if via == "branch" and not re.search(r"\." + re.escape(key) + r"\b", source):
                issues.append(f"{path} no longer selects {key}")
            offered = slots.copy()
            method = via
            anchors = SPECIAL.get((stem, key))
            if (stem, key) == ("FreePlayView", "freeIllegalBall") and row["expression"] != "CueLanguage.simplified.text(.freeIllegalBall)":
                anchors = None
            if anchors:
                if not all(a in source for a in anchors):
                    issues.append(f"{path} recheck {key} secondary substitution")
                offered += pairs(" ".join(anchors))
                method = "separate"
            if (stem, key) == ("KickPracticeView", "kickPairTask") and "kickManyTask" in keys:
                if offered == ["{count}"] and not need:
                    offered, method = [], "shared"
            if (stem, key) == ("DailyHUDPanel", "dailyRuleFoul") and "dailyRuleFoulRespot" in keys:
                if "{balls}" in offered and "{balls}" not in need:
                    offered.remove("{balls}")
                    method = "shared"
            if sorted(offered) != need:
                issues.append(f"{path}:{row['line']} {key} {slots} != {need}")
            if need:
                seen.add(key)
                if via == "direct":
                    direct.add(key)
            entries.append([key, method, " ".join(need), " ".join(slots), path, row["line"], fn, row["expression"]])
    missing = {k for k, fields in expected.items() if fields} - seen
    if missing:
        issues.append("No linked consumer: " + ", ".join(sorted(missing)))
    if set(DYNAMIC) != dynamic:
        issues.append("Unmatched branches: " + str(sorted(set(DYNAMIC) - dynamic)))
    return entries, dict(keys=len(expected), parameterized=len(seen), direct=len(direct),
                         variableOnly=len(seen-direct), methods=Counter(r[1] for r in entries), issues=issues)


def method(source, name):
    signature = "    func " + name + "("
    if source.count(signature) != 1:
        raise ValueError(f"Missing or ambiguous method {name}")
    start = source.index(signature)
    return source[start:source.index("\n    }", start) + 6]


def native(rows):
    # Use the application's table loader, enum and unmodified phone-side formatter
    # bodies. The small records below explicitly stand in for view model inputs.
    features = ui.ROOT / "CuePhys/Features"
    quiz = method((features / "AngleTraining/Views/GeometricAngleQuizView.swift").read_text(), "quizResultText")
    number = method((features / "History/Views/HistorySummaryRow.swift").read_text(), "historyNumber")
    names = {"formationDeleteBody", "formationCopyName", "historyManyDrills",
             "homeDeleteWarning", "homeManageTemplate", "homeManage"}
    calls = [(r["keys"][0], r["expression"]) for r in rows
             if len(r["keys"]) == 1 and r["keys"][0] in names]
    if Counter(k for k, _ in calls) != Counter({k: 2 if k in {"homeDeleteWarning", "homeManageTemplate"} else 1
                                               for k in names}):
        raise ValueError("Review changed title consumers")
    expressions = ",\n".join(expression for _, expression in calls)
    source = """
import Foundation
enum GeometricAngleViewModel {
    struct AnswerRecord { let actualAngle: Double; let userAngle: Double }
}
struct Sample { let name: String }
extension CueLanguage {
""" + quiz + "\n" + number + """
}
let tables = Dictionary(uniqueKeysWithValues: CueLanguage.allCases.map { lang in
    (lang.rawValue, Dictionary(uniqueKeysWithValues: CueLanguage.Key.allCases.map { ($0.rawValue, lang.text($0)) }))
})
print(String(decoding: try JSONEncoder().encode(tables), as: UTF8.self))
for language in CueLanguage.allCases {
    let sample = GeometricAngleViewModel.AnswerRecord(actualAngle: 47.6, userAngle: 45)
    let result = language.quizResultText(sample)
    print(String(decoding: try JSONEncoder().encode([language.rawValue, String(result.characters)]), as: UTF8.self))
    for raw in CommandLine.arguments.dropFirst() {
        let template = Sample(name: raw), plan = template, planToDelete: Sample? = template
        let first = raw, base = raw, title = raw, names = [first, "next"]
        let values = [
""" + expressions + """
        ]
        print(String(decoding: try JSONEncoder().encode(values), as: UTF8.self))
    }
}
"""
    probes = ["台灣 {name} / {title} · {count} %@ 100%", " 🎱 e\u0301\n{{title}} {count} ", "{count}{name}{index}"]
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        (work / "main.swift").write_text(source)
        exe = work / "probe"
        shutil.copy2(PILOT, work)
        subprocess.run(["xcrun", "swiftc", "-DDEBUG", "-swift-version", "5", LOCAL / "CueLanguage.swift",
                        work / "main.swift", "-o", exe], check=True)
        run = subprocess.run([exe, *probes], capture_output=True, check=True, text=True)
        if run.stderr.strip():
            raise ValueError(run.stderr[:300])
    results = iter(map(json.loads, run.stdout.splitlines()))
    tables = next(results)
    pilot = json.loads(PILOT.read_bytes())
    if pilot != {k: tables[k] for k in ("en", "zh-Hant")}:
        raise ValueError("A translated resource was rejected, changed, or fell back")
    cards = {}
    for _ in tables:
        code, card = next(results)
        expected = tables[code]["quizResult"].replace("{actual}", "48").replace("{guess}", "45")
        if card != expected or "45°" not in card or "48°" not in card:
            raise ValueError(f"Wrong degree runs in {code}")
        cards[code] = card
        for raw in probes:
            values = next(results)
            inputs = {"{title}": raw, "{name}": raw, "{count}": "2"}
            expected = [TOKEN.sub(lambda m: inputs[m[0]], tables[code][k]) for k, _ in calls]
            if expected != values:
                raise ValueError(f"{code} changed literal user input")
    if set(cards) != set(tables) or list(results):
        raise ValueError("Unexpected native result coverage")
    return tables, dict(cards=cards, literalTitleCases=len(probes) * len(calls) * len(tables))


def run(out):
    out.mkdir(parents=True, exist_ok=True)
    pilot = hashlib.sha256(PILOT.read_bytes()).hexdigest()
    ui.scan(out, HERE / "template_calls.swift", "calls.jsonl")
    rows = list(map(json.loads, (out / "calls.jsonl").read_text().splitlines()))
    helpers = check_helpers(rows)
    tables, detail = native(rows)
    entries, summary = inspect_calls(rows, tables)
    files = json.loads((out / "files.json").read_bytes())
    if files != ui.fingerprint() or pilot != hashlib.sha256(PILOT.read_bytes()).hexdigest():
        raise ValueError("Inputs changed during scan")
    summary.update(detail, files=len(files), helpers=helpers, pilot=pilot)
    with (out / "templates.tsv").open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow("key route expected supplied file line method expression".split())
        writer.writerows(entries)
    (out / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    print(summary)
    if summary["issues"]:
        raise SystemExit("Review the affected expressions in templates.tsv")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    run(parser.parse_args().out)
