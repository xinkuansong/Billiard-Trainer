import unittest

from lesson_doses import compare, inventory, projection


class LessonDoseTests(unittest.TestCase):
    def test_reference_order_and_units(self):
        rows, floors = inventory()
        self.assertEqual(len(rows), 365)
        self.assertIn(["plan_beginner.stage03.lesson01", "focused", "drill_c010", "-/7/15"], rows)
        self.assertTrue(floors)
        for sample in [rows[1:], rows + [rows[0]], rows[::-1], [rows[0][:3] + ["-/1/1"]] + rows[1:]]:
            with self.assertRaises(ValueError):
                compare(rows, sample)

    def test_distinguish_repetition_and_sequence(self):
        sets = dict(perFormation=[dict(token=token, mode=mode, defaultRounds=8, ballsPerRound=15)
                                  for token, mode in [("a", "repetition"), ("b", "sequence")]])
        refs = [dict(token=t, rounds=4, ballsPerRound=5) for t in "ba"]
        self.assertEqual(projection(sets, dict(formations=refs, decay=True)),
                         (["a/8/5", "b/4/15"], [["a", 4, 8, 5]]))
        for entries in [refs[:1], refs + [refs[1]], [refs[0], dict(token="x", rounds=3)]]:
            with self.assertRaises(ValueError):
                projection(sets, dict(formations=entries))
