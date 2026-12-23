"""Read-only comparison of offline draft labels and shot facts. Does not certify meaning."""
import argparse
from collections import Counter, defaultdict
from decimal import Decimal
from hashlib import sha256
from itertools import groupby
import json
import os
from pathlib import Path
import re
import sys
import unicodedata

# Can live next to content.py, or be run from a separate review directory.
sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
CURRENT = Path(os.environ.get("CUEPHYS_I18N_CURRENT", HERE if (HERE / "content.py").is_file()
                               else Path.cwd() / "tasks/i18n-20261213/current"))
sys.path.insert(0, str(CURRENT.resolve()))
from content import ROOT, SOURCES, fields, unique
from directions import LOCATIONS
from progress import DRAFTS, LANGUAGES, coverage, rows

TARGETS = sorted(LANGUAGES)
UI_LABELS = {"drill_c001": "halfTableStraight", "drill_c010": "stopShots"}
QUOTED = re.compile(r"「([^「」]+)」|《([^《》]+)》|“([^“”]+)”")
STEP = re.compile(r"_s(\d+)/(caption|title)$")
N = r"[-+]?\d+(?:\.\d+)?"
ANGLE = re.compile(r"(" + N + r")\s*(?:°|度|degrees?\b)", re.I)
ORDINAL = re.compile(r"^(?:第\s*(\d+)\s*[桿杆]|shot\s+(\d+)\b)", re.I)
# Only read numbers in explicit ball contexts within shot titles. Neither the shot
# ordinal nor an arbitrary rail count, speed, range or percentage identifies a ball.
BALL = re.compile(
    r"\b(?:the\s+)?(\d+)\s*[- ]?ball\b|\bball\s+(\d+)\b|(\d+)\s*[号號]球?"
    r"|\b(?:the\s+)?(\d+)\s*[-–—]\s*(\d+)\s+combination\b"
    r"|\btarget\s+(\d+)(?=\s*(?:$|[·,]))"
    r"|·\s*(\d+)(?=\s+to the\b)"
    r"|\bthe\s+(\d+)(?=$|[·,]|\s+(?:and|full|off|to|away|into)\b)", re.I)
UNIT = re.compile(r"(" + N + r")\s*(m/s|米/秒|公尺/秒|%|毫米|mm\b|厘米|公分|cm\b|"
                  r"°|degrees?\b|[度局球组組轮輪次]|sets?\b|racks?\b|attempts?\b|times?\b|shots?\b|"
                  r"(?:个|個)?\s*(?:摆位|擺位|位置|起點|起点)|(?:starting |cue ball )?positions?\b)", re.I)
UNIT_NAMES = {
    code: key for key, forms in {
        "speed": "m/s 米/秒 公尺/秒", "pct": "%", "mm": "毫米 mm", "cm": "厘米 公分 cm",
        "angle": "° 度 degree degrees", "sets": "组 組 轮 輪 set sets", "racks": "局 rack racks",
        "attempts": "次 attempt attempts time times", "shots": "球 shot shots",
    }.items() for code in forms.split()
}


def norm(text):
    return " ".join(unicodedata.normalize("NFKC", text).casefold().split())


def contains(text, title):
    wanted = norm(title)
    if not wanted:
        return False
    # English drill names must not match a prefix of a longer word.
    if re.search("[a-z]", wanted):
        return bool(re.search(r"(?<![a-z0-9])" + re.escape(wanted) + r"(?![a-z0-9])", norm(text)))
    return wanted in norm(text)


def pockets(text):
    # Source display strings and stills are portrait. Do not infer an aim from
    # a cue-ball path, or convert a shot.pocket physics ID into a visual label.
    text = norm(text).replace("側中袋", "中袋").replace("侧中袋", "中袋")
    text = re.sub("[‐‑–-]", " ", text)
    hits = []
    for hans, (hant, english) in LOCATIONS.items():
        token = english.removesuffix(" pocket") if "corner" in english else english
        for m in re.finditer(re.escape(hant) + r"|\b" + re.escape(token) + r"\b", text):
            hits.append((m.start(), hans))
    # Repeating the same pocket in a second sentence is not a change of direction.
    return [p for p, _ in groupby(p for _, p in sorted(hits))]


def quantities(text):
    return sorted((UNIT_NAMES.get(u.casefold(), "positions"), format(Decimal(n).normalize(), "f"))
                  for n, u in UNIT.findall(unicodedata.normalize("NFKC", text).replace("−", "-")))


def ball_numbers(text):
    return [int(x) for match in BALL.finditer(text.strip()) for x in match.groups() if x]


