"""Offline evidence for the beginner plan. Never write a translation or an app resource."""
import argparse
from hashlib import sha256
from html import escape
import json
import os
from pathlib import Path
import re
from urllib.parse import quote

from check_content_map import BOARDS, check_board
from content import ROOT, SOURCES, fields, tutorial_groups, unique, validate
from export_figures import DRILLS, NEXT_DRILLS, MASTERS, inputs
from progress import DRAFTS

PLAN = "plan_beginner"
LANGS = ("zh-Hans", "zh-Hant", "en")


def tables(identifier, drafts):
    source, digest = SOURCES[identifier]
    raw = source.read_bytes()
    texts = {"zh-Hans": fields(identifier, raw)}
    hashes = {"zh-Hans": digest}
    for code in LANGS[1:]:
        payload = (drafts / code / (identifier + ".json")).read_bytes()
        texts[code] = validate(identifier, code, payload)
        hashes[code] = sha256(payload).hexdigest()
    for key, value in texts["en"].items():
        if re.search("[一-鿿]", value):
            raise ValueError(f"{identifier}/{key}: Chinese in English")
    return json.loads(raw, object_pairs_hook=unique), texts, hashes


def lesson_doses(plan, drills):
    """Follow lesson references and override only the dose, never the standalone standard."""
    lessons = {}
    for stage in plan["stages"]:
        for lesson in stage["lessons"]:
            rows = []
            for phase in lesson["phases"]:
                for ref in phase["drills"]:
                    name = ref["drillId"]
                    forms = drills[name]["sets"]["perFormation"]
                    for base, active in zip(forms, ref["dose"]["formations"], strict=True):
                        if base["token"] != active["token"] or base["mode"] != "repetition":
                            raise ValueError(f"{name}: check formation order and mode")
                        default = base["ballsPerRound"]
                        count = active.get("ballsPerRound", default)
                        rounds = active["rounds"]
                        if any(type(v) is not int or v <= 0 for v in (rounds, count)):
                            raise ValueError(f"{name}: invalid dose")
                        rows.append(dict(drill=name, token=base["token"], rounds=rounds,
                                         ballsPerRound=count, defaultBallsPerRound=default,
                                         defaultRounds=base["defaultRounds"], attempts=rounds * count))
            if not rows or lesson["id"] in lessons:
                raise ValueError("Missing drills or duplicate lesson")
            lessons[lesson["id"]] = rows
    return lessons


def check_step(drill, number, step, captions):
    free = drill != "drill_c023"
    intentional = drill in ("drill_c009", "drill_c012")
    scratch = not free and number in (3, 4)
    shot = step["shot"]
    expected = ([] if free else ["_8"]) + (["cueBall"] if intentional or scratch else [])
    if (step["potted"] != expected or step["cuePocketed"] != (intentional or scratch)
            or step["objectPocketed"] != (not free)):
        raise ValueError(f"{drill}/{number}: unexpected outcome")
    aim = step["analysis"].get("aim")
    if free:
        if aim or shot["targetKey"] or shot["pocket"] or not shot.get("freeAim"):
            raise ValueError(f"{drill}/{number}: expected free aim")
        angles = []
    else:
        if (shot["targetKey"], shot["pocket"], aim["targetBallKey"]) != ("_8", "topLeft", "_8"):
            raise ValueError(f"{drill}/{number}: target or pocket mismatch")
        angles = [f'{aim["aimAngleDegrees"]:.1f}°']
    for caption in captions:
        if (re.findall(r"[-+]?\d+(?:\.\d+)?°", caption) != angles
                or re.findall(r"\d+", caption)[:1] != [str(number)]):
            raise ValueError(f"{drill}/{number}: check caption {caption}")
    return dict(shot=number, potted=expected, selectedPocket=shot["pocket"] or None,
                angle=angles[0] if angles else None, scratchExample=scratch)


# Reviewed fragments for rotating-table consumers only. Never modify portrait tutorials.
# Each row names a single location or ordering phrase in a specific source field.
CORNER = ("右下角袋", "左下角袋", "bottom right corner", "bottom left corner")
ORDER = ("越靠右", "越靠下", "farther right you start", "farther down you start")
EIGHT = ("左下角袋", "左上角袋", "bottom left corner", "top left corner")
ROTATIONS = {
    "drill_c009": {
        "description": [("從左到右", "從上到下", "left to right", "top to bottom"), CORNER, ORDER],
        "standardCriteria": [CORNER],
        "coaching/a813e6f2efb52ec4/text": [CORNER],
        "coaching/9e79a63791b64b42/text": [ORDER],
    },
    "drill_c023": {"standardCriteria": [EIGHT], "coaching/a450c0be623c7855/text": [EIGHT]},
}


def check_rotations(copies):
    verified = {}
    for name, expected in ROTATIONS.items():
        verified[name] = {}
        for index, code in enumerate(LANGS[1:]):
            phrases = {}
            for key, pairs in expected.items():
                text = copies[name][code][key]
                for pair in pairs:
                    portrait, landscape = pair[index * 2:index * 2 + 2]
                    if text.count(portrait) != 1 or landscape in text:
                        raise ValueError(f"{name}/{code}/{key}: check orientation")
                    phrases.setdefault(key, []).append(dict(portrait=portrait, landscape=landscape))
            verified[name][code] = phrases
    return verified


