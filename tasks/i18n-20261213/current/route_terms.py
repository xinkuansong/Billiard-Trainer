"""P2 evidence inventory for rail shots, general escapes and table markings."""
import csv
import json
import re
import sys
from pathlib import Path
from content import ROOT, unique

HERE = Path(__file__).resolve().parent
LOCALIZATION = ROOT / "CuePhys/Core/Localization"
KEYWORDS = re.compile(r"解球|灌球|刻度點|顆星|翻袋|颗星|\b(?:kick(?:er|s|ing)?|escape(?:s|d)?|escaping|banks?|diamond(?:s)?|sights?)\b", re.I)
KICK = re.compile(r"\bkick(?:er|s|ing)?\b", re.I)
ESCAPE = re.compile(r"\bescap(?:es?|ed|ing)\b", re.I)
# The short labels and the actor in the instructions must agree. Some foul
# messages never mention "kick" or "解球", so include them by context.
ROUTE_COPY = {
    "offer-routes.tsv": ("offerPlanTopics", "offerLessons", "offerGuideExamples",
                         "offerSpin", "offerSpinDetail", "offerBank", "offerBankDetail",
                         "offerDiamond", "offerDiamondDetail"),
    "table-copy/g6.tsv": ("sceneBank", "sceneKick"),
    "rail-solvers.tsv": ("solverBankAbout", "solverKickAbout",
                         "solverBankNoCount", "solverBankNoPocket",
                         "solverKickNoCount", "solverKickNoRoute"),
    "rail-practice.tsv": ("bankInstructions", "kickInstructions", "kickSingleTask",
                          "kickPairTask", "kickManyTask", "kickDirect", "kickNoRail"),
    "position-live.tsv": ("kickAimCushionFirst",),
}


def check_shot_roles(values):
    for file, keys in ROUTE_COPY.items():
        with (HERE / file).open() as src:
            rows = [r for r in csv.DictReader(src, delimiter="\t") if r["key"] in keys]
        if sorted(r["key"] for r in rows) != sorted(keys):
            raise ValueError("missing or duplicate shot instruction in " + file)
        for row in rows:
            key = row["key"]
            if values.get(key) != tuple(row[lang] for lang in ("zh-Hans", "zh-Hant", "en")):
                raise ValueError("review ball role and contact order " + key)
    for key, expected in {
        "markerBank": ("灌球", "Bank"),
        "markerKick": ("解球", "Kick"),
        "proBenefitBankTool": ("目標球碰庫入袋", "Bank Shots"),
        "proBenefitDiamondTool": ("母球碰庫解球", "Diamond System Kicks"),
    }.items():
        if values.get(key, ())[1:] != expected:
            raise ValueError("review ball role and contact order " + key)


# Split use cases at the UI key, not by global substitution of the Chinese word.
GROUPS = {
    "R01": """offerBank offerBankDetail proBenefitBankTool markerBank sceneBank bankInstructions bankWindow bankSideTask
              bankCornerTask practiceHomeBankShotCard practiceHomeBankPracticeCard planningBank
              planningNoBank solverBankMiss solverBankNearCount solverBankNear solverBankNoCount
              solverBankNoPocket solverBankInfo solverBankAbout solverAimHelp solverBankObstacles
              solverBankRanking""",
    "R02": """proBenefitDiamondTool markerKick sceneKick solverKickMiss solverKickNoCount
              solverKickNoRoute solverKickAbout solverKickObstacles solverKickRanking
              theoryT10RightRail flowDifficultDetail""",
    "R01+R02": """proBenefitBank proBenefitAdvancedPracticeDetail practiceHomeAdvancedHint
                  solverBankPhysics solverKickPhysics""",
    "R01+R02+T03": "proBenefitBankDetail",
    "R02+T03": "solverKickInfo solverMirrorHelp offerDiamond offerDiamondDetail",
    "R04": """theoryT10PriorityBody theoryT10Opponent theoryT10RightHide theoryT10RightFirst refUseRailNote""",
    "R01+R04": "theoryT10MissA refTradeoff",
    "R01+R02+R04": "theoryT10RailBody",
    "R02+R04": "theoryT10BlockBody",
    "T03": "styleShowSights stylePreviewValue styleSightsVisible styleSightsHidden sceneAppearance",
    "难度星级": "practiceHomeIntro practiceHomeApplied practiceHomeIntegrated",
    "视线": "flowBlockedNote",
}