def spin_sides(text):
    if re.search(r"左右塞|\b(?:left (?:or|and) right|right (?:or|and) left) side ?spin\b", text, re.I):
        return ["left", "right"]
    return [side for side, zh in (("left", "左"), ("right", "右"))
            if re.search(zh + r"(?:塞|側旋|侧旋)|\b" + side + r" (?:side ?spin|english)\b|"
                         r"\b(?:high|low)[ -]" + side + r"\b", text, re.I)]


# A fixed order permits a miss and a retry. A run does not. Count separate
# requirements (e.g. consecutive attempts and a run within an attempt).
STREAK = re.compile(
    r"连[续进]|連[續進]|\bin a row\b|\bconsecutive(?:ly)?\b|\bwithout (?:a break|a miss|missing)\b"
    r"|\brun all\b|\bruns? in order\b|\bin (?:one|a single) (?:run|visit)\b", re.I)


def inspect_field(path, source, candidate):
    """Only explicit numeric conflicts and unambiguous shot labels are hard failures."""
    step = STEP.search(path)
    a, b = pockets(source), pockets(candidate)
    if a != b:
        conflict = step and step[2] == "title" and len(a) == len(b) == 1
        yield ("blocked" if conflict else "review"), "pocket", a, b
    if step:
        match = ORDINAL.search(candidate.strip())
        ordinal = int(match[1] or match[2]) if match else None
        if ordinal != int(step[1]):
            yield ("blocked" if match else "review"), "shot-order", int(step[1]), ordinal
        if step[2] == "caption":
            values = [ANGLE.findall(s.replace("−", "-")) for s in (source, candidate)]
            if [Decimal(x) for x in values[0]] != [Decimal(x) for x in values[1]]:
                yield "blocked", "caption-angle", *values
        else:
            balls = [ball_numbers(s) for s in (source, candidate)]
            if balls[0] != balls[1]:
                conflict = len(balls[0]) == len(balls[1]) == 1
                yield ("blocked" if conflict else "review"), "target-ball", *balls
    elif path != "nameZh":
        values = [quantities(s) for s in (source, candidate)]
        if values[0] != values[1]:
            yield "review", "quantity-or-unit", *values
    if path == "standardCriteria":
        markers = [STREAK.findall(s) for s in (source, candidate)]
        if len(markers[1]) < len(markers[0]):
            yield "review", "consecutive", *markers
    sides = [spin_sides(s) for s in (source, candidate)]
    if sides[0] != sides[1] and (all(sides) or path == "standardCriteria"):
        yield "review", "spin-side", *sides


def references(objects, texts):
    """Return all known edges, even when neither end has a candidate."""
    def title_key(value):
        # Source-only comparison. The official plans write “K 球” and the library “K球”.
        # Keep the stored spelling and do not conflate unrelated English words or user names.
        return re.sub(r"(?<=K)\s+(?=球)", "", value)

    names = defaultdict(list)
    for identifier, source in texts.items():
        names[title_key(source["nameZh"])].append(identifier)
    for identifier, source in texts.items():
        if identifier.startswith("plan_"):
            for stage in objects[identifier]["stages"]:
                stage_links = set()
                for lesson in stage["lessons"]:
                    links = {item["drillId"] for phase in lesson["phases"] for item in phase["drills"]}
                    if not links or not links <= texts.keys():
                        raise ValueError("unresolved lesson link " + lesson["id"])
                    stage_links.update(links)
                    key = lesson["id"] + "/title"
                    for dest in names[title_key(source[key])]:
                        if dest in links:
                            yield identifier, key, dest, "lesson-title"
                key = stage["id"] + "/title"
                for dest in names[title_key(source[key])]:
                    if dest in stage_links:
                        yield identifier, key, dest, "stage-title"
        for key, value in source.items():
            for match in QUOTED.finditer(value):
                label = next(s for s in match.groups() if s)
                for dest in names[title_key(label)]:
                    if dest != identifier:
                        yield identifier, key, dest, "quoted-reference"


