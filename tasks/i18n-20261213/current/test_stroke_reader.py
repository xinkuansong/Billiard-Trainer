import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from reader_responses import SHEETS, current_forms, first_receipt, render
from reader_review import read
from stroke_reader import generate, HERE


class StrokeReviewTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)
        self.folder = self.base / SHEETS
        generate("zh-Hant", self.folder)

    def test_title_has_no_context_or_answers(self):
        generate("en", self.folder)
        for code in ("en", "zh-Hant"):
            title, context = current_forms(code, self.base, stroke=True)
            page = (self.folder / f"title-{code}.html").read_text()
            table = read(HERE / "drafts" / code / "drill_c022.json")["strings"]
            self.assertEqual(title["questions"][0][2], [table["nameZh"]])
            self.assertEqual(context["questions"][0][2],
                             [table[k] for k in ("nameZh", "description", "standardCriteria")])
            self.assertIn(table["nameZh"], page)
            for clue in ("push shot", "push out", "Straight Cue-Ball Push", "推桿", "進球",
                         table["standardCriteria"], table["description"]):
                self.assertNotIn(clue, page)

    def test_changed_context_or_manifest_does_not_qualify(self):
        for suffix in ("html", "json"):
            page = self.folder / f"context-zh-Hant.{suffix}"
            original = page.read_text()
            page.write_text(original.replace("成功", "XXX"))
            with self.assertRaisesRegex(ValueError, "changed since distribution"):
                current_forms("zh-Hant", self.base, stroke=True)
            page.write_text(original)

    def test_record_and_pair_same_region_only(self):
        forms = current_forms("zh-Hant", self.base, stroke=True)
        files = [json.dumps(dict(revision=f["revision"], language=f["locale"],
                                 answers=dict(region="TEST", **{q[0]: "<test>" for q in f["questions"]}))).encode()
                 for f in forms]
        receipt = json.dumps(first_receipt("TW", "TEST", forms[0], files[0]))
        self.assertNotIn("test", receipt)
        page = render("TW", "TEST", forms, files, receipt)
        self.assertEqual(page.count("&lt;test&gt;"), 5)
        self.assertIn("直线推白球专项", page)
        self.assertNotIn("首课试读", page)
        for region, pair, answers, proof in (
                ("TW", forms, files, None), ("HK", forms, files, receipt),
                ("TW", forms, files[::-1], receipt), ("TW", forms[::-1], files, receipt),
                ("TW", forms, [files[0]+b" ", files[1]], receipt),
                ("TW", [forms[0], dict(forms[1], series="other")], files, receipt)):
            with self.assertRaises(ValueError):
                render(region, "TEST", pair, answers, proof)
