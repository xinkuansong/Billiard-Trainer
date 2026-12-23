"""Compare hand-authored C00 or C03 candidates with the frozen source, masters and sequences.

Reads only. Output is an offline review page, never an app resource or screenshot.
"""
import argparse
from html import escape
import json
import os
import re
from pathlib import Path
from urllib.parse import quote
from hashlib import sha256

from content import ROOT, SOURCES, fields, unique, validate
from figure_inputs import collect, RESOURCES
from directions import LOCATIONS

BASE = Path(__file__).resolve().parent
TARGETS = ("zh-Hant", "en")
PILOT = {"drill_c001": [1, 8, 2, 3, 4], "drill_c010": [8] * 7}


# C03 stays out of the in-app pilot and the C00 asset manifest.
ORDERS = {**PILOT, "drill_c011": [8] * 5}

# Only these display fields follow the table. The tutorial art is always portrait.
ROTATING = {
    "drill_c001": {"description", "coaching/057106cb09f84f21/text"},
    "drill_c010": {"description", "standardCriteria"},
    "drill_c011": {"standardCriteria"},
}


def direction_pairs(drill, records):
    pairs = {}
    for code, portrait, landscape in zip(("zh-Hans", "zh-Hant", "en"), ("左下角袋", *LOCATIONS["左下角袋"]),
                                        ("左上角袋", *LOCATIONS["左上角袋"])):
        fields = {key: text for key, text in records[code].items()
                  if not key.startswith("tutorial/") and portrait in text}
        assert set(fields) == ROTATING[drill], (code, fields)
        pairs[code] = {}
        for key, text in fields.items():
            assert text.count(portrait) == 1 and landscape not in text
            pairs[code][key] = text.replace(portrait, landscape, 1)
    return pairs


def checks(drill, drafts):
    path, digest = SOURCES[drill]
    source = path.read_bytes()
    assert sha256(source).hexdigest() == digest
    master = json.loads((ROOT / "content/tutorial-figures-manifest.json").read_bytes(), object_pairs_hook=unique)
    images = collect(drill, master)
    snapshot = fields(drill, source)
    records = {"zh-Hans": snapshot}
    hashes = {"zh-Hans": digest}
    for code in TARGETS:
        data = (drafts / code / (drill + ".json")).read_bytes()
        records[code] = validate(drill, code, data)
        hashes[code] = sha256(data).hexdigest()
        if code == "en":
            for key, text in records[code].items():
                assert not re.search("[一-鿿]", text), (key, text)
    file, = (ROOT / "content/position_play/sequences").glob(drill + "__manual01-*.json")
    raw = file.read_bytes()
    assert raw == (RESOURCES / "DrillBoards" / file.name).read_bytes()
    hashes["sequence"] = sha256(raw).hexdigest()
    steps = json.loads(raw, object_pairs_hook=unique)["steps"]
    assert len(steps) == len(ORDERS[drill])
    assert len(images) == len(steps) + 1
    for i, step in enumerate(steps, 1):
        stem = f"{drill}_s{i:02d}"
        shot = step["shot"]
        aim = step["analysis"]["aim"]
        ball = ORDERS[drill][i-1]
        assert aim["pocket"] == shot["pocket"] == "topLeft"
        assert aim["targetBallKey"] == shot["targetKey"] == f"_{ball}"
        assert step["potted"] == [shot["targetKey"]] and not step["cuePocketed"]
        assert step["analysis"]["firstContact"]["ballKey"] == shot["targetKey"]
        assert images[stem]["params"] == {k: shot[k] for k in ("spinX", "spinY", "velocity")}
        path = f"tutorial/manual01/{stem}/"
        for code, texts in records.items():
            label = texts[path + "title"]
            caption = texts[path + "caption"]
            assert re.findall(r"(\d+)\s*(?:号球|號球|ball\b)", label) == [str(ball)], (code, label)
            assert ("bottom left" if code == "en" else "左下角袋") in label.lower().replace("-", " "), (code, label)
            assert re.findall(r"[-+]?\d+(?:\.\d+)?°", caption) == [f'{aim["aimAngleDegrees"]:.1f}°'], (code, caption)
    direction_pairs(drill, records)
    return records, hashes, images


def report(folder, drafts, *, pack="C00"):
    drills, heading = {
        "C00": (tuple(PILOT), "基本功 · 第三阶段第一课"),
        "C03": (("drill_c011",), "准度 · 近台小角度进球"),
    }[pack]
    folder.mkdir(parents=True, exist_ok=True)
    page = ['''<!doctype html><html lang="zh-Hans"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>三语教学审校</title><style>
body{margin:2rem auto;max-width:1310px;padding:0 1rem;font:16px/1.65 system-ui;background:#fafbf9;color:#1c3026}
h2{margin:3rem 0 0}h3{border-top:1px solid #a4c4b5;padding-top:1rem}a{color:#125336}
article{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:1rem;margin:.7rem 0}
p{white-space:pre-line;background:white;border:1px solid #e0e4e1;border-radius:12px;margin:0;padding:1rem}
b{display:block;font-size:12px;letter-spacing:.05em;color:#376751;margin-bottom:.35rem}
aside{display:flex;align-items:center;gap:1rem}img{max-height:320px;max-width:45vw;border-radius:8px}small{overflow-wrap:anywhere;color:#566f63}
@media(max-width:760px){article{grid-template-columns:1fr}}
</style><h1>''' + heading + '''</h1>
<div>供术语与逐杆教学审校。简中为当前源文，繁中和英文为候选。原文方位对应竖图，随球桌变化的字段另列横桌候选。下方展示原始母版和录制参数，供离线对照，不代表应用内界面。<br>
<a href="sha256.json">输入摘要</a></div>''']
    manifest = {}
    for drill in drills:
        records, hashes, images = checks(drill, drafts)
        manifest[drill] = hashes
        horizontal = direction_pairs(drill, records)
        original = records["zh-Hans"]
        print(drill, len(original), "fields per target,", len(images), "figures,", hashes)
        page.append(f'<h2 id="{drill}">{escape(original["nameZh"])}</h2>')
        last = ""
        for key in original:
            group = key.split("/")[2] if key.startswith("tutorial/") else "动作信息"
            if group != last:
                last = group
                page.append(f'<h3>{escape(group)}</h3>')
                if group in images:
                    item = images[group]
                    master = RESOURCES / "DrillTutorials" / (group + ".png")
                    url = quote(os.path.relpath(master, folder))
                    detail = json.dumps(item["params"], ensure_ascii=False) if item["params"] else "开局图"
                    page.append(f'<aside><a href="{url}"><img loading="lazy" src="{url}" alt="{group}"></a><small>{escape(detail)}</small></aside>')
            page.append(f'<small>{escape(key)}</small><article>')
            for code in records:
                page.append(f'<p lang="{code}"><b>{code}</b>{escape(records[code][key])}</p>')
            page.append('</article>')
            if key in ROTATING[drill]:
                page.append('<small>横桌候选 · topLeft · 只供对应横桌页面复核</small><article>')
                for code in records:
                    page.append(f'<p lang="{code}"><b>{code}</b>{escape(horizontal[code][key])}</p>')
                page.append('</article>')
    (folder / 'index.html').write_text('\n'.join(page) + '</html>')
    (folder / 'sha256.json').write_text(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--drafts", type=Path, default=BASE / "drafts")
    parser.add_argument("--pack", choices=["C00", "C03"], default="C00")
    args = parser.parse_args()
    report(args.out, args.drafts, pack=args.pack)
