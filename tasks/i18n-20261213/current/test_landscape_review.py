"""Only the diagram rotates. Do not rotate directions in a player's stroke."""
import unittest
from landscape_review import LANGS, digest, review, render, validate, HERE


def criterion(number, before, after):
    return dict(drill="drill_c" + number, path="standardCriteria", portrait=before, landscape=after)


def original(field):
    return {lang: validate(field["drill"], lang, (HERE/"drafts"/lang/(field["drill"]+".json")).read_bytes())
            [field["path"]] for lang in LANGS}


class LandscapeTests(unittest.TestCase):
    def test_two_corners_do_not_cascade(self):
        field = criterion("072", "右下角袋 左下角袋", "左下角袋 左上角袋")
        texts = original(field)
        self.assertIn("bottom left corner pocket and the 2 ball in the top left corner pocket",
                      render(field, "en", texts["en"]))
        self.assertIn("左下角袋，2 號球打進左上角袋", render(field, "zh-Hant", texts["zh-Hant"]))

    def test_two_layouts_keep_sidespin(self):
        field = criterion("076", "左侧中袋 左下角袋", "上中袋 左上角袋")
        texts = original(field)
        en = render(field, "en", texts["en"])
        self.assertIn("top side pocket", en)
        self.assertIn("top left corner pocket", en)
        self.assertEqual(en.splitlines()[2], texts["en"].splitlines()[2])
        self.assertEqual(render(field, "zh-Hant", texts["zh-Hant"]).count("左塞、右塞"), 2)

    def test_axis_changes_without_swapping_spin(self):
        field = criterion("018", "右下角袋", "左下角袋")
        texts = original(field)
        en = render(field, "en", texts["en"])
        self.assertIn("compare left and right sidespin", en)
        self.assertIn("higher up the diagram", en)
        self.assertIn("左塞和右塞的母球停點在上下方向上", render(field, "zh-Hant", texts["zh-Hant"]))

    def test_repeated_location_preserves_both_doses(self):
        field = criterion("053", "右侧中袋 右侧中袋", "下中袋 下中袋")
        texts = original(field)
        en = render(field, "en", texts["en"])
        self.assertEqual(en.count("bottom side pocket"), 2)
        self.assertEqual(en.replace("bottom side pocket", "right side pocket"), texts["en"])
        with self.assertRaisesRegex(ValueError, "count"):
            render(field, "en", texts["en"].splitlines()[0])

    def test_expired_mapping_and_duplicate_rejected(self):
        field = criterion("009", "右下角袋", "左下角袋")
        approvals = {"drill_c009/standardCriteria": digest(field, original(field))}
        result, = review([field], approvals)
        self.assertIn("bottom left corner 3 times", result["texts"]["en"]["landscape"])
        with self.assertRaisesRegex(ValueError, "expired"):
            review([dict(field, landscape="左上角袋")], approvals)
        with self.assertRaisesRegex(ValueError, "duplicate"):
            review([field, field], approvals)
        with self.assertRaisesRegex(ValueError, "missing"):
            review([], approvals)

    def test_pocket_match_does_not_authorize_an_unreviewed_axis(self):
        field = criterion("052", "右下角袋 向上", "左下角袋 向右")
        with self.assertRaisesRegex(ValueError, "non-pocket"):
            render(field, "en", "bottom right corner pocket, then up")

    def test_rail_and_pocket_are_both_rotated(self):
        field = dict(drill="drill_c024", path="coaching/0a9d57e56ed948f9/text",
                     portrait="右侧中袋 向下", landscape="下中袋 向左")
        texts = original(field)
        en = render(field, "en", texts["en"])
        self.assertIn("bottom side pocket", en)
        self.assertIn("short rail on the left", en)
        self.assertIn("左側短庫", render(field, "zh-Hant", texts["zh-Hant"]))

    def test_target_row_and_rail_rotate_without_changing_spin(self):
        field = dict(drill="drill_c083", path="description",
                     portrait="右下角袋 下短库 横排 左侧 右侧", landscape="左下角袋 左短库 纵排 上侧 下侧")
        texts = original(field)
        en = render(field, "en", texts["en"])
        self.assertIn("bottom left corner", en)
        self.assertIn("left short rail", en)
        self.assertIn("vertical column", en)
        self.assertIn("top or bottom", en)
        zh = render(field, "zh-Hant", texts["zh-Hant"])
        self.assertIn("上側還是下側", zh)
        self.assertIn("左右塞", zh)
        with self.assertRaisesRegex(ValueError, "direction count"):
            render(field, "en", texts["en"].replace("horizontal row", "line"))

    def test_side_and_corner_keep_distinct_destinations(self):
        field = criterion("037", "右侧中袋 左下角袋", "下中袋 左上角袋")
        texts = original(field)
        en = render(field, "en", texts["en"])
        self.assertIn("bottom side pocket", en)
        self.assertIn("top left corner", en)
        zh = render(field, "zh-Hant", texts["zh-Hant"])
        self.assertIn("下中袋", zh)
        self.assertIn("左上角袋", zh)
