import unittest
from check_quiz_links import measure


def tree(x=20, y=240, title="Angle practice", height=44, both=True):
    main = f"""Window (Main), 0x01, {{{{0.0, 0.0}}, {{375.0, 667.0}}}}
    Button, 0x02, {{{{{x}, {y}}}, {{132, {height}}}}}, identifier: 'geometric.anglePractice', label: '{title}'"""
    if both:
        main += "\nButton, 0x03, {{20, 188}, {155, 44}}, identifier: 'geometric.reviewAiming', label: 'How aiming works'"
    return main


class QuizLinkTests(unittest.TestCase):
    def test_both_layouts(self):
        self.assertEqual(measure(tree(), "en", True)["axis"], "vertical")
        self.assertEqual(measure(tree(x=190, y=188), "en", True)["axis"], "horizontal")

    def test_two_chinese_labels_are_distinct(self):
        measure(tree(title="角度練習", both=False), "zh-Hant")
        with self.assertRaises(ValueError):
            measure(tree(title="角度练习", both=False), "zh-Hant")

    def test_control_must_be_present_once_inside_window(self):
        for sample in (tree(y=231), tree(y=640), tree(height=43.9), tree(title="角度练习"),
                       tree(both=False), tree() + "\n" + tree()):
            with self.subTest(tree=sample), self.assertRaises(ValueError):
                measure(sample, "en", True)
        with self.assertRaises(ValueError):
            measure(tree(), "en", False)
