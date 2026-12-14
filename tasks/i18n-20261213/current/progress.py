"""Report paired pilot resources against the frozen v1 inventory. No quality score."""
import csv
import json
import re
import unicodedata
from pathlib import Path

from content import ROOT, fields, unique, validate

QUEUE = Path(__file__).resolve().parents[1] / "plan-v1"
LANGUAGES = {"zh-Hant", "en"}


def rows(file):
    with (QUEUE / file).open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


DRAFTS = Path(__file__).with_name("drafts")
PILOT = ROOT / "CuePhys/Resources/LanguagePilot"


def ui_language_review(tables):
    """Flag static UI literals for human review. Never classify user data or change a translation."""
    review = []
    for locale, table in sorted(tables.items()):
        for key, value in sorted(table.items()):
            path = f"CueLanguagePilot.json/{locale}/{key}"
            if not isinstance(value, str) or not value.strip():
                raise ValueError(f"{path}: expected nonempty UI text")
            literal = re.sub(r"\{[A-Za-z]+\}", "", value)
            han = any(unicodedata.name(char, "").startswith(("CJK UNIFIED IDEOGRAPH", "CJK COMPATIBILITY IDEOGRAPH"))
                      for char in literal)
            if locale == "en" and han:
                review.append({"path": path, "reason": "Han characters in English UI text"})
            elif locale == "zh-Hant" and not han and re.search("[A-Za-z]", literal) and value != tables["en"][key]:
                review.append({"path": path, "reason": "Latin text without Chinese characters in Traditional Chinese UI"})
    return review


def coverage(resources=PILOT, *, drafts=False):
    inventory = rows("content-queue.csv")
    owners = rows("swift-owners.csv")
    source_counts = {}
    packs = {}
    for row in inventory:
        path = ROOT / row["路径"]
        if row["ID"] in source_counts:
            raise ValueError(f"Duplicate source: {path}")
        # fields() checks the pinned SHA, source ID and unique display paths.
        source_counts[row["ID"]] = len(fields(row["ID"], path.read_bytes()))
        packs.setdefault(row["内容包"], []).append(row["ID"])
    ids = source_counts.keys()
    tables = json.loads((ROOT / "CuePhys/Core/Localization/CueLanguagePilot.json").read_bytes(),
                        object_pairs_hook=unique)
    if set(tables) != LANGUAGES or tables["zh-Hant"].keys() != tables["en"].keys():
        raise ValueError("UI language key mismatch")
    paired = {lang: {} for lang in LANGUAGES}
    if not resources.is_dir():
        raise ValueError(f"Missing content directory: {resources}")
    if drafts:
        files = resources.glob("*/*.json")
    else:
        files = (p for p in resources.glob("Cue*.json") if p.name.startswith(("CueDrill-", "CuePlan-")))
    for path in sorted(files):
        payload = path.read_bytes()
        data = json.loads(payload, object_pairs_hook=unique)
        key, lang = data["id"], data["language"]
        strings = validate(key, lang, payload)
        if drafts and (path.stem != key or path.parent.name != lang):
            raise ValueError(f"Wrong draft location: {path}")
        if len(strings) != source_counts[key]:
            raise ValueError(f"Partial translation: {path}")
        if key in paired[lang]:
            raise ValueError(f"Duplicate translation: {path}")
        paired[lang][key] = len(strings)
    if paired["zh-Hant"] != paired["en"]:
        raise ValueError("Unpaired content")
    covered = [row for row in inventory if row["ID"] in paired["en"]]
    fully_paired_lessons = []
    gaps = {}
    for row in covered:
        if not row["ID"].startswith("plan_"):
            continue
        plan = json.loads((ROOT / row["路径"]).read_bytes(), object_pairs_hook=unique)
        lessons = [item for stage in plan["stages"] for item in stage["lessons"]]
        if len(lessons) != int(row["计划课次"]):
            raise ValueError(f"Lesson count changed: {row['ID']}")
        for lesson in lessons:
            drills = {ref["drillId"] for phase in lesson["phases"] for ref in phase["drills"]}
            if not drills or not drills.issubset(ids):
                raise ValueError(f"Check lesson references: {lesson['id']}")
            missing = sorted(drills - paired["en"].keys())
            if missing:
                gaps[lesson["id"]] = missing
            else:
                fully_paired_lessons.append(lesson["id"])

    def counts(items):
        return {
            "drills": sum(row["ID"].startswith("drill_") for row in items),
            "plans": sum(row["ID"].startswith("plan_") for row in items),
            **{key: sum(int(row[key]) for row in items)
               for key in ("计划课次", "节", "图", "源汉字")},
        }

    total_fields = sum(source_counts.values())
    covered_fields = sum(paired["en"].values())
    # A lesson can require multiple packs. Show its dependencies only once.
    pack_for = {key: pack for pack, members in packs.items() for key in members}
    dependencies = {}
    for lesson, missing in gaps.items():
        batch = " + ".join(sorted({pack_for[key] for key in missing}))
        dependencies.setdefault(batch, []).append(lesson)

    return {
        "fieldsPerLocale": {
            "paired": covered_fields, "total": total_fields, "remaining": total_fields - covered_fields,
            "percent": round(100 * covered_fields / total_fields, 2),
        },
        "remainingFieldsByPack": {
            pack: sum(source_counts[key] for key in members if key not in paired["en"])
            for pack, members in packs.items()
        },
        "missingPacksForPairedLessons": dependencies,
        "inventory": counts(inventory), "pairedSources": counts(covered),
        "lessonsWithAllDrillTables": fully_paired_lessons, "missingDrillsInPairedPlans": gaps,
        "pairedFieldsPerLocale": paired["en"], "uiKeysPerLocale": len(tables["en"]),
        "uiLanguageReview": ui_language_review(tables),
        "contentPacks": len({row["内容包"] for row in inventory}),
        "swiftBatches": len({row["主批"] for row in owners}),
        "swiftFiles": len({row["文件"] for row in owners}),
        "swiftCandidates": sum(int(row["候选次数"]) for row in owners),
    }


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--drafts", action="store_true", help="Count offline drafts only, including pilot drafts")
    args = parser.parse_args()
    report = coverage(DRAFTS, drafts=True) if args.drafts else coverage()
    print(json.dumps(dict(scope="offline-drafts" if args.drafts else "pilot", **report),
                     indent=2, ensure_ascii=False))
