import json
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
import unittest

import beginner_review as review
from progress import coverage, DRAFTS


class BeginnerReviewTests(unittest.TestCase):
    def test_drafts_are_separate_and_validate_location_and_pairs(self):
        with TemporaryDirectory() as temp:
            root = Path(temp)
            for lang in ("en", "zh-Hant"):
                (root / lang).mkdir()
                shutil.copy(DRAFTS / lang / "drill_c001.json", root / lang)
            self.assertEqual(coverage(root, drafts=True)["fieldsPerLocale"]["paired"], 34)
            self.assertEqual(coverage(root)["fieldsPerLocale"]["paired"], 0)
            wrong = (root / "en/drill_c001.json").rename(root / "en/drill_c010.json")
            with self.assertRaisesRegex(ValueError, "location"):
                coverage(root, drafts=True)
            wrong.unlink()
            with self.assertRaisesRegex(ValueError, "Unpaired"):
                coverage(root, drafts=True)

    def test_dose_override_keeps_default_and_both_layouts(self):
        plan, *rest = [json.loads(review.SOURCES[name][0].read_bytes())
                       for name in (review.PLAN, *review.DRILLS, *review.NEXT_DRILLS)]
        drills = {item["id"]: item for item in rest}
        data = review.lesson_doses(plan, drills)
        self.assertEqual(len(data), 9)
        self.assertEqual([sum(r["attempts"] for r in rows) for rows in data.values()],
                         [225, 180, 180, 175, 159, 130, 155, 170, 146])
        a, b, _ = data["plan_beginner.stage02.lesson02"]
        self.assertEqual([(r["rounds"], r["ballsPerRound"], r["defaultBallsPerRound"])
                          for r in (a, b)], [(5, 12, 15), (2, 12, 15)])
        drills["drill_c022"]["sets"]["perFormation"].reverse()
        with self.assertRaisesRegex(ValueError, "formation"):
            review.lesson_doses(plan, drills)

    def test_real_series_and_caption_and_outcome_drift(self):
        _, queue = review.inputs(review.NEXT_DRILLS)
        self.assertEqual(len(queue), 30)
        self.assertEqual(sum(row["layout"] == "initial" for row in queue.values()), 5)
        tokens = {row["formation"] for name, row in queue.items() if name.startswith("drill_c022_")}
        self.assertEqual(tokens, {"Snipaste_2026_06_02_00_19_36", "Snipaste_2026_06_02_00_22_05"})
        def shot(name, n):
            path, = review.BOARDS.glob(name + "__*.json")
            return json.loads(path.read_bytes())["steps"][n - 1]
        step = shot("drill_c023", 3)
        self.assertTrue(review.check_step("drill_c023", 3, step, ["Shot 3 · 0.1°"])["scratchExample"])
        with self.assertRaisesRegex(ValueError, "caption"):
            review.check_step("drill_c023", 3, step, ["Shot 3 · 0.2°"])
        step["cuePocketed"] = False
        with self.assertRaisesRegex(ValueError, "outcome"):
            review.check_step("drill_c023", 3, step, ["Shot 3 · 0.1°"])
        step = shot("drill_c009", 1)
        self.assertFalse(review.check_step("drill_c009", 1, step, ["Shot 1"])["scratchExample"])
        with self.assertRaisesRegex(ValueError, "caption"):
            review.check_step("drill_c009", 1, step, ["Shot 1 · 0.0°"])

    def test_portrait_is_not_rotated_with_a_table(self):
        review.check_title("drill_c023", 4, "manual01", "第 4 桿 · 8 號球進左下角袋",
                           "Shot 4 · 8 ball to the bottom left corner")
        with self.assertRaisesRegex(ValueError, "portrait"):
            review.check_title("drill_c023", 4, "manual01", "第 4 桿 · 8 號球進左下角袋",
                               "Shot 4 · 8 ball to the top left corner")
        with self.assertRaisesRegex(ValueError, "portrait"):
            review.check_title("drill_c022", 1, "Snipaste_2026_06_02_00_19_36",
                               "第 1 桿 · 母球縱向往返", "Shot 1 · Cue ball down the table and back")

    def test_complete_review_binds_final_drafts_and_all_references(self):
        records, evidence = review.audit()
        self.assertEqual(len(evidence["boards"]), 5)
        self.assertEqual(len(evidence["shots"]), 25)
        self.assertEqual(sum(s["scratchExample"] for s in evidence["shots"].values()), 2)
        self.assertEqual(len(evidence["rotatingPhrases"]["drill_c009"]["en"]), 4)
        self.assertEqual(len(evidence["rotatingPhrases"]["drill_c023"]["zh-Hant"]), 2)
        page = review.render(review.ROOT / "output", records, evidence)
        self.assertEqual(page.count("<article>"), 249)
        self.assertEqual(page.count("<img "), 44)
        records["drill_c009"]["en"]["description"] = "top to bottom"
        with self.assertRaisesRegex(ValueError, "orientation"):
            review.check_rotations(records)
