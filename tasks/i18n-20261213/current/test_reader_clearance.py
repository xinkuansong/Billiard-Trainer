import unittest

from reader_clearance import analyze


class ReaderClearanceTests(unittest.TestCase):
    def setUp(self):
        self.lines = [
            'Window (Main), {{0.0, 0.0}, {402.0, 874.0}}',
            "Button, {{16.0, 428.0}, {44.0, 44.0}}, identifier: 'training.tutorial.close'",
            "Button, {{350.0, 750.0}, {44.0, 44.0}}, identifier: 'tutorialScrollTopButton'",
            "Button, {{350.0, 802.0}, {44.0, 44.0}}, identifier: 'tutorialScrollBottomButton'",
            "StaticText, {{32.0, 480.0}, {312.0, 24.0}}, identifier: 'tutorialSection_技术原理'",
            "StaticText, {{32.0, 705.0}, {312.5, 70.0}}, identifier: 'tutorialSection_技术原理'",
        ]

    def test_measures_actual_side_gap(self):
        sample = analyze(self.lines, True)
        self.assertEqual(sample["minSideGap"], 5.5)
        self.assertEqual(sample["textFrames"], 2)

    def test_scaled_controls_fail_even_when_not_overlapping(self):
        self.lines[2] = self.lines[2].replace("44.0", "42.25")
        with self.assertRaisesRegex(ValueError, "navigation"):
            analyze(self.lines, True)

    def test_missing_or_overlapping_paragraph_fails(self):
        with self.assertRaisesRegex(ValueError, "intro"):
            analyze(self.lines[:-1], True)
        self.lines[-1] = self.lines[-1].replace('312.5', '324.5')
        with self.assertRaisesRegex(ValueError, "covers text"):
            analyze(self.lines, False)
