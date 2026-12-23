from base64 import b64encode
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from reader_responses import first_receipt, illustrations, load_response, render, uses_layout_only_form
from reader_review import RESOURCES, digest, gallery


class ReaderReturnTests(unittest.TestCase):
    def setUp(self):
        self.forms = []
        self.files = []
        for rev, count in (("first", 5), ("follow", 3)):
            topics = [(str(i), "heading", ["text"], "prompt") for i in range(count)]
            self.forms.append(dict(locale="zh-Hant", revision=rev, questions=topics))
            answers = {q[0]: "test <script> &\nword" for q in topics}
            answers["region"] = "test"
            self.files.append(json.dumps(dict(language="zh-Hant", revision=rev, answers=answers)).encode())

    def test_passive_private_review(self):
        for r in ("TW", "HK"):
            html = render(r, "R-1", self.forms, self.files)
            self.assertIn(r + " / R-1", html)
            self.assertEqual(html.count("&lt;script&gt; &amp;\nword"), 8)
            self.assertNotIn("<script", html)
            self.assertIn("未判分", html)

    def test_reject_language_and_reordered_versions(self):
        for region, files in (("en", self.files), ("TW", self.files[::-1]), ("HK", self.files[:1])):
            with self.assertRaises(ValueError):
                render(region, "R-1", self.forms, files)
        with self.assertRaises(ValueError):
            render("TW", "<img>", self.forms, self.files)

    def test_first_return_before_follow_up(self):
        form, raw = self.forms[0], self.files[0]
        for region, source, payload in (("en", form, raw), ("HK", self.forms[1], self.files[1]),
                                        ("TW", form, self.files[1]), ("TW", form, raw.replace(b'"test"', b'" "'))):
            with self.assertRaises(ValueError):
                first_receipt(region, "A", source, payload)
        obj = json.loads(raw)
        obj["answers"]["2"] = "不清楚"
        first_receipt("TW", "A", form, json.dumps(obj).encode())

    def test_invisible_only_answers_cannot_be_registered_or_paired(self):
        for part, raw in enumerate(self.files):
            for key in ("region", "0"):
                for blank in ("\u200b", "\u2060", "\u2800", "\u115f", "\u1160", "\u3164", "\uffa0",
                              "\u2800\u115f \u200d", "\t \n\u0301\u200d\ufe0f"):
                    with self.subTest(part=part, key=key, blank=repr(blank)):
                        data = json.loads(raw)
                        data["answers"][key] = blank
                        files = list(self.files)
                        files[part] = json.dumps(data).encode()
                        if part == 0:
                            with self.assertRaisesRegex(ValueError, "Missing response"):
                                first_receipt("TW", "A", self.forms[0], files[0])
                        with self.assertRaisesRegex(ValueError, "Missing response"):
                            render("TW", "A", self.forms, files)

    def test_rejects_unpaired_surrogate_before_recording_first_return(self):
        for part, raw in enumerate(self.files):
            files = list(self.files)
            data = json.loads(raw)
            data["answers"]["0"] = "tip\ud800"
            files[part] = json.dumps(data).encode()
            if part == 0:
                with self.assertRaisesRegex(ValueError, "Invalid Unicode"):
                    first_receipt("TW", "A", self.forms[0], files[0])
            with self.assertRaisesRegex(ValueError, "Invalid Unicode"):
                render("TW", "A", self.forms, files)

    def test_preserves_joiners_combining_marks_and_original_bytes(self):
        data = json.loads(self.files[0])
        answer = "  \u2800不\u200b清楚 e\u0301 👩\u200d🏫  "
        data["answers"]["0"] = answer
        raw = json.dumps(data, ensure_ascii=False).encode()
        receipt = first_receipt("TW", "A", self.forms[0], raw)
        self.assertEqual(receipt["firstSHA256"], digest(raw))
        self.assertIn(answer, render("TW", "A", self.forms, [raw, self.files[1]], json.dumps(receipt)))

    def test_receipt_binds_first_raw_bytes_and_anonymous_group(self):
        receipt = json.dumps(first_receipt("TW", "A", self.forms[0], self.files[0]))
        self.assertNotIn("test", receipt)
        self.assertIn("首答文件与登记摘要一致", render("TW", "A", self.forms, self.files, receipt))
        self.assertIn("未对照首答登记摘要", render("TW", "A", self.forms, self.files))
        for region, reader, files in (("HK", "A", self.files), ("TW", "B", self.files),
                                      ("TW", "A", [self.files[0] + b" ", self.files[1]])):
            with self.assertRaisesRegex(ValueError, "differs"):
                render(region, reader, self.forms, files, receipt)
        with self.assertRaises(ValueError):
            render("TW", "A", self.forms, self.files, "null")

    def test_missing_unknown_blank_and_duplicate_answers(self):
        data = json.loads(self.files[0])
        for k, v in (("region", "  "), ("0", []), ("extra", "x"), ("0", None)):
            obj = json.loads(self.files[0])
            obj["answers"][k] = v
            with self.assertRaises(ValueError):
                load_response(json.dumps(obj), self.forms[0])
        del data["answers"]["3"]
        with self.assertRaises(ValueError):
            load_response(json.dumps(data), self.forms[0])
        with self.assertRaisesRegex(ValueError, "duplicate"):
            load_response(self.files[0].replace(b'"region":', b'"region":"HK","region":'), self.forms[0])


class ReviewImageTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.assets = self.base / "wave14/review-test"
        self.assets.mkdir(parents=True)
        self.forms, self.files = [], []
        for revision, topics, scenes in (
            ("a", ["dose", "criteria", "sectionSwitch", "mediaSwitch", "diagonal"],
             [(k, k) for k in ("dose", "sectionSwitch", "mediaSwitch", "diagonal")]),
            ("b", ["contact", "bothSides", "tip"],
             [("Layout 1", "gallery-1-large"), ("Layout 2", "gallery-2-large")]),
        ):
            frames = {}
            for label, scene in reversed(scenes):
                filename = f"lesson-{scene}-en.png"
                (self.assets / filename).write_bytes(scene.encode())
                frames[label] = dict(file=filename, batch="test", sha256=digest(scene.encode()))
            self.forms.append(dict(locale="en", revision=revision, captures=frames,
                                   questions=[[key, key, [], "prompt"] for key in topics]))
            answers = {key: key for key in topics}
            answers["region"] = "TEST"
            self.files.append(json.dumps(dict(language="en", revision=revision, answers=answers)).encode())

    def test_original_images_appear_beside_their_questions_in_display_order(self):
        html = render("en", "TEST", self.forms, self.files, base=self.base)
        self.assertEqual(html.count("data:image/png;base64,"), 6)
        self.assertIn('href="#bothSides"', html)
        self.assertIn("缺少逐杆读数", html)
        self.assertNotIn("<script", html)
        for key in ("dose", "sectionSwitch", "mediaSwitch", "diagonal", "bothSides"):
            article = html.split(f'id="{key}"')[1].split("</article>")[0]
            scenes = ["gallery-1-large", "gallery-2-large"] if key == "bothSides" else [key]
            positions = [article.index(b64encode(s.encode()).decode()) for s in scenes]
            self.assertEqual(positions, sorted(positions))

    def test_layout_only_versions_are_exact_and_language_bound(self):
        for language, revision in (("en", "283f3e5196362e8e"), ("zh-Hant", "92c0ac772b8023ff")):
            raw = json.dumps(dict(language=language, revision=revision))
            self.assertTrue(uses_layout_only_form(language, raw))
            self.assertFalse(uses_layout_only_form("en" if language == "zh-Hant" else "zh-Hant", raw))
            self.assertFalse(uses_layout_only_form(language, raw.replace(revision, "unknown")))
            self.assertFalse(uses_layout_only_form(language, "null"))

    def test_new_sheet_shows_the_exact_pair_with_the_tip_answer(self):
        form = self.forms[1]
        form["readouts"] = True
        with self.assertRaisesRegex(ValueError, "Unexpected questionnaire"):
            illustrations(form, True, self.base)
        for shot in (1, 2):
            filename = f"lesson-sidespin-1-{shot}-en.png"
            data = f"shot-{shot}".encode()
            (self.assets / filename).write_bytes(data)
            form["captures"][f"Layout 1 · Shot {shot}"] = dict(file=filename, batch="test", sha256=digest(data))
        html = render("en", "TEST", self.forms, self.files, base=self.base)
        self.assertEqual(html.count("data:image/png;base64,"), 8)
        self.assertNotIn("缺少逐杆读数", html)
        tip = html.split('id="tip"')[1].split("</article>")[0]
        self.assertEqual(tip.count("<img "), 2)
        self.assertLess(tip.index(b64encode(b"shot-1").decode()), tip.index(b64encode(b"shot-2").decode()))
        form["captures"]["Layout 1 · Shot 2"] = form["captures"]["Layout 1 · Shot 1"]
        with self.assertRaisesRegex(ValueError, "Wrong image"):
            illustrations(form, True, self.base)

    def test_mismatched_missing_and_substituted_images_are_rejected(self):
        first, second = self.forms
        images = second["captures"]
        with self.assertRaisesRegex(ValueError, "Unexpected questionnaire"):
            illustrations(dict(second, captures={"Layout 1": images["Layout 1"]}), True, self.base)
        with self.assertRaisesRegex(ValueError, "Unexpected questionnaire"):
            illustrations(dict(first, questions=first["questions"][1:]), False, self.base)
        with self.assertRaisesRegex(ValueError, "Wrong image"):
            illustrations(dict(second, captures={"Layout 1": images["Layout 2"],
                                                 "Layout 2": images["Layout 1"]}), True, self.base)
        (self.assets / images["Layout 1"]["file"]).write_bytes(b"substitution")
        with self.assertRaisesRegex(ValueError, "Image changed"):
            render("en", "TEST", self.forms, self.files, base=self.base)


