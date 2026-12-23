"""Reconcile visible copy, course dependencies and measured XCTest intervals for plan §6."""
import argparse
from collections import Counter
import csv
from hashlib import sha256
import json
import os
from pathlib import Path
from urllib.parse import quote
import re

from content import FIGURES, ROOT, SOURCES, fields, tutorial_groups, unique, validate
from progress import DRAFTS, LANGUAGES, PILOT, coverage, rows

HERE = Path(__file__).resolve().parent
LESSON = "plan_beginner.stage03.lesson01"
COUNTS = ("fields", "han", "pictures", "sections", "lessons")
SAMPLES = (
    ("C00 · 定杆停点", "zdbq", "testGuide{}", "readerInitial", "next"),
    ("C09 · manual01", "zdeu", "testSidespinGallery{}AtLargeSize", "gallery-1-large", "sidespin-1-2"),
    ("C09 · manual02", "zdeu", "testSidespinGallery{}AtLargeSize", "gallery-2-large", "sidespin-2-2"),
    ("C44 · 第三阶段第一课", "zdee", "testPlanHome{}", "stage", "arranged"),
    ("成绩表 · 输入", "zbp", "test{}ScoreGrid", "grid", "input"),
)


def digest(raw):
    return sha256(raw).hexdigest()


def han(text):
    return len(re.findall(r"[\u3400-\u4dbf\u4e00-\u9fff]", text))


def split(key, obj, display):
    """Give each field and picture exactly one owner. Shared text is a separate unit."""
    buckets = {"共用": {}}
    media = {"共用": (0, [])}
    refs = {}
    if key.startswith("plan_"):
        for stage in obj["stages"]:
            for lesson in stage["lessons"]:
                tag = lesson["id"]
                if tag in buckets:
                    raise ValueError(tag)
                refs[tag] = [d["drillId"] for phase in lesson["phases"] for d in phase["drills"]]
                buckets[tag] = {}
                media[tag] = (0, [])
    else:
        for tag, group in tutorial_groups(key, obj):
            sections = group["sections"]
            buckets[tag] = {}
            media[tag] = (len(sections), [s["image"] for s in sections if s.get("image")])
    for path, text in display.items():
        if path.startswith("tutorial/"):
            tag = path.split("/")[1]
        else:
            tag = path.split("/")[0] if path.split("/")[0] in refs else "共用"
        buckets[tag][path] = text
    for tag, table in buckets.items():
        if not table:
            raise ValueError(f"empty unit {key}/{tag}")
        count, images = media[tag]
        yield dict(id=key, unit=tag, fields=len(table), han=sum(map(han, table.values())),
                   sections=count, pictures=len(images), lessons=int(tag in refs),
                   refs=refs.get(tag, []), images=images, paths=list(table))


