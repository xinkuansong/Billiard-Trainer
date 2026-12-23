"""Audit the local questionnaires linked from the current handoff, without opening answers."""
import base64
import json
from pathlib import Path
import re
from urllib.parse import unquote

from tempfile import TemporaryDirectory

from content import ROOT, unique
from reader_responses import current_forms, verify_questionnaire
from reader_review import DOWNLOAD, digest, follow_up_scenes

HERE = Path(__file__).resolve().parent
GUIDE = "HUMAN-ACCEPTANCE.md"
GUIDES = (GUIDE, "P2-WAVE8.md", "P2-WAVE11.md", "P2-WAVE290.md", "P2-WAVE296.md", "P2-WAVE312.md", "P2-WAVE390.md")
QUESTIONS = {
    "reader": ("dose", "criteria", "sectionSwitch", "mediaSwitch", "diagonal"),
    "follow-up": ("contact", "bothSides", "tip"),
    "title": ("title",),
    "context": ("score", "heading", "lesson", "rules"),
    "aim": ("terms", "practice"),
    "patterns": ("order", "finish", "backup"),
    "speeds": ("guide", "spectrum", "reference"),
    "rules": ("rack", "off", "zone", "first", "usage"),
}
PAGES = {f"{name}-{code}.html": (name, code)
         for name in (*QUESTIONS, "pockets") for code in ("en", "zh-Hant")}


def check_sheet(path):
    name, code = PAGES[path.name]
    meta = json.loads(path.with_suffix(".json").read_bytes(), object_pairs_hook=unique)
    raw = path.read_bytes()
    if name == "pockets":
        # These four sequential prompts use a separate schema and allow point marks.
        from pocket_review import build
        page, proof = build(code)
        if meta.pop("page") != digest(raw) or proof != meta or page.encode() != raw:
            raise ValueError(f"Wrong pocket sheet: {path}")
        return proof["revision"], len(proof["cards"])
    html = raw.decode()
    if meta.pop("pageSHA256") != digest(raw):
        raise ValueError(f"Page changed: {path}")
    revision = meta.pop("revision")
    if (digest(json.dumps(meta, sort_keys=True).encode())[:16] != revision
            or f'<body data-rev="{revision}">' not in html):
        raise ValueError(f"Unexpected revision: {path}")
    if meta["locale"] != code or f'<html lang="{code}">' not in html:
        raise ValueError(f"Wrong language: {path}")
    keys = tuple(q[0] for q in meta["questions"])
    fields = re.findall(r'<(?:input|textarea) [^>]*?id="([^"]+)"', html)
    if keys != QUESTIONS[name] or fields != ["region", *keys]:
        raise ValueError(f"Wrong questionnaire or fields: {path}")
    if html.count("<script") != 1 or f"<script>{DOWNLOAD}</script>" not in html:
        raise ValueError(f"Stale download code: {path}")
    captures = [meta["frame"]] if name == "rules" else list(meta.get("captures", {}).values())
    images = re.findall(r'<img [^>]*?src="data:image/png;base64,([^"]+)"', html)
    expected = {"reader": 4, "follow-up": 4, "aim": 2, "rules": 1, "patterns": 3}.get(name, 0)
    if name == "speeds":
        from html import escape
        from speed_reader import validate_topics
        validate_topics(meta)
        expected = 3
        sections = re.findall(r"<section[^>]*>(.*?)</section>", html, re.S)
        if len(sections) != expected:
            raise ValueError(f"Missing speed question: {path}")
        for section, (key, title, _, prompt) in zip(sections, meta["questions"]):
            if (section.count("<img ") != 1 or f"<h2>{escape(title)}</h2>" not in section or
                    f'{escape(prompt)}<textarea id="{key}"' not in section):
                raise ValueError(f"Wrong speed illustration or question: {key}")
    if name == "patterns":
        from pattern_reader import FIELDS, questions
        from check_theory_steps import SECTIONS
        sections = re.findall(r"<section[^>]*>(.*?)</section>", html, re.S)
        if meta.get("stage") != name or list(meta["captures"]) != list(keys) or len(sections) != len(keys):
            raise ValueError(f"Missing pattern sections: {path}")
        for key, section, prompt in zip(keys, sections, questions(code)):
            page = FIELDS[key][0]
            file = f"language-theory-pattern-{code}-{page}-{SECTIONS[page][0]}.png"
            if (meta["captures"][key]["file"] != file or section.count("<img ") != 1
                    or f'id="{key}"' not in section or f'<h2>{prompt[0]}</h2>' not in section):
                raise ValueError(f"Wrong pattern illustration or question: {key}")
    if name == "follow-up":
        scenes = follow_up_scenes(code, readouts=True)
        if meta.get("readouts") is not True or list(meta["captures"]) != [s[0] for s in scenes]:
            raise ValueError(f"Missing shot readouts: {path}")
        sections = re.findall(r"<section[^>]*>(.*?)</section>", html, re.S)
        if len(sections) != len(keys):
            raise ValueError(f"Unexpected follow-up sections: {path}")
        for key, section in zip(keys, sections):
            labels = [label for label, question, _ in scenes if question == key]
            if (f'id="{key}"' not in section or re.findall(r'<img alt="([^"]+)"', section) != labels
                    or section.count("<img ") != len(labels)):
                raise ValueError(f"Wrong illustrations for {key}: {path}")
    if (len(images) != expected or html.count("<img ") != expected
            or [digest(base64.b64decode(data, validate=True)) for data in images]
            != [item["sha256"] for item in captures]):
        raise ValueError(f"Images differ from the questions: {path}")
    return revision, len(images)


