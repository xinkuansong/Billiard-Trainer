import unittest

from check_guide_speeds import expected_tip, paired, validate


class GuideSpeedTests(unittest.TestCase):
    def test_comparison_is_directional(self):
        note = "Medium-soft reads “Medium · 2.4 m/s” and Medium-hard reads “Firm · 4.4 m/s”."
        self.assertTrue(paired(note, "en", "Medium-soft", "Medium · 2.4 m/s"))
        self.assertFalse(paired(note, "en", "Medium-hard", "Medium · 2.4 m/s"))
        self.assertFalse(paired(note, "en", "Medium-soft", "Firm · 4.4 m/s"))
        self.assertFalse(paired(note, "en", "Medium-soft", "Firm · 2.4 m/s"))

    def test_traditional_reference_must_be_present(self):
        note = "「中輕」顯示為「中 · 2.4 m/s」，「中重」顯示為「中大 · 4.4 m/s」。"
        self.assertTrue(paired(note, "zh-Hant", "中輕", "中 · 2.4 m/s"))
        self.assertFalse(paired(note, "zh-Hant", "中轻", "中 · 2.4 m/s"))
        self.assertFalse(paired(note, "zh-Hant", "中輕", "中大 · 4.4 m/s"))

    def test_tip_sign_and_rounding(self):
        self.assertEqual(expected_tip(dict(spinY=-0.2125, spinX=0.25), "en"), "Low 43% · Left 50%")
        self.assertEqual(expected_tip(dict(spinY=0.225, spinX=-0.25), "zh-Hant"), "高45% · 右50%")
        self.assertEqual(expected_tip(dict(spinY=0.001, spinX=0), "zh-Hans"), "中心球")

    def test_rounded_value_does_not_change_band(self):
        shot = {"shot": dict(spinY=0, spinX=0, velocity=2.18)}
        row = ["en", "guide", "shot", "Center", "Medium · 2.2 m/s"]
        with self.assertRaisesRegex(ValueError, "expected Center, Soft"):
            validate([row], shot)

    def test_duplicate_does_not_count_as_missing_translation(self):
        shot = {"shot": dict(spinY=0, spinX=0, velocity=2.2)}
        row = ["en", "guide", "shot", "Center", "Medium · 2.2 m/s"]
        with self.assertRaisesRegex(ValueError, "duplicate"):
            validate([row, row], shot)
        with self.assertRaisesRegex(ValueError, "missing 17 readings"):
            validate([row], shot)