def catalog():
    source = (LOCALIZATION / "CueLanguage.swift").read_text()
    strings = json.loads((LOCALIZATION / "CueLanguagePilot.json").read_bytes(), object_pairs_hook=unique)
    hans = {}
    for names, value in re.findall(r'case (\.\w+(?:, \.\w+)*): return ("(?:[^"\\]|\\.)*")', source):
        for name in names.split(", "):
            key = name[1:]
            if key in strings['en']:
                if key in hans:
                    raise ValueError("duplicate simplified key " + key)
                hans[key] = json.loads(value)
    if hans.keys() != strings["en"].keys() or hans.keys() != strings["zh-Hant"].keys():
        raise ValueError("language catalog mismatch, check Swift literal format or missing keys")
    return {key: (value, strings['zh-Hant'][key], strings['en'][key]) for key, value in hans.items()}


def classify(values):
    check_shot_roles(values)
    classes = {}
    for group, keys in GROUPS.items():
        for key in keys.split():
            if key in classes:
                raise ValueError("duplicate classification " + key)
            classes[key] = group
    matched = {k for k, row in values.items() if any(KEYWORDS.search(v) for v in row)}
    if matched != classes.keys():
        raise ValueError(f"review added {sorted(matched - classes.keys())}, removed {sorted(classes.keys() - matched)}")
    for key, group in classes.items():
        _, hant, en = values[key]
        if 'R04' in group and (not ESCAPE.search(en) or ('R02' not in group and KICK.search(en))):
            raise ValueError("general escape narrowed or missing " + key)
        if 'R02' in group and 'R04' in group and not KICK.search(en):
            raise ValueError("rail-specific example lost " + key)
        if key == 'theoryT10RailBody' and 'one-rail kick' not in en:
            raise ValueError("rail count lost " + key)
        if group == 'T03' and key != 'stylePreviewValue' and ('球檯刻度點' not in hant or 'table sights' not in en.lower()):
            raise ValueError("table marking confused with cushion " + key)
    for keys in ROUTE_COPY.values():
        for key in keys:
            if key.startswith("kick"):
                classes[key] = "R02"
    return classes


def check_open_table(values):
    # WPA 4.4 describes group assignment, not the distance between balls.
    keys = {'dailyRuleOpen', 'dailyRuleOpenHint', 'dailyRuleOpenEight',
            'dailyRuleOpenContinue', 'dailyRuleChooseOpen', 'dailyRuleOpenFirst',
            'dailyRuleTurnOpen', 'dailyRuleMissOpen', 'dailyRuleCrossGroup',
            'dailyRuleBreakDry', 'dailyRuleRespotContinue'}
    marked = {k for k, (_, _, en) in values.items()
              if re.search(r'\b(?:open table|table (?:is |still )?open)\b', en, re.I)}
    if marked != keys:
        raise ValueError('check group assignment vs layout: ' + str(sorted(marked ^ keys)))
    if 'balls are spread out' not in values['theoryT10Opponent'][2]:
        raise ValueError('review the physical layout in T10')
    with (HERE / 'daily-rules.tsv').open() as file:
        rows = [r for r in csv.DictReader(file, delimiter='\t') if r['key'] in keys]
    if sorted(r['key'] for r in rows) != sorted(keys):
        raise ValueError('missing group assignment context')
    for r in rows:
        if values[r['key']] != tuple(r[lang] for lang in ('zh-Hans','zh-Hant','en')):
            raise ValueError('rule context changed ' + r['key'])
    return len(keys)


def check_theory(values):
    with (HERE / 'theory-10.tsv').open() as file:
        rows = list(csv.DictReader(file, delimiter='\t'))
    with (HERE / 'theory-links.tsv').open() as file:
        rows.extend(r for r in csv.DictReader(file, delimiter='\t') if r['key'].startswith('theoryT10'))
    if sorted(r['key'] for r in rows) != sorted(k for k in values if k.startswith('theoryT10')):
        raise ValueError('T10 key inventory')
    for row in rows:
        if values[row['key']] != tuple(row[lang] for lang in ('zh-Hans', 'zh-Hant', 'en')):
            raise ValueError("T10 source or translation changed " + row['key'])
    return len(rows)


if __name__ == '__main__':
    values = catalog()
    classes = classify(values)
    count = check_theory(values)
    print(check_open_table(values), "open table contexts", file=sys.stderr)
    print(f'{len(values)} keys, {len(classes)} matches, {count} T10 rows', file=sys.stderr)
    writer = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    writer.writerow(['key', 'context', 'zh-Hans', 'zh-Hant', 'en'])
    for key in sorted(classes):
        writer.writerow([key, classes[key], *values[key]])