def inventory():
    pilot = coverage()
    draft = coverage(DRAFTS, drafts=True)
    if draft["fieldsPerLocale"]["remaining"]:
        raise ValueError("Incomplete inventory")
    index = rows("content-queue.csv")
    pack_for = {r["ID"]: r["内容包"] for r in index}
    if set(pack_for.values()) != {f"C{i:02}" for i in range(49)}:
        raise ValueError("Unexpected pack set")
    live = {}
    for path in PILOT.glob("Cue*.json"):
        if path.name.startswith(("CueDrill-", "CuePlan-")):
            item = json.loads(path.read_bytes(), object_pairs_hook=unique)
            live[item["id"], item["language"]] = item["strings"]
    units, lessons, images, exclusions = [], [], set(), []
    for r in index:
        key, pack = r["ID"], r["内容包"]
        source, source_sha = SOURCES[key]
        raw = source.read_bytes()
        display = fields(key, raw)
        obj = json.loads(raw, object_pairs_hook=unique)
        notes = [g["doseNote"] for g in obj.get("sets", {}).get("perFormation", []) if g.get("doseNote")]
        diff = int(r["源汉字"]) - sum(map(han, display.values()))
        if diff != sum(map(han, notes)):
            raise ValueError(f"Unaccounted source copy in {key}")
        if notes:
            exclusions.append(dict(id=key, path="sets/perFormation/*/doseNote", han=diff, count=len(notes)))
        pieces = list(split(key, obj, display))
        for label, field in (("节", "sections"), ("图", "pictures"), ("计划课次", "lessons")):
            if sum(u[field] for u in pieces) != int(r[label]):
                raise ValueError(f"{key}: {label}")
        for u in pieces:
            for name in u["images"]:
                if name in images:
                    raise ValueError(f"duplicate figure {name}")
                images.add(name)
            if u["lessons"]:
                required = [key, *u["refs"]]
                if not u["refs"] or not all(x.startswith("drill_") for x in u["refs"]):
                    raise ValueError(u["unit"])
                lessons.append(dict(id=u["unit"], title=display[u["unit"] + "/title"],
                                    plan=r["简中"], refs=u["refs"], packs=sorted({pack_for[x] for x in required})))
        for lang in sorted(LANGUAGES):
            payload = (DRAFTS / lang / (key + ".json")).read_bytes()
            candidate = validate(key, lang, payload)
            paired = (key, lang) in live
            if paired and candidate != live[key, lang]:
                raise ValueError(f"draft differs from registered pilot {key}/{lang}")
            for u in pieces:
                units.append(dict(lang=lang, pack=pack, name=r["简中"], pilot=paired,
                                  source=source_sha, draft=digest(payload), **u))
    if len(lessons) != 129 or len({l["id"] for l in lessons}) != 129 or sum(len(l["refs"]) for l in lessons) != 365:
        raise ValueError("lesson references changed")
    if images != {p.stem for p in FIGURES.glob("*.heic")}:
        raise ValueError("figure inventory changed")
    packs = []
    for lang in sorted(LANGUAGES):
        for pack in sorted(set(pack_for.values())):
            group = [u for u in units if u["lang"] == lang and u["pack"] == pack]
            states = {u["pilot"] for u in group}
            if len(states) != 1:
                raise ValueError(f"Split partial pilot pack {pack} before forecasting")
            packs.append(dict(lang=lang, pack=pack, pilot=states.pop(),
                              names=list({u["id"]: u["name"] for u in group}.values()),
                              ids=list(dict.fromkeys(u["id"] for u in group)),
                              **{k: sum(u[k] for u in group) for k in COUNTS}))
        active = {p["pack"] for p in packs if p["lang"] == lang and p["pilot"]}
        if sorted(l["id"] for l in lessons if set(l["packs"]) <= active) != sorted(pilot["lessonsWithAllDrillTables"]):
            raise ValueError("pilot readiness disagrees with progress")
    return units, packs, lessons, exclusions


def cases(tree):
    for node in tree:
        if node.get("nodeType") == "Test Case":
            yield node
        yield from cases(node.get("children", []))


def interval(log, test, start, end, duration):
    case = re.escape("Test Case '-[CuePhysUITests.CueLanguageUITests " + test + "]' ")
    blocks = re.findall(case + r"started\.(.*?)" + case + r"passed \(([\d.]+) seconds\)\.", log, re.S)
    if len(blocks) != 1 or "Test Case '" in blocks[0][0] or abs(float(blocks[0][1]) - duration) > .00051:
        raise ValueError(f"unverified duration {test}")
    def stamp(label):
        matches = list(re.finditer(r"t =\s*([\d.]+)s Added attachment named '" + re.escape(label) + "'", blocks[0][0]))
        if len(matches) != 1:
            raise ValueError(f"ambiguous timing {label}")
        return matches[0].start(), float(matches[0].group(1))
    (first, a), (last, b) = stamp(start), stamp(end)
    if first >= last or not 0 <= a < b <= duration:
        raise ValueError(f"invalid checkpoint order {test}")
    return a, b


def timings(runs):
    with runs.open(encoding="utf-8-sig") as f:
        registry = list(csv.DictReader(f, delimiter="\t"))
    for title, run, method, first, last in SAMPLES:
        receipt, = [r for r in registry if r["证据"] == "14" + run.upper()]
        path = ROOT / receipt["路径"]
        folder = path.parent
        evidence = folder.parent / ("remote-" + run) / "evidence"
        raw, log = path.read_bytes(), (evidence / "tests.log").read_bytes()
        hashes = json.loads((evidence / "evidence-sha256.json").read_bytes(), object_pairs_hook=unique)
        if folder.name != "review-" + run or digest(raw) != receipt["原始结果SHA"] or digest(log) != hashes["tests.log"]:
            raise ValueError(run)
        tree = json.loads(raw, object_pairs_hook=unique)
        device, = tree["devices"]
        if (device["modelName"], device["osVersion"]) != (receipt["设备"], receipt["系统"]):
            raise ValueError("device mismatch")
        frames = json.loads((folder / "frames.json").read_bytes())
        for lang, suffix in (("en", "English"), ("zh-Hant", "Traditional")):
            test = method.format(suffix)
            case, = [n for n in cases(tree["testNodes"]) if n["nodeIdentifier"] == f"CueLanguageUITests/{test}()"]
            if case["result"] != "Passed":
                raise ValueError(test)
            seconds = case["durationInSeconds"]
            names = [f"lesson-{s}-{lang}" for s in (first, last)]
            a, b = interval(log.decode(), test, *names, seconds)
            for label in names:
                frame, = [x for x in frames if x["file"] == label + ".png"]
                for ext, key in ((".png", "sha256"), ("-tree.txt", "treeHash")):
                    if digest((folder / (label + ext)).read_bytes()) != frame[key]:
                        raise ValueError(label)
            yield dict(lang=lang, sample=title, run=run, test=test, seconds=round(seconds, 3),
                       first=names[0], last=names[1], start=a, end=b, interval=round(b - a, 2),
                       device=device["modelName"], os=device["osVersion"], snapshot=receipt["索引或暂存快照"],
                       result=digest(raw), log=digest(log))


