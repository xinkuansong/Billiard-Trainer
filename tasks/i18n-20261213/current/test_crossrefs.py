"""Run with python3 -B -m unittest discover -s tasks/i18n-20261213/current -p test_crossrefs.py."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from crossrefs import DRAFTS, TARGETS, audit, ball_numbers, contains, coverage, inspect_field, references


class Links(unittest.TestCase):
    def test_spaced_k_ball_only_matches_an_actual_lesson_reference(self):
        texts = {"plan_a": {"nameZh": "计划", "s/title": "阶段", "l/title": "K 球综合挑战"},
                 "a": {"nameZh": "K球综合挑战"}, "b": {"nameZh": "K球综合挑战"}}
        lesson = {"id": "l", "phases": [{"drills": [{"drillId": "a"}]}]}
        objects = {"plan_a": {"stages": [{"id": "s", "lessons": [lesson]}]}}
        self.assertEqual(list(references(objects, texts)), [("plan_a", "l/title", "a", "lesson-title")])

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        for locale in TARGETS:
            (self.root / locale).mkdir()
            for name in ("drill_c001", "drill_c010", "drill_c022", "drill_c023",
                         "drill_c032", "drill_c033", "plan_beginner"):
                path = Path(locale, name + ".json")
                (self.root / path).write_bytes((DRAFTS / path).read_bytes())

    def change(self, locale, identifier, key, text):
        path = self.root / locale / (identifier + ".json")
        packet = json.loads(path.read_bytes())
        if text is None:
            del packet["strings"][key]
        else:
            packet["strings"][key] = text
        path.write_text(json.dumps(packet, ensure_ascii=False))

    def test_real_corpus_and_future_edges(self):
        result = audit(self.root, ["C00", "C05", "C44"])
        self.assertFalse(result["blocked"])
        links = {(e["identifier"], e["target"], e["locale"]) for e in result["links"]}
        for src, target in (("drill_c032", "drill_c033"), ("drill_c033", "drill_c032"),
                            ("plan_beginner", "drill_c010"), ("plan_beginner", "drill_c022")):
            for locale in TARGETS:
                self.assertIn((src, target, locale), links)
        pending = {(e["identifier"], e["target"]) for e in result["deferred"] if "candidate" in e}
        self.assertEqual(pending, {("drill_c010", "drill_c014"), ("drill_c023", "drill_c016")})
        self.assertTrue(any(e["code"] == "stage-title" for e in result["deferred"]))

    def test_missing_complete_pair_does_not_pass_required_scope(self):
        for locale in TARGETS:
            (self.root / locale / "drill_c033.json").unlink()
        result = audit(self.root, ["C05"])
        self.assertEqual(result["blocked"], [
            {"code": "required-draft", "pack": "C05", "identifier": "drill_c033"}
        ])
        self.assertTrue(any(e["target"] == "drill_c033" and "candidate" in e for e in result["deferred"]))

    def test_unpaired_draft_fails_existing_gate(self):
        (self.root / "en/drill_c033.json").unlink()
        with self.assertRaisesRegex(ValueError, "Unpaired"):
            audit(self.root)

    def test_missing_field_fails_existing_gate(self):
        self.change("en", "drill_c032", "nameZh", None)
        with self.assertRaisesRegex(ValueError, "nameZh"):
            audit(self.root)

    def test_existing_reference_is_rechecked_when_its_target_arrives(self):
        key = "tutorial/manual01/practice/content"
        self.change("en", "drill_c010", key, "Try the Stop Shot Distance Ladder.")
        for locale in TARGETS:
            path = Path(locale, "drill_c014.json")
            (self.root / path).write_bytes((DRAFTS / path).read_bytes())
        self.change("en", "drill_c014", "nameZh", "Stop Shots at Seven Distances")
        result = audit(self.root)
        self.assertTrue(any(e["code"] == "quoted-reference" and e["target"] == "drill_c014"
                            and e["usesLegacyAlias"] for e in result["review"]))
        self.change("en", "drill_c010", key, "Try Stop Shots at Seven Distances next.")
        fixed = audit(self.root)
        self.assertTrue(any(e["target"] == "drill_c014" and e["locale"] == "en" and e["field"] == key
                            for e in fixed["links"]))
        self.assertFalse(any(e.get("target") == "drill_c014" and e["locale"] == "en" for e in fixed["review"]))

    def test_changed_packet_after_load_is_rejected(self):
        def change_draft(*args, **kwargs):
            result = coverage(*args, **kwargs)
            self.change("en", "drill_c032", "nameZh", "Changed")
            return result

        with patch("crossrefs.coverage", side_effect=change_draft):
            with self.assertRaisesRegex(ValueError, "draft changed during review"):
                audit(self.root)

    def test_renamed_lesson_and_ui_drift(self):
        self.change("en", "plan_beginner", "plan_beginner.stage02.lesson01/title", "Straight Cue-Ball Push")
        self.change("zh-Hant", "drill_c010", "nameZh", "停球")
        errors = audit(self.root)["blocked"]
        self.assertEqual({e["code"] for e in errors}, {"ui-title", "lesson-title"})
        self.assertTrue(any(e.get("usesLegacyAlias") and e["target"] == "drill_c022" for e in errors))

    def test_alias_in_prose_and_shared_alias_need_review(self):
        self.change("en", "drill_c032", "tutorial/manual01/practice/content", "Try Long Diagonal to Corner Pocket.")
        self.change("zh-Hant", "drill_c033", "nameZh", "中距離角度球")
        result = audit(self.root)
        self.assertFalse(result["blocked"])
        self.assertTrue(any(e["code"] == "quoted-reference" and e["usesLegacyAlias"] for e in result["review"]))
        self.assertTrue(any(e["code"] == "shared-alias" for e in result["review"]))
        self.assertFalse(contains("Stop Shotship", "Stop Shots"))
        self.assertTrue(contains("Try Stop Shots.", "Stop Shots"))

    def test_stage_title_must_reference_the_drill_and_prose_is_not_a_title(self):
        lesson = dict(id="l", phases=[dict(drills=[dict(drillId="drill_x")])])
        objects = {"plan_x": dict(stages=[dict(id="s", lessons=[lesson])])}
        texts = {"plan_x": {"nameZh": "计划", "s/title": "定杆", "l/title": "短球",
                            "s/goal": "定杆后把母球停住"},
                 "drill_x": {"nameZh": "定杆"}, "drill_y": {"nameZh": "短球"}}
        self.assertEqual(list(references(objects, texts)), [("plan_x", "s/title", "drill_x", "stage-title")])

    def test_no_plan_links_for_unknown_id(self):
        lesson = dict(id="l", phases=[dict(drills=[dict(drillId="missing")])])
        with self.assertRaisesRegex(ValueError, "unresolved lesson"):
            list(references({"plan_x": dict(stages=[dict(id="s", lessons=[lesson])])},
                            {"plan_x": {"nameZh": "计划", "s/title": "计划", "l/title": "短球"}}))


class Facts(unittest.TestCase):
    def test_order_and_scratch_do_not_imply_a_run(self):
        for text in ('Pocket the 1 through the 8 in order without scratching.', '依序打進指定袋，母球留在檯面上。'):
            self.assertIn(('review', 'consecutive'), self.checks('standardCriteria', '按顺序连续打进指定袋', text))

    def test_streak_scope(self):
        source = '连续挑战，五球全部连续进袋'
        for text in ('Try again. Run all five balls.', '連續挑戰，依序打進五顆球。'):
            self.assertIn(('review', 'consecutive'), self.checks('standardCriteria', source, text))
        for text in ('Play consecutive attempts. Run all five balls.', '連續挑戰，連續打進五顆球。'):
            self.assertNotIn(('review', 'consecutive'), self.checks('standardCriteria', source, text))
        self.assertFalse(self.checks('description', '连续接打', 'Play for position.'))

    def checks(self, field, original, candidate):
        return {(level, code) for level, code, _, _ in inspect_field(field, original, candidate)}

    def test_title_wrong_shot_ball_or_pocket(self):
        src = "第一杆：8 号球 · 左下角袋"
        path = "tutorial/manual01/drill_c010_s01/title"
        self.assertFalse(self.checks(path, src, "Shot 1 · 8 ball to the bottom-left corner"))
        self.assertEqual(self.checks(path, src, "第 2 桿 · 1 號球進左上角袋"),
                         {("blocked", "pocket"), ("blocked", "shot-order"), ("blocked", "target-ball")})
        self.assertEqual(self.checks(path, src, "Shot 1 · 8 ball to the corner"), {("review", "pocket")})

    def test_short_names_are_still_balls(self):
        for text, numbers in [
            ("第四杆：用1号传进11号", [1, 11]),
            ("第 4 桿 · 用 1 號球撞進 11 號球", [1, 11]),
            ("Shot 4 · Play the 1–11 combination into the corner", [1, 11]),
            ("Shot 9 · 15 to the left side pocket, cue ball to the 9", [15, 9]),
            ("Shot 5 · 8 ball to the bottom right corner · Target 5", [8, 5]),
            ("Shot 7 · Kiss the 9 off the 1 into the bottom left corner", [9, 1]),
            ("Shot 8 · Use the 1 to knock the 8 away from the pocket", [1, 8]),
            ("Shot 5 · Hit the 8 ball off the 2", [8, 2]),
            ("Shot 10 · Try the 2-rail route at 1–2 m/s and 30°", []),
            ("第 12 桿 · 2 庫，低 33%，2.2 m/s", []),
        ]:
            with self.subTest(text=text):
                self.assertEqual(ball_numbers(text), numbers)

    def test_shorthand_mismatch_and_swapped_contacts(self):
        key = 'tutorial/manual01/drill_c060_s04/title'
        for title in ['Shot 4 · Play the 11–1 combination', 'Shot 4 · Play the 1–12 combination']:
            self.assertIn(('review', 'target-ball'), self.checks(key, '第四杆：用1号传进11号', title))
        self.assertIn(('blocked', 'target-ball'), self.checks(key, '第四杆：打1号', 'Shot 4 · Thin the 8 and separate the balls'))

    def test_caption_preserves_angle_and_unit(self):
        path = "tutorial/manual01/drill_c010_s03/caption"
        for candidate in ["Shot 3 · 0.1%", "Shot 3 · 1°", "Shot 3", "Shot 3 · −0.1°"]:
            with self.subTest(candidate=candidate):
                self.assertIn(("blocked", "caption-angle"), self.checks(path, "第3杆：瞄准角约 0.1°", candidate))
        self.assertFalse(self.checks(path, "第3杆：瞄准角约 0.1°", "Shot 3 · 0.10 degrees"))

    def test_cue_ball_secondary_path_needs_semantics(self):
        body = "目标球进右下角袋，母球还要留台。"
        target = "Pocket the 8 ball in the bottom right corner. Avoid scratching in the bottom left corner."
        self.assertEqual(self.checks("tutorial/a/b_s06/content", body, target), {("review", "pocket")})
        self.assertEqual(self.checks("standardCriteria", "用右塞打 3 局", "Use left sidespin for 3 shots."),
                         {("review", "spin-side"), ("review", "quantity-or-unit")})
        self.assertFalse(self.checks("standardCriteria", "低杆右塞 2.2 米/秒", "Low right at 2.2 m/s"))
        self.assertFalse(self.checks("standardCriteria", "7 个位置", "7 cue ball positions"))
        self.assertEqual(self.checks("standardCriteria", "7 个位置", "8 cue ball positions"),
                         {("review", "quantity-or-unit")})
        self.assertEqual(self.checks("description", "打点 20%", "Strike 20 cm below center."),
                         {("review", "quantity-or-unit")})


if __name__ == "__main__":
    unittest.main()
