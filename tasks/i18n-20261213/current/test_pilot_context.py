import unittest
from pilot_context import check_instruction, first_side, registered, PILOT, DRILL
from hashlib import sha256
import json


class PilotContextTests(unittest.TestCase):
    def test_comparison_after_instruction(self):
        for left, right in [('left sidespin', 'right sidespin'), ('左塞', '右塞')]:
            self.assertEqual(first_side(f'{right}, {left}'), 'right')
            self.assertEqual(first_side(f'{left}, {right}'), 'left')
        self.assertIsNone(first_side('Come off the right rail toward the left side pocket.'))

    def test_wrong_tip_despite_mentioning_both_sides(self):
        title = 'Shot 6 · 8 ball to the left side pocket'
        check_instruction(title, 'Play with right sidespin after left sidespin.', '左中袋', 'right')
        with self.assertRaisesRegex(ValueError, 'first stroke'):
            check_instruction(title, 'Use left sidespin, then right sidespin.', '左中袋', 'right')

    def test_title_not_inferred_from_cue_ball_path(self):
        for title in ['第 1 桿 · 1 號球進左側中袋', '第 1 桿 · 8 號球進左下角袋', '第 1 桿 · 8 號球']:
            with self.subTest(title=title), self.assertRaisesRegex(ValueError, 'target'):
                check_instruction(title, '左塞，母球回到左側中袋附近', '左中袋', 'left')

    def test_reject_review_of_another_version(self):
        hashes = {}
        for file in PILOT.glob('Cue*.json'):
            raw = file.read_bytes()
            packet = json.loads(raw)
            if 'language' in packet:
                hashes[packet['language'] + '/' + packet['id']] = sha256(raw).hexdigest()
        report = {'candidateSHA256': hashes}
        self.assertEqual(len(registered(report)), 172)
        hashes['en/' + DRILL] = 'x' * 64
        with self.assertRaisesRegex(ValueError, 'draft does not match'):
            registered(report)