def audit(drafts=DRAFTS, required=()):
    drafts = Path(drafts)
    def draft_ids():
        return {str(p.relative_to(drafts)): sha256(p.read_bytes()).hexdigest()
                for p in sorted(drafts.glob("*/*.json"))}

    revision = draft_ids()
    # coverage() owns the frozen source checks, complete field validation,
    # language pairing, path identity, header checks and missing plan dependencies.
    base = coverage(drafts, drafts=True)
    paired = sorted(base["pairedFieldsPerLocale"])
    if not paired:
        raise ValueError("no paired drafts")
    packs = {r["ID"]: r["内容包"] for r in rows("content-queue.csv")}
    if unknown := set(required) - set(packs.values()):
        raise ValueError("unknown pack(s): " + ", ".join(sorted(unknown)))
    source, objects, candidates, fingerprints = {}, {}, {}, {}
    for identifier, (path, _) in SOURCES.items():
        raw = path.read_bytes()
        source[identifier] = fields(identifier, raw)
        objects[identifier] = json.loads(raw, object_pairs_hook=unique)
    for identifier in paired:
        for locale in TARGETS:
            path = locale + "/" + identifier + ".json"
            raw = (drafts / path).read_bytes()
            if sha256(raw).hexdigest() != revision.get(path):
                raise ValueError("draft changed during review: " + path)
            candidates[identifier, locale] = json.loads(raw, object_pairs_hook=unique)["strings"]
            fingerprints[locale + "/" + identifier] = revision[path]
    if draft_ids() != revision:
        raise ValueError("draft set changed during review")
    ui = json.loads((ROOT / "CuePhys/Core/Localization/CueLanguagePilot.json").read_bytes(), object_pairs_hook=unique)
    result = dict(paired=paired, candidateSHA256=fingerprints, blocked=[], review=[], deferred=[],
                  links=[], searchNames={}, missingDrillsInPairedPlans=base["missingDrillsInPairedPlans"])
    for identifier, pack in packs.items():
        if pack in required and identifier not in paired:
            result["blocked"].append(dict(code="required-draft", pack=pack, identifier=identifier))
    aliases = defaultdict(set)
    for identifier, obj in objects.items():
        if not identifier.startswith("drill_"):
            continue
        labels = {"zh-Hans": obj["nameZh"], "legacyEnglish": obj.get("nameEn", "")}
        if identifier in paired:
            for locale in TARGETS:
                name = candidates[identifier, locale]["nameZh"]
                labels[locale] = name
                if identifier in UI_LABELS:
                    key = UI_LABELS[identifier]
                    if ui[locale].get(key) != name:
                        result["blocked"].append(dict(code="ui-title", identifier=identifier, locale=locale,
                                                        field=key, expected=ui[locale].get(key), actual=name))
        result["searchNames"][identifier] = labels
        for label in labels.values():
            if label.strip():
                aliases[norm(label)].add(identifier)
    for alias, ids in sorted(aliases.items()):
        if len(ids) > 1:
            result["review"].append(dict(code="shared-alias", alias=alias, identifiers=sorted(ids)))
    for src, key, dest, reason in references(objects, source):
        link = dict(identifier=src, field=key, target=dest, code=reason,
                    sourcePack=packs[src], targetPack=packs[dest])
        if src not in paired or dest not in paired:
            missing = [i for i in (src, dest) if i not in paired]
            if src in paired:
                link["candidate"] = {loc: candidates[src, loc][key] for loc in TARGETS}
            link["source"] = source[src][key]
            result["deferred"].append(dict(link, missing=missing))
            continue
        for locale in TARGETS:
            expected = candidates[dest, locale]["nameZh"]
            actual = candidates[src, locale][key]
            if reason in ("lesson-title", "stage-title"):
                valid = actual.strip() == expected.strip()
            else:
                valid = contains(actual, expected)
            entry = dict(link, locale=locale, expected=expected)
            if valid:
                result["links"].append(entry)
                continue
            legacy = objects[dest].get("nameEn", "")
            bucket = "blocked" if reason in ("lesson-title", "stage-title") else "review"
            result[bucket].append(dict(entry, actual=actual, legacyEnglish=legacy,
                                       usesLegacyAlias=bool(legacy) and contains(actual, legacy)))
    for (identifier, locale), table in candidates.items():
        for key, text in table.items():
            original = source[identifier][key]
            for bucket, code, expected, actual in inspect_field(key, original, text):
                result[bucket].append(dict(code=code, identifier=identifier, locale=locale, field=key,
                                           source=original, candidate=text, expected=expected, actual=actual))
    result["counts"] = {bucket: dict(sorted(Counter(i["code"] for i in result[bucket]).items()))
                        for bucket in ("blocked", "review", "deferred", "links")}
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--drafts", type=Path, default=DRAFTS)
    parser.add_argument("--require", action="append", default=[], metavar="PACK",
                        help="Require both languages for every ID in this pack. Can repeat.")
    parser.add_argument("--complete", action="store_true", help="Require drafts for every source in the queue.")
    args = parser.parse_args()
    try:
        required = set(args.require)
        if args.complete:
            required.update(r["内容包"] for r in rows("content-queue.csv"))
        result = audit(args.drafts, required)
    except (ValueError, KeyError, TypeError, OSError) as error:
        print(json.dumps({"blocked": [{"code": "input", "detail": str(error)}]}, ensure_ascii=False))
        return 2
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return int(bool(result["blocked"]))


if __name__ == "__main__":
    raise SystemExit(main())
