import unittest
from check_rail_pixels import verify_core


class RailPixelTests(unittest.TestCase):
    def test_expected_ball_at_both_native_scales(self):
        for scale in [2, 3]:
            points = [(i, j) for i in range(15 * scale, 25 * scale) for j in range(5 * scale, 15 * scale)]
            self.assertGreater(verify_core(points, (20, 10), 5, scale), 0.9)
            with self.assertRaisesRegex(ValueError, 'absent'):
                verify_core(points, (10, 20), 5, scale)

    def test_repeated_single_dot_or_wrong_scale_cannot_count(self):
        for scale in [1, 2, 3, 4]:
            with self.assertRaises(ValueError):
                verify_core([(20 * scale, 10 * scale)] * 200, (20, 10), 5, scale)
