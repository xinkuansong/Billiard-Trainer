import unittest

from check_video_strips import inspect_rows


class VideoStripTests(unittest.TestCase):
    def setUp(self):
        self.progress = bytes([220]) + bytes(402 * 25 - 1)
        self.blank = bytes(402 * 45)
        self.visible = self.blank[1:] + bytes([160])
        self.frames = [self.progress + self.blank] * 18 + [self.progress + self.visible] * 22

    def test_each_frame_and_reveal_boundary(self):
        result = inspect_rows(b"".join(self.frames), 40, 12)
        self.assertEqual(result, dict(frames=40, progress=40, observe=18, parameters=22))

    def test_rejects_early_late_lost_progress_lost_parameters_or_truncation(self):
        for i, row in [(17, self.progress + self.visible), (18, self.progress + self.blank),
                       (24, bytes(len(self.progress)) + self.visible), (39, self.progress + self.blank),
                       (39, self.progress)]:
            with self.subTest(index=i), self.assertRaises(ValueError):
                sample = self.frames.copy()
                sample[i] = row
                inspect_rows(b"".join(sample), 40, 12)