def write_csv(path, records):
    with path.open("w", encoding="utf-8-sig", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=list(records[0]), lineterminator="\n")
        writer.writeheader()
        for row in records:
            writer.writerow({k: " · ".join(v) if isinstance(v, list) else v for k, v in row.items()})


def check_catalog(catalog, units):
    """Only link a reader whose actual three columns match the current sources and drafts."""
    with (catalog.parent / "coverage.csv").open(encoding="utf-8-sig", newline="") as f:
        records = [(r["ID"], r["语种"], r["源SHA256"], r["译稿SHA256"]) for r in csv.DictReader(f)]
    expected = {(u["id"], u["lang"], u["source"], u["draft"]) for u in units}
    if len(records) != len(expected) or set(records) != expected:
        raise ValueError("stale catalog inventory")
    raw = catalog.read_text().split("const data=", 1)[1]
    docs, _ = json.JSONDecoder(object_pairs_hook=unique).raw_decode(raw)
    if len(docs) != len(SOURCES) or {d["id"] for d in docs} != set(SOURCES):
        raise ValueError("catalog IDs changed")
    for doc in docs:
        key = doc["id"]
        source = fields(key, SOURCES[key][0].read_bytes())
        columns = [source] + [validate(key, lang, (DRAFTS / lang / (key + ".json")).read_bytes())
                              for lang in ("en", "zh-Hant")]
        if [(r["key"], r["values"]) for r in doc["fields"]] != [(k, [c[k] for c in columns]) for k in source]:
            raise ValueError("catalog text changed: " + key)


def build(folder, runs, catalog):
    units, packs, lessons, exclusions = inventory()
    check_catalog(catalog, units)
    samples = list(timings(runs))
    folder.mkdir(parents=True, exist_ok=True)
    for name, data in (("packs", packs), ("lessons", lessons), ("intervals", samples), ("units", units)):
        write_csv(folder / (name + ".csv"), data)
    data = dict(packs=packs, lessons=lessons, samples=samples, exclusions=exclusions,
                catalog=quote(os.path.relpath(catalog, folder)),
                photos=quote(os.path.relpath(ROOT / "output/i18n-20261213/wave14", folder)))
    calibration = []
    for lang in sorted(LANGUAGES):
        for pack, tag, label in (("C00", None, "C00 · 两动作"), ("C09", "共用", "C09 · 共用"),
                                 ("C09", "manual01", "C09 · manual01"), ("C09", "manual02", "C09 · manual02"),
                                 ("C44", LESSON, "C44 · 第三阶段第一课")):
            group = [u for u in units if u["lang"] == lang and u["pack"] == pack and (not tag or u["unit"] == tag)]
            if not group:
                raise ValueError(label)
            version = digest(json.dumps(sorted({(u["source"], u["draft"]) for u in group})).encode())
            calibration.append(dict(lang=lang, label=label, version=version, pages=None,
                                    han=sum(u["han"] for u in group), pictures=sum(u["pictures"] for u in group)))
        table = (ROOT / "CuePhys/Core/Localization/CueLanguagePilot.json").read_bytes()
        calibration.append(dict(lang=lang, label="成绩表 · 输入", version=digest(table), pages=1, han=None, pictures=None))
    data["calibration"] = calibration
    template = (HERE / "review_workload.html").read_text()
    payload = json.dumps(data, ensure_ascii=False).replace("<", r"\u003c")
    (folder / "index.html").write_text(template.replace("%%WORKLOAD%%", payload))
    for lang in sorted(LANGUAGES):
        group = [p for p in packs if p["lang"] == lang]
        for label, scope in (("total", group), ("outside", [p for p in group if not p["pilot"]])):
            print(lang, label, {k: sum(p[k] for p in scope) for k in COUNTS})
    print("Excluded", exclusions)
    return data


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--runs", required=True, type=Path)
    parser.add_argument("--catalog", required=True, type=Path)
    args = parser.parse_args()
    build(args.folder, args.runs, args.catalog)
