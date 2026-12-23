import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from reader_review import FRAMES, RESOURCES, ROOT, digest, follow_up, inputs, review_frames


class ReaderRevisionTests(unittest.TestCase):
    def test_follow_up_preserves_blind_sheet_and_tracks_source_versions(self):
        for code in ("en", "zh-Hant"):
            first = self.base / f"reader-{code}.html"
            first.write_text("first answers")
            follow_up(code, self.base)
            self.assertEqual(first.read_text(), "first answers")
            record = json.loads((self.base / f"follow-up-{code}.json").read_text())
            self.assertEqual(record["locale"], code)
            self.assertEqual(record["captures"], {})
            self.assertEqual([q[0] for q in record["questions"]], ["contact", "bothSides", "tip"])
            self.assertEqual(len(record["sources"]), 3)
            for path, checksum in record["sources"].items():
                self.assertEqual(digest((ROOT / path).read_bytes()), checksum)
            body = (self.base / f"follow-up-{code}.html").read_bytes()
            self.assertEqual(digest(body), record["pageSHA256"])
            self.assertNotIn(b"<img", body)

    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.write("manifest-a.json", {"snapshot_id": "fresh"})
        self.write("remote-a/fetch-verification.json", {"verified": True, "snapshot_id": "fresh"})
        self.audit = {"snapshot": "fresh", "results": {
            "CueLanguageUITests/test" + case: "Passed" for case in
            ("PlanHomeEnglish", "DiagonalLessonTitlesInComposer", "ReaderChangesLanguageWhilePresented")
        }}
        self.write("native-audit.json", {"a": self.audit})
        self.sources = {f.name: digest(f.read_bytes()) for f in RESOURCES.glob("*-en.json")}
        self.write("bundle-a.json", {"files": self.sources})
        frames = []
        for _, scene in FRAMES:
            name = "lesson-" + scene + "-en"
            image, tree = name.encode(), (name + "-tree").encode()
            folder = self.base / "review-a"
            folder.mkdir(exist_ok=True)
            (folder / (name + ".png")).write_bytes(image)
            (folder / (name + "-tree.txt")).write_bytes(tree)
            frames.append({"file": name + ".png", "sha256": digest(image), "treeHash": digest(tree)})
        self.write("review-a/frames.json", frames)

    def write(self, relative, obj):
        path = self.base / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(obj))

    def test_one_revision_with_locale_specific_pass(self):
        _, _, proof = inputs(self.base, "en", "a")
        self.assertEqual(len(proof["captures"]), 4)
        self.assertEqual({v["snapshot"] for v in proof["captures"].values()}, {"fresh"})
        with self.assertRaisesRegex(ValueError, "PlanHomeTraditional"):
            review_frames(self.base, "zh-Hant", "a")

    def test_captured_before_failure_does_not_qualify(self):
        self.audit["results"]["CueLanguageUITests/testReaderChangesLanguageWhilePresented"] = "Failed"
        self.write("native-audit.json", {"a": self.audit})
        with self.assertRaisesRegex(ValueError, "ReaderChanges"):
            inputs(self.base, "en", "a")

    def test_changed_guide_rejects_old_interview(self):
        self.sources["CueDrill-drill_c010-en.json"] = "old"
        self.write("bundle-a.json", {"files": self.sources})
        with self.assertRaisesRegex(ValueError, "Text changed"):
            inputs(self.base, "en", "a")

    def test_audit_and_receipt_must_both_match_manifest(self):
        self.write("manifest-a.json", {"snapshot_id": "other"})
        with self.assertRaisesRegex(ValueError, "snapshot"):
            inputs(self.base, "en", "a")
        self.audit["snapshot"] = "other"
        self.write("native-audit.json", {"a": self.audit})
        with self.assertRaisesRegex(ValueError, "Unverified"):
            inputs(self.base, "en", "a")

    def test_modified_tree_is_rejected(self):
        (self.base / "review-a/lesson-mediaSwitch-en-tree.txt").write_text("changed")
        with self.assertRaisesRegex(ValueError, "hash mismatch"):
            inputs(self.base, "en", "a")
