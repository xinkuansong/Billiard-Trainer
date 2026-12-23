import unittest
from collections import Counter

from body_contacts import check, classify, collect, numbers, scan


class BodyContactsTests(unittest.TestCase):
    def test_numbered_balls_keep_the_order_in_lists(self):
        self.assertEqual(numbers('第 4 桿，撞進 11 號。對手還有 9、10 號球。'), (11, 9, 10))
        self.assertEqual(numbers('Send your 1 into the 11. They have the 9 and 10.'), (1, 11, 9, 10))
        self.assertEqual(numbers('Hit the hanging 1, then your opponent’s 8.'), (1, 8))
        self.assertEqual(numbers('Ball 2, the 9-ball and the 3.'), (2, 9, 3))
        self.assertEqual(numbers('用 1 号传进 11 号。'), (1, 11))

    def test_other_measurements_and_previous_shot_are_not_ball_numbers(self):
        for text in ['Shots 2 and 3, shot 7, layout 1. The 2 rails, the 3 balls.',
                     '球形 2，第 3 桿，1 公尺，1.6 米，2.2 m/s，30°，33%。']:
            self.assertEqual(scan(text), ([], []))
        self.assertEqual(scan('Use #13.')[1], ['13'])
        self.assertEqual(classify((11,), (16,), [11]), 'invalid')

    def test_mentions_do_not_determine_first_contact(self):
        self.assertEqual(classify((1, 2), (2,), [1]), 'title-context')
        self.assertEqual(classify((1, 2), (1, 3), [1]), 'check-context')
        self.assertEqual(classify((1, 8), (8, 1), [8, 1]), 'reordered')
        self.assertEqual(classify((2,), (2, 2), [1]), 'repeated')

    def test_frozen_body_numbers(self):
        rows = list(collect())
        self.assertEqual(Counter((r['language'], r['path'].endswith('/content')) for r in rows),
                         {(lang, section): (586 if section else 34)
                          for lang in ('en', 'zh-Hant') for section in (True, False)})
        self.assertFalse([r['path'] for r in rows if r['other'] or r['result'] == 'invalid'])
        self.assertEqual(check(rows), [])
        path = 'tutorial/manual01/drill_c079_s01/content'
        row = next(r for r in rows if r['path'] == path and r['language'] == 'en')
        self.assertEqual((row['first'], row['following']), ('_1', '_2'))
        self.assertEqual(row['target'], (2, 2, 3))
        # Same set of ball IDs, wrong order for the leave.
        row['target'] = numbers(row['candidate'].replace('2 ball', '3 ball', 1))
        self.assertEqual(check(rows), [path])
