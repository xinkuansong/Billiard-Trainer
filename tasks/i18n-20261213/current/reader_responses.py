"""Pair downloaded M1 answers locally. This tool cannot certify readers or assess meaning."""
import argparse
from base64 import b64encode
from html import escape
import json
from pathlib import Path
import re
from tempfile import TemporaryDirectory

from content import ROOT, unique
from reader_input import require_answer
from reader_review import FRAMES, digest, follow_up, follow_up_scenes, generate

OUTPUT = ROOT / "output/i18n-20261213"
SHEETS = Path("wave64/326D/reader")
FOLLOW_UP = Path("wave64/352D/reader")
GALLERY_BATCH = "zdeu"
REGIONS = {"en": "en", "TW": "zh-Hant", "HK": "zh-Hant"}


def verify_questionnaire(page, form):
    """Match both the questions and the downloadable page to a regenerated form."""
    metadata = json.loads(page.with_suffix(".json").read_bytes(), object_pairs_hook=unique)
    if metadata != form or digest(page.read_bytes()) != form["pageSHA256"]:
        raise ValueError(f"Questionnaire changed since distribution: {page.name}")


def current_forms(language, base=OUTPUT, *, stroke=False, legacy_layouts=False):
    # Recreate both original questionnaires from the live sources and verified native evidence.
    # The temporary copies are removed before any private answers are opened.
    with TemporaryDirectory() as temp:
        folder = Path(temp)
        if stroke:
            from stroke_reader import generate as generate_stroke, STAGES
            generate_stroke(language, folder)
            sheets = STAGES
        else:
            generate(base / "wave14", language, batch="zai", output=folder)
            follow_up(language, folder, batch="zbu" if legacy_layouts else GALLERY_BATCH,
                      base=base / "wave14", readouts=not legacy_layouts)
            sheets = ("reader", "follow-up")
        forms = []
        for kind in sheets:
            name = f"{kind}-{language}.json"
            directory = FOLLOW_UP if kind == "follow-up" and not legacy_layouts else SHEETS
            original = base / directory / name
            form = json.loads((folder / name).read_bytes(), object_pairs_hook=unique)
            verify_questionnaire(original.with_suffix(".html"), form)
            forms.append(form)
        return forms


def load_response(raw, form):
    obj = json.loads(raw, object_pairs_hook=unique)
    if not isinstance(obj, dict) or set(obj) != {"language", "revision", "answers"}:
        raise ValueError("Unexpected response format")
    if obj["language"] != form["locale"] or obj["revision"] != form["revision"]:
        raise ValueError("Unexpected language, revision or questionnaire order")
    answers = obj["answers"]
    keys = {"region", *(q[0] for q in form["questions"])}
    if not isinstance(answers, dict) or set(answers) != keys:
        raise ValueError("Missing or extra responses")
    for key in sorted(keys):
        # Check completeness without normalizing the reader's words or receipt bytes.
        require_answer(answers[key], key)
    return answers


def uses_layout_only_form(code, raw):
    """Only two archived follow-up versions had the layouts but no shot readouts."""
    previous = {"en": "283f3e5196362e8e", "zh-Hant": "92c0ac772b8023ff"}
    obj = json.loads(raw, object_pairs_hook=unique)
    return isinstance(obj, dict) and obj.get("language") == code and obj.get("revision") == previous[code]


def check_reader(reader):
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,24}", reader):
        raise ValueError("Use a short anonymous reader code")


def first_receipt(region, reader, form, raw):
    """Bind a first return to its anonymous code without copying any answers."""
    check_reader(reader)
    stroke = form.get("series") == "S07"
    if (form["locale"] != REGIONS[region] or len(form["questions"]) != (1 if stroke else 5)
            or (stroke and form["stage"] != "title")):
        raise ValueError("Expected the independent first questionnaire for this region")
    load_response(raw, form)
    return {"region": region, "reader": reader, "revision": form["revision"],
            "firstSHA256": digest(raw)}


def illustrations(form, followup, base):
    """Reattach the exact verified screenshots. Never use paths from a reader's answers."""
    if "captures" not in form:  # Plain-text questionnaires have no image manifest.
        return {}
    locale = form["locale"]
    if followup:
        scenes = follow_up_scenes(locale, readouts=form.get("readouts", False))
    else:
        scenes = [(key, key, key) for _, key in FRAMES]
    captures = form["captures"]
    titles = {q[0]: q[1] for q in form["questions"]}
    if (captures.keys() != {label for label, _, _ in scenes}
            or any(key not in titles for _, key, _ in scenes)):
        raise ValueError("Unexpected questionnaire images")
    result = {}
    for label, question, scene in scenes:
        meta = captures[label]
        batch = meta["batch"]
        filename = f"lesson-{scene}-{locale}.png"
        if not re.fullmatch("[a-z]+", batch) or meta["file"] != filename:
            raise ValueError(f"Wrong image for {label}")
        data = (base / "wave14" / f"review-{batch}" / filename).read_bytes()
        if digest(data) != meta["sha256"]:
            raise ValueError(f"Image changed for {label}")
        caption = label if followup else titles[question]
        result.setdefault(question, []).append(
            f'<figure><figcaption>{escape(caption)} · {batch.upper()}</figcaption>'
            f'<img alt="{escape(caption)}" src="data:image/png;base64,{b64encode(data).decode("ascii")}"></figure>')
    return result


