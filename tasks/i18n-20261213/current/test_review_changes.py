"""Regression coverage for the offline, locale-specific review queue."""
from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from progress import rows
from review_catalog import check_receipts, receipt, LANGS, HERE, product_question
from review_changes import affected, archived, compare, dependencies, from_git


class ReviewChangesTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.graph = dependencies()
        cls.inventory = rows("content-queue.csv")
        cls.results = {(r["ID"], lang): (1, int(r["计划课次"] if r["ID"].startswith("plan_") else r["节"]), 0, "sha")
                       for r in cls.inventory for lang in LANGS}

    def test_catalog_distinguishes_product_questions_from_reader_feedback(self):
        questions = {r["ID"]: product_question(r["ID"]) for r in self.inventory}
        self.assertEqual({key for key, note in questions.items() if note and key.startswith("drill_")},
                         {"drill_c042", "drill_c065", "drill_c069", "drill_c071"})
        self.assertEqual({key for key, note in questions.items() if "热身" in note}, {"plan_fullskill"})
        self.assertEqual(sum("估时" in v for v in questions.values()), 12)
        self.assertFalse(any("试读" in v or "教练" in v for v in questions.values()))

    def test_structure_and_inventory(self):
        check_receipts(self.results, self.inventory)
        for pair in [("drill_c001", "en"), ("plan_beginner", "zh-Hant")]:
            with self.subTest(pair=pair):
                wrong = dict(self.results)
                wrong[pair] = (1, 0, 0, "sha")
                with self.assertRaisesRegex(ValueError, "Swift"):
                    check_receipts(wrong, self.inventory)
                with self.assertRaisesRegex(ValueError, "inventory"):
                    check_receipts(self.results, [{**r, "节": "0", "计划课次": "0"} if r["ID"] == pair[0] else r
                                                  for r in self.inventory])
                del wrong[pair]
                with self.assertRaisesRegex(ValueError, "results"):
                    check_receipts(wrong, self.inventory)
        with self.assertRaisesRegex(ValueError, "inventory"):
            check_receipts(self.results, self.inventory[:-1] + self.inventory[:1])

    def test_duplicate_readback(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "log"
            path.write_text("drill_c010 en 36 11 2 hash\n" * 2)
            with self.assertRaisesRegex(ValueError, "Duplicate"):
                receipt(path)

    def test_missing_wrong_or_repeated_archive(self):
        file = HERE / "drafts/en/drill_c010.json"
        key = "drill_c010", "en"
        old = {key: (36, 11, 2, sha256(file.read_bytes()).hexdigest())}
        new = {key: (36, 11, 2, "other")}
        self.assertEqual(archived(old, old, []), {})
        self.assertEqual(archived(old, new, [file])[key], json.loads(file.read_bytes())["strings"])
        for logs, files in [({}, []), (old, []), (old, [file, file]),
                            (old, [HERE / "drafts/zh-Hant/drill_c010.json"]),
                            ({key: (36, 0, 2, "x")}, [file])]:
            with self.subTest(files=files), self.assertRaises(ValueError):
                archived(logs, new, files)

    def test_stale_source_even_if_old_hash_matches(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "old.json"
            obj = json.loads((HERE / "drafts/en/drill_c010.json").read_bytes())
            obj["sourceSHA256"] = "0" * 64
            path.write_text(json.dumps(obj))
            key = "drill_c010", "en"
            with self.assertRaisesRegex(ValueError, "wrong sourceSHA256"):
                archived({key: (36, 11, 2, sha256(path.read_bytes()).hexdigest())},
                         {key: (36, 11, 2, "different")}, [path])

    def test_only_relevant_lesson_stage_and_references(self):
        lid = "plan_beginner.stage03.lesson01"
        self.assertEqual(affected("plan_beginner", lid + "/summary", self.graph), ([lid], []))
        stage, refs = affected("plan_beginner", "plan_beginner.stage03/goal", self.graph)
        self.assertEqual(stage, [lid[:-1]+str(i) for i in range(1, 4)])
        self.assertFalse(refs)
        linked, refs = affected("drill_c010", "nameZh", self.graph)
        self.assertIn(lid, linked)
        self.assertIn("plan_beginner/" + lid + "/title", refs)
        self.assertEqual(affected("drill_c010", "description", self.graph), ([lid], []))

    def test_formation_and_language_do_not_leak(self):
        item = "drill_c076"
        part = "tutorial/manual02/drill_c076_manual02_s01"
        graph = ({(item, "manual01"): {"first"}, (item, "manual02"): {"second"}, (item, "*"): {"unknown"}}, {})
        fields = [dict(key=part+"/title", values=["甲", "Title", "乙"], image="second.heic", wide=None),
                  dict(key=part+"/caption", values=["示例", "After", "範例"], image=None, wide=None)]
        after = {(item, lang): (2, 1, 0, "new") for lang in LANGS}
        hashes = {key: "prior" for key in after}
        old = {(item, lang): {row["key"]: row["values"][idx] for row in fields} for idx, lang in enumerate(LANGS, 1)}
        old[item, "en"][part+"/caption"] = "Before"
        catalog = [dict(id=item, name=item, pack="C09", fields=fields)]
        result = compare(catalog, after, hashes, old, graph)
        self.assertEqual([p["state"] for p in result["packets"]], ["edited", "serialization"])
        change, = result["edits"]
        self.assertEqual((change["language"], change["image"], change["lessons"]),
                         ("en", "second.heic", ["second", "unknown"]))
        del hashes[item, "zh-Hant"]
        self.assertEqual(compare(catalog, after, hashes, old, graph)["packets"][1]["state"], "unavailable")

    def test_git_requires_explicit_revision(self):
        with self.assertRaises(ValueError):
            from_git("HEAD", {})