class GalleryTests(unittest.TestCase):
    def write(self, name, obj):
        path = self.base / name
        path.parent.mkdir(exist_ok=True)
        path.write_text(json.dumps(obj))

    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)
        self.write("manifest-a.json", {"snapshot_id": "s"})
        self.write("remote-a/fetch-verification.json", {"verified": True, "snapshot_id": "s"})
        self.write("native-audit.json", {"a": {"snapshot": "s", "results": {
            "CueLanguageUITests/testSidespinGalleryEnglishAtLargeSize": "Passed"}}})
        file = "CueDrill-drill_c076-en.json"
        self.write("bundle-a.json", {"files": {file: digest((RESOURCES / file).read_bytes())}})
        self.dir = self.base / "review-a"
        self.dir.mkdir()
        self.frames = []
        for number in (1, 2):
            stem = f"lesson-gallery-{number}-large-en"
            image = stem.encode()
            tree = f"Button, label: 'Layout {number} · text', Selected".encode()
            (self.dir / (stem + ".png")).write_bytes(image)
            (self.dir / (stem + "-tree.txt")).write_bytes(tree)
            self.frames.append(dict(file=stem + ".png", sha256=digest(image), treeHash=digest(tree)))
        self.write("review-a/frames.json", self.frames)

    def test_uses_only_verified_pair(self):
        proof, images = gallery(self.base, "en", "a")
        self.assertEqual(list(proof), ["Layout 1", "Layout 2"])
        self.assertEqual(len(images), 2)
        with self.assertRaisesRegex(ValueError, "Missing passing"):
            gallery(self.base, "zh-Hant", "a")
        self.write("remote-a/fetch-verification.json", {"verified": False, "snapshot_id": "s"})
        with self.assertRaisesRegex(ValueError, "Unverified"):
            gallery(self.base, "en", "a")

    def test_tip_images_require_correct_shot_page_and_readout_in_the_viewer(self):
        for shot, side in enumerate(("Left", "Right"), 1):
            stem = f"lesson-sidespin-1-{shot}-en"
            image = stem.encode()
            tree = ("Button, label: 'Layout 1 · text', Selected\n"
                    f"identifier: 'tutorialMediaPosition', label: '{shot+1} / 15'\n"
                    f"identifier: 'tutorialMediaParams_drill_c076_manual01_s0{shot}', "
                    f"label: '{side} 50%, Soft · 1.5 m/s'").encode()
            (self.dir / (stem + ".png")).write_bytes(image)
            path = self.dir / (stem + "-tree.txt")
            path.write_bytes(tree)
            self.frames.append(dict(file=stem + ".png", sha256=digest(image), treeHash=digest(tree)))
        self.write("review-a/frames.json", self.frames)
        proof, _ = gallery(self.base, "en", "a", readouts=True)
        self.assertEqual(len(proof), 4)
        for a, b in [(b"Right", b"Left"), (b"s02", b"s01"), (b"3 / 15", b"1 / 15"),
                     (b"manual01", b"manual02"), (b"1.5", b"2.0"), (b"tutorialMediaParams", b"tutorialSection")]:
            changed = tree.replace(a, b)
            path.write_bytes(changed)
            self.frames[-1]["treeHash"] = digest(changed)
            self.write("review-a/frames.json", self.frames)
            with self.subTest(change=a), self.assertRaisesRegex(ValueError, "full-screen readout"):
                gallery(self.base, "en", "a", readouts=True)

    def test_rejects_wrong_selection_even_with_updated_hash(self):
        path = self.dir / "lesson-gallery-2-large-en-tree.txt"
        path.write_bytes((self.dir / "lesson-gallery-1-large-en-tree.txt").read_bytes())
        with self.assertRaisesRegex(ValueError, "hash mismatch"):
            gallery(self.base, "en", "a")
        self.frames[1]["treeHash"] = digest(path.read_bytes())
        self.write("review-a/frames.json", self.frames)
        with self.assertRaisesRegex(ValueError, "Wrong selected"):
            gallery(self.base, "en", "a")