def linked_pages(folder):
    pages = {}
    # The handoff defines each live target. Older reports also appear in search results.
    documents = set(GUIDES) | {p.name for p in folder.glob("*.md")}
    for document in [GUIDE, *sorted(documents - {GUIDE})]:
        links = re.findall(r'\[([^\]\n]*)\]\(([^)\n]+)\)', (folder / document).read_text())
        for label, href in links:
            link = unquote(re.split(r"[?#]", href, maxsplit=1)[0])
            path = Path(link)
            if path.suffix != ".html" or ("reader" not in path.parts and path.name not in PAGES):
                continue
            if label.endswith(("旧稿", "舊稿")):
                if document == GUIDE:
                    raise ValueError(f"Archived questionnaire in {GUIDE}: {link}")
                continue
            target = (folder / path).resolve()
            if target.name not in PAGES:
                raise ValueError(f"Unrecognized questionnaire in {document}: {link}")
            if document == GUIDE:
                pages.setdefault(target.name, target)
            if pages.get(target.name) != target:
                raise ValueError(f"Conflicting distribution links in {document}: {link}")
    if missing := set(PAGES) - pages.keys():
        raise ValueError(f"Missing questionnaires: {sorted(missing)}")
    return pages


def check_collection_versions(pages):
    """Check the actual handoff links against what the two-stage collector accepts."""
    for code in ("en", "zh-Hant"):
        for stroke, stages in ((False, ("reader", "follow-up")), (True, ("title", "context"))):
            forms = current_forms(code, stroke=stroke)
            for stage, form in zip(stages, forms, strict=True):
                verify_questionnaire(pages[f"{stage}-{code}.html"], form)


def rebuild_specialist_forms(folder):
    import aim_reader
    import pattern_reader
    import rule_reader
    import speed_reader

    # These references are fixed by the published handoff, not by the pages under test.
    base = ROOT / "output/i18n-20261213"
    wave = base / "wave14"
    aim = aim_reader.evidence(wave, "zddh", source_root=wave / "work/queue-zddh/source")
    for code in ("en", "zh-Hant"):
        aim_reader.sheet(wave, folder, "zddh", aim, code)
        rule_reader.sheet(wave, folder, code, source_root=wave / "work/queue-zddt/source")
        pattern_reader.generate(base / "wave64/388D", ROOT, folder, code)
        speed_reader.generate(wave, "zdga", folder, code)


def check_specialist_versions(pages):
    """Rebuild the four single-stage sets independently of the handoff and its digests."""
    with TemporaryDirectory() as tmp:
        folder = Path(tmp)
        rebuild_specialist_forms(folder)
        for name, (kind, _) in PAGES.items():
            if kind in ("aim", "rules", "patterns", "speeds"):
                proof = json.loads((folder / name).with_suffix(".json").read_bytes(), object_pairs_hook=unique)
                verify_questionnaire(pages[name], proof)


if __name__ == "__main__":
    pages = linked_pages(HERE)
    check_collection_versions(pages)
    check_specialist_versions(pages)
    for filename, path in sorted(pages.items()):
        revision, count = check_sheet(path)
        print(filename, revision, count, "verified images")