def check_title(name, number, token, hant, english):
    if name == "drill_c022":
        labels = {"Snipaste_2026_06_02_00_19_36": ("母球橫向往返", "Cue ball across the table and back"),
                  "Snipaste_2026_06_02_00_22_05": ("母球縱向往返", "Cue ball down the table and back")}[token]
    else:
        labels = {"drill_c009": ("母球進右下角袋", "Cue ball to the bottom right corner"),
                  "drill_c012": ("母球進左側中袋", "Cue ball to the left side pocket"),
                  "drill_c023": ("8 號球進左下角袋", "8 ball to the bottom left corner")}[name]
    if (hant, english) != (f"第 {number} 桿 · " + labels[0], f"Shot {number} · " + labels[1]):
        raise ValueError(f"{name}/{number}: check portrait title")


def audit(drafts=DRAFTS):
    docs, copies, hashes, boards, shots = {}, {}, {}, {}, {}
    for name in (PLAN, *DRILLS, *NEXT_DRILLS):
        docs[name], copies[name], hashes[name] = tables(name, drafts)
    _, media = inputs(DRILLS + NEXT_DRILLS)
    for name in NEXT_DRILLS:
        for token, group in tutorial_groups(name, docs[name]):
            board = check_board(name, token, group)
            boards[name + "/" + token] = board
            steps = json.loads((BOARDS / board["file"]).read_bytes(), object_pairs_hook=unique)["steps"]
            pictures = [s["image"] for s in group["sections"] if s.get("params")]
            for n, (image, step) in enumerate(zip(pictures, steps, strict=True), 1):
                key = f"tutorial/{token}/{image}/caption"
                title = f"tutorial/{token}/{image}/title"
                check_title(name, n, token, copies[name]["zh-Hant"][title], copies[name]["en"][title])
                captions = [copies[name][code][key] for code in LANGS]
                shots[image] = check_step(name, n, step, captions)
    lessons = lesson_doses(docs[PLAN], docs)
    return copies, dict(hashes=hashes, lessons=lessons, boards=boards, shots=shots,
                        rotatingPhrases=check_rotations(copies),
                        masters={stem: row["masterSHA256"] for stem, row in media.items()})


def label(records, key):
    return "".join(f'<span lang="{lang}"{" hidden" if lang != LANGS[0] else ""}>'
                   f'{escape(records[lang][key])}</span>' for lang in LANGS)


def render(folder, copies, audit_data):
    page = [Path(__file__).with_name("beginner_review.html").read_text()]
    for name in copies:
        page.append(f'<a href="#{name}">{label(copies[name], "nameZh")}</a>')
    page.append('</nav><main>')
    shown = set()
    for name, records in copies.items():
        page.append(f'<section id="{name}"><h2>{label(records, "nameZh")}</h2>')
        if name == PLAN:
            for lesson, rows in audit_data["lessons"].items():
                page.append(f'<h3>{label(records, lesson + "/title")} · '
                            f'{sum(row["attempts"] for row in rows)} 球</h3><ul>')
                for row in rows:
                    drill = row["drill"]
                    group = "tutorial/" + row["token"] + "/title"
                    title = label(copies[drill], group if group in copies[drill]["zh-Hans"] else "nameZh")
                    default = (row["defaultRounds"], row["defaultBallsPerRound"])
                    current = (row["rounds"], row["ballsPerRound"])
                    note = "" if current == default else f' <mark>单练 {default[0]} × {default[1]}</mark>'
                    page.append(f'<li><a href="#{drill}">{title}</a> {current[0]} × {current[1]}{note}</li>')
                page.append('</ul>')
        for key in records["zh-Hans"]:
            parts = key.split("/")
            if parts[0] == "tutorial" and parts[2] in audit_data["masters"] and parts[2] not in shown:
                stem = parts[2]
                shown.add(stem)
                link = quote(os.path.relpath(MASTERS / (stem + ".png"), folder))
                warning = audit_data["shots"].get(stem, {}).get("scratchExample")
                page.append(f'<figure><a href="{link}"><img src="{link}" alt="{escape(stem)}"></a>'
                            '<figcaption>点击查看竖版母图' + (' · 母球落袋反例' if warning else '') + '</figcaption></figure>')
            page.append(f'<article><small>{escape(key)}</small><div>')
            for code in LANGS:
                page.append(f'<p lang="{code}">{escape(records[code][key])}</p>')
            page.append('</div></article>')
        page.append('</section>')
    if shown != set(audit_data["masters"]):
        raise ValueError("Review omits master images")
    return "\n".join(page) + "</main></body></html>\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    folder = args.output.resolve()
    if ROOT in folder.parents and ROOT / "output" not in folder.parents:
        parser.error("use an output/ subdirectory")
    records, evidence = audit()
    html = render(folder, records, evidence)
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "index.html").write_text(html)
    (folder / "review.json").write_text(json.dumps(evidence, indent=2, ensure_ascii=False) + "\n")