def render(region, reader, forms, files, receipt=None, *, base=OUTPUT):
    check_reader(reader)
    stages = [(f.get("series"), f.get("stage")) for f in forms]
    stroke = stages == [("S07", "title"), ("S07", "context")]
    if not stroke and stages != [(None, None), (None, None)]:
        raise ValueError("Mismatched questionnaire series")
    if stroke and receipt is None:
        raise ValueError("A title-only receipt is required for S07")
    heading = "直线推白球专项" if stroke else "首课试读"
    if [len(form["questions"]) for form in forms] != ([1, 4] if stroke else [5, 3]) or len(files) != 2:
        raise ValueError("Expected both questionnaires in order")
    if receipt is not None and json.loads(receipt, object_pairs_hook=unique) != first_receipt(
            region, reader, forms[0], files[0]):
        raise ValueError("First return, reader code or region differs from the receipt")
    page = ['<!doctype html><html lang="zh-Hans"><meta charset="utf-8">',
            '<meta name="viewport" content="width=device-width,initial-scale=1">',
            """<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'">""",
            f'<title>{heading} · 待审</title>'
            '<style>body{max-width:54rem;margin:2rem auto;'
            'padding:0 1rem;color:#1e3227;font:1rem/1.6 system-ui;overflow-wrap:anywhere}'
            'article{border-top:1px solid #bdcec4;break-inside:avoid}p,blockquote{white-space:pre-wrap}'
            'blockquote{background:#eef5ef;margin:0 0 1rem;padding:1rem}small,figcaption{color:#526259}'
            '.pictures{display:grid;gap:1rem;grid-template-columns:repeat(auto-fit,minmax(min(100%,19rem),1fr))}'
            'figure{margin:0;text-align:center}img{display:block;width:min(100%,25rem);height:auto;margin:.5rem auto}'
            'a{color:#175632}article:target{border-top:3px solid #175632}'
            '@media print{img{max-height:48vh;object-fit:contain}article{break-inside:auto}figure{break-inside:avoid}}</style>',
            f'<h1>{heading} · {region} / {reader}</h1>',
            '<p>首答文件与登记摘要一致。</p>' if receipt is not None else '<p>未对照首答登记摘要。</p>',
            '<p>待技术和地区审读。请人工核对两份答卷的地区、常用语言、日期、作答人和先后顺序。'
            '以下保留读者原话，分组由收卷人指定，未判分。</p>']
    for index, (title, form, raw) in enumerate(zip(("独立复述", "对照补题"), forms, files)):
        if form["locale"] != REGIONS[region]:
            raise ValueError("Region and language mismatch")
        answers = load_response(raw, form)
        pictures = illustrations(form, index == 1, base)
        page.extend([f'<h2>{title} · {escape(form["revision"])}</h2>',
                     f'<p>{escape(answers["region"])}</p>', f'<small>SHA-256 {digest(raw)}</small>'])
        for key, heading, excerpts, question in form["questions"]:
            page.append(f'<article id="{escape(key)}" lang="{form["locale"]}"><h3>{escape(heading)}</h3>')
            page.extend(f'<p>{escape(text)}</p>' for text in excerpts)
            if key in pictures:
                page.append('<div class="pictures">' + "".join(pictures[key]) + '</div>')
            if key == "tip" and "bothSides" in pictures and "tip" not in pictures:
                page.append('<p lang="zh-Hans">旧版仅附摆球图，缺少逐杆读数。本答句不能用于判定读数理解。</p>')
                page.append('<a lang="zh-Hans" href="#bothSides">回看上一题的两张球形图</a>')
            page.append(f'<p>{escape(question)}</p><blockquote>{escape(answers[key])}</blockquote></article>')
    return "\n".join(page) + "</html>"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stroke", action="store_true", help="S07 title and follow-up only")
    parser.add_argument("region", choices=REGIONS)
    parser.add_argument("reader", help="Anonymous code only")
    parser.add_argument("first", type=Path)
    parser.add_argument("second", nargs="?", type=Path)
    parser.add_argument("output", nargs="?", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--record-first", type=Path, help="Validate the initial answers before distributing follow-up")
    mode.add_argument("--receipt", type=Path, help="Compare the initial file with its earlier receipt")
    args = parser.parse_args()
    if args.record_first:
        if args.second or args.output:
            parser.error("--record-first only accepts the first questionnaire")
    elif not args.second or not args.output:
        parser.error("Supply both returns and an output path, or use --record-first")
    second = args.second.read_bytes() if args.second else None
    # Recognize only the two previously issued layout-only versions, then revalidate the
    # archived sheets and original images. Never attach new diagrams to an older return.
    code = REGIONS[args.region]
    legacy = not args.stroke and second is not None and uses_layout_only_form(code, second)
    forms = current_forms(code, stroke=args.stroke, legacy_layouts=legacy)
    first = args.first.read_bytes()
    if args.record_first:
        report = json.dumps(first_receipt(args.region, args.reader, forms[0], first)) + "\n"
    else:
        report = render(args.region, args.reader, forms, [first, second],
                        args.receipt.read_bytes() if args.receipt else None)
    with (args.record_first or args.output).open("x", encoding="utf-8") as destination:
        destination.write(report)
