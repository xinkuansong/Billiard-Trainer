import unittest

from check_theory_steps import locate


class StepVisibilityTests(unittest.TestCase):
    def frame(self, x=20, y=64, width=250, height=80):
        return [
            "Window (Main), 0x1, {{0.0, 0.0}, {375.0, 667.0}}",
            "NavigationBar, 0x2, {{0.0, 20.0}, {375.0, 44.0}}",
            "StaticText, 0x3, {{%s, %s}, {%s, %s}}, label: 'Find the key ball'" % (x, y, width, height),
        ]

    def test_requires_complete_text_and_unique_box(self):
        lines = self.frame()
        self.assertEqual(locate(lines, "Find the key ball"), (20, 64, 270, 144))
        with self.assertRaises(ValueError):
            locate(lines, "Find the key")
        with self.assertRaises(ValueError):
            locate(lines + lines[-1:], "Find the key ball")

    def test_clipped_or_empty_even_when_text_is_present(self):
        for kwargs in (dict(y=63.5), dict(y=588), dict(width=356), dict(x=-1),
                       dict(width=0), dict(height=0)):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                locate(self.frame(**kwargs), "Find the key ball")
