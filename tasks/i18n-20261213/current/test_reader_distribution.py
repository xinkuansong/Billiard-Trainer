import base64
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from check_reader_distribution import GUIDE, GUIDES, PAGES, check_collection_versions, check_sheet, linked_pages, check_specialist_versions
from reader_review import DOWNLOAD, digest, follow_up_scenes, write_sheet


class ReaderDistributionTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        for name in GUIDES:
            (self.folder / name).write_text("")
        self.links = [f"[form](current/reader/{name})" for name in PAGES]
        (self.folder / GUIDE).write_text("\n".join(self.links))

    def test_each_sheet_has_one_active_target_across_guides(self):
        other = self.folder / GUIDES[-1]
        other.write_text(self.links[0])
        self.assertEqual(set(linked_pages(self.folder)), set(PAGES))
        other.write_text(self.links[0].replace("current/", "previous/"))
        with self.assertRaisesRegex(ValueError, "Conflicting"):
            linked_pages(self.folder)
        other.write_text("")
        (self.folder / GUIDE).write_text("\n".join(self.links[1:]))
        with self.assertRaisesRegex(ValueError, "Missing"):
            linked_pages(self.folder)

    def test_new_notes_cannot_send_readers_to_older_forms(self):
        guide = self.folder / "WAVE-new.md"
        for link in ("archive/reader/reader-en.html", "archive/reader-en.html#first",
                     "archive/follow-up-zh-Hant.html", "archive/reader/pockets-en.html"):
            with self.subTest(link=link):
                guide.write_text(f"[试读]({link})")
                with self.assertRaisesRegex(ValueError, "Conflicting"):
                    linked_pages(self.folder)

    def test_explicit_archives_are_only_allowed_outside_the_handoff(self):
        old = "[英语旧稿](archive/reader/follow-up-en.html)"
        (self.folder / "old.md").write_text(old)
        self.assertEqual(set(linked_pages(self.folder)), set(PAGES))
        with (self.folder / GUIDE).open("a") as f:
            f.write("\n" + old)
        with self.assertRaisesRegex(ValueError, "Archived"):
            linked_pages(self.folder)

    def test_unknown_reader_page_is_not_ignored_in_new_notes(self):
        (self.folder / "new.md").write_text("[Reader](current/reader/renamed.html)")
        with self.assertRaisesRegex(ValueError, "Unrecognized"):
            linked_pages(self.folder)

    def form(self, script=DOWNLOAD, locale="en", fields=("region", "terms", "practice"),
             images=(b"first", b"second")):
        path = self.folder / "aim-en.html"
        meta = dict(locale=locale, questions=[["terms"], ["practice"]],
                    captures={k: {"sha256": digest(k.encode())} for k in ("first", "second")})
        meta["revision"] = digest(json.dumps(meta, sort_keys=True).encode())[:16]
        html = f'<html lang="{locale}"><body data-rev="{meta["revision"]}">'
        html += "".join(f'<textarea id="{key}"></textarea>' for key in fields)
        html += "".join(f'<img src="data:image/png;base64,{base64.b64encode(i).decode()}">' for i in images)
        path.write_text(html + f"<script>{script}</script></body></html>")
        meta["pageSHA256"] = digest(path.read_bytes())
        path.with_suffix(".json").write_text(json.dumps(meta))
        return path

    def test_matching_saved_digest_alone_cannot_approve_a_stale_page(self):
        self.assertEqual(check_sheet(self.form())[1], 2)
        for change in [dict(script="answers.trim()"), dict(locale="zh-Hant"),
                       dict(images=(b"second", b"first")), dict(fields=("region", "terms"))]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                check_sheet(self.form(**change))
        path = self.form()
        path.write_text(path.read_text() + " ")
        with self.assertRaisesRegex(ValueError, "Page changed"):
            check_sheet(path)

    def test_handoff_matches_both_stages_even_when_edited_pages_have_new_digests(self):
        pages, expected = {}, {}
        for code in ("en", "zh-Hant"):
            for stroke, stages in ((False, ("reader", "follow-up")), (True, ("title", "context"))):
                pair = expected[code, stroke] = []
                for stage in stages:
                    name = f"{stage}-{code}.html"
                    page = pages[name] = self.folder / name
                    page.write_text(f"{code} {stage} original")
                    form = dict(locale=code, pageSHA256=digest(page.read_bytes()))
                    page.with_suffix(".json").write_text(json.dumps(form))
                    pair.append(form)
        with patch("check_reader_distribution.current_forms",
                   side_effect=lambda code, stroke: expected[code, stroke]):
            check_collection_versions(pages)
            for name, page in pages.items():
                metadata = page.with_suffix(".json")
                html, proof = page.read_bytes(), metadata.read_bytes()
                with self.subTest(name=name):
                    page.write_bytes(html + b" altered")
                    with self.assertRaisesRegex(ValueError, name):
                        check_collection_versions(pages)
                    metadata.write_text(json.dumps(dict(json.loads(proof), pageSHA256=digest(page.read_bytes()))))
                    with self.assertRaisesRegex(ValueError, name):
                        check_collection_versions(pages)
                page.write_bytes(html)
                metadata.write_bytes(proof)

    def test_specialist_pages_cannot_authorize_their_own_rewritten_prompt(self):
        def originals(folder):
            for name, (kind, code) in PAGES.items():
                if kind in ("aim", "patterns", "rules", "speeds"):
                    page = folder / name
                    page.write_text(f"{code} {kind} original")
                    form = dict(locale=code, pageSHA256=digest(page.read_bytes()))
                    page.with_suffix(".json").write_text(json.dumps(form))

        originals(self.folder)
        pages = {p.name: p for p in self.folder.glob("*.html")}
        self.assertEqual(len(pages), 8)
        with patch("check_reader_distribution.rebuild_specialist_forms", side_effect=originals):
            check_specialist_versions(pages)
            for name, page in pages.items():
                with self.subTest(name=name):
                    page.write_text("changed")
                    with self.assertRaisesRegex(ValueError, name):
                        check_specialist_versions(pages)
                    meta = page.with_suffix(".json")
                    meta.write_text(json.dumps(dict(json.loads(meta.read_bytes()), pageSHA256=digest(page.read_bytes()))))
                    with self.assertRaisesRegex(ValueError, name):
                        check_specialist_versions(pages)
                    originals(self.folder)

    def test_pattern_sheets_require_the_right_scene_and_language_for_each_question(self):
        from pattern_reader import questions
        from check_theory_steps import SECTIONS

        for code in ("en", "zh-Hant"):
            keys = ("order", "finish", "backup")
            topics = [(key, title, [], prompt) for key, (title, prompt) in zip(keys, questions(code))]
            images = {key: base64.b64encode(key.encode()).decode() for key in keys}
            names = [f"language-theory-pattern-{code}-{page}-{values[0]}.png"
                     for page, values in SECTIONS.items()]
            path = self.folder / f"patterns-{code}.html"
            for index, order in enumerate((names, names[::-1], [n.replace(code, "other") for n in names])):
                captures = {key: dict(file=name, sha256=digest(key.encode())) for key, name in zip(keys, order)}
                proof = dict(stage="patterns", locale=code, captures=captures)
                write_sheet(code, topics, images, proof, self.folder)
                if index:
                    with self.assertRaisesRegex(ValueError, "Wrong pattern"):
                        check_sheet(path)
                else:
                    self.assertEqual(check_sheet(path)[1], 3)

    def test_guide_and_speed_reference_are_separate_and_in_the_same_language(self):
        from speed_reader import KEYS, names, prompts
        for code in ("en", "zh-Hant"):
            path = self.folder / f"speeds-{code}.html"
            frames = names(code)
            images = {key: base64.b64encode(key.encode()).decode() for key in KEYS}
            for order in (frames, frames[::-1], names("en" if code != "en" else "zh-Hant")):
                captures = {key: dict(file=name, sha256=digest(key.encode())) for key, name in zip(KEYS, order)}
                proof = dict(stage="speeds", locale=code, captures=captures)
                write_sheet(code, prompts(code), images, proof, self.folder)
                if order == frames:
                    self.assertEqual(check_sheet(path)[1], 3)
                else:
                    with self.assertRaisesRegex(ValueError, "Wrong speed"):
                        check_sheet(path)

    def test_follow_up_needs_both_openings_and_the_two_shots_next_to_the_right_question(self):
        topics = [(key, key, [], "prompt") for key in ("contact", "bothSides", "tip")]
        for code in ("en", "zh-Hant"):
            path = self.folder / f"follow-up-{code}.html"
            frames = {name: scene.encode() for name, _, scene in follow_up_scenes(code, readouts=True)}
            layouts = {name: base64.b64encode(data).decode() for name, data in frames.items()}
            proof = dict(locale=code, captures={name: {"sha256": digest(data)} for name, data in frames.items()})
            write_sheet(code, topics, {}, proof, self.folder, layouts=layouts)
            with self.assertRaisesRegex(ValueError, "Missing shot readouts"):
                check_sheet(path)
            proof = dict(locale=code, captures=proof["captures"], readouts=True)
            write_sheet(code, topics, {}, proof, self.folder, layouts=layouts)
            self.assertEqual(check_sheet(path)[1], 4)
            html = path.read_text()
            start = html.rindex('<div style="display:grid;')
            end = html.index("</div>", start) + len("</div>")
            wrong = html[:start].replace('<textarea id="bothSides"', html[start:end] + '<textarea id="bothSides"')
            path.write_text(wrong + html[end:])
            proof["pageSHA256"] = digest(path.read_bytes())
            path.with_suffix(".json").write_text(json.dumps(proof))
            with self.assertRaisesRegex(ValueError, "Wrong illustrations"):
                check_sheet(path)
