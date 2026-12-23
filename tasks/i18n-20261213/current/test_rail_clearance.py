import unittest

from check_rail_clearance import distances


class RailClearanceTests(unittest.TestCase):
    sample = ('text (153.0, 101.5, 363.0, 18.0) scene (65.0, 61.0, 537.0, 297.0) probeBytes 3684\n'
              '_1 at 202.34439086914062,103.71784973144531 diameter 10.786026000976562 gap -5.393013000488281\n'
              'cueBall at 519.8121032714844,174.64544677734375 diameter 10.786041259765625 gap 49.88403095235441')
    boundary = ('text (10, 20, 80, 18) scene (0, 0, 539, 297) probeBytes 1234\n'
                '_1 at 18,12 diameter 10 gap 3\ncueBall at 96,46 diameter 10 gap 5')

    def test_original_small_screen_overlap_is_a_failure(self):
        with self.assertRaisesRegex(ValueError, '_1 has only -5.3930'):
            distances(self.sample)

    def test_portrait_pass_does_not_count_as_landscape(self):
        with self.assertRaisesRegex(ValueError, 'landscape'):
            distances(self.boundary.replace('539, 297', '234, 423'))

    def test_edge_and_corner_distances_use_the_ball_radius(self):
        self.assertEqual(distances(self.boundary), {'_1': 3, 'cueBall': 5})

    def test_two_ball_retry_requires_both_numbered_balls(self):
        first = self.boundary.replace('_1', '_4')
        both = first + '\n_8 at 100,24 diameter 10 gap 5'
        self.assertEqual(distances(both, identifier='twoBall.result'), {'_4': 3, 'cueBall': 5, '_8': 5})
        for bad in [first, both.replace('_8', '_7'), both.replace('100,24 diameter 10 gap 5',
                                                                  '93,24 diameter 10 gap -2')]:
            with self.assertRaises(ValueError):
                distances(bad, identifier='twoBall.result')
        with self.assertRaises(ValueError):
            distances(both, identifier='bank.question')

    def test_partial_duplicate_or_stale_observations_fail(self):
        for value in [self.boundary.split('\ncueBall')[0], self.boundary.replace('cueBall', '_1'),
                      self.boundary.replace('gap 3', 'gap 10'), self.boundary.replace('18,12', '18,nan')]:
            with self.assertRaises(ValueError):
                distances(value)

    def test_tree_must_show_the_same_notice_and_stage(self):
        tree = ("StaticText, {{10.0, 20.0}, {80.0, 18.0}}, identifier: 'bank.question'\n"
                "Other, {{0.0, 0.0}, {539.0, 297.0}}, identifier: 'table.scene'")
        self.assertEqual(distances(self.boundary, tree=tree, identifier="bank.question")['_1'], 3)
        for changed in [tree.replace("question", "questionInfo"), tree.replace("10.0", "10.5"),
                        tree.replace("539.0", "234.0"), tree + "\n" + tree, ""]:
            with self.assertRaises(ValueError):
                distances(self.boundary, tree=changed, identifier="bank.question")

    def test_empty_measurement_is_not_evidence(self):
        with self.assertRaises(ValueError):
            distances("")

    def test_offscreen_score_fails_even_when_its_label_clears_every_ball(self):
        capture = ("text (405.5, 114.5, 138.0, 18.0) scene (65.0, 61.0, 537.0, 297.0) probeBytes 3942\n"
                   "_4 at 394,132 diameter 10 gap 6.5\n"
                   "_8 at 241,147 diameter 10 gap 160.13782122820925\n"
                   "cueBall at 536,187 diameter 10 gap 49.5")
        tree = ("Other, {{65.0, 61.0}, {537.0, 297.0}}, identifier: 'table.scene'\n"
                "ScrollView, {{404.0, 101.5}, {139.5, 44.0}}, identifier: 'teaching.informationViewport'\n"
                "Button, {{405.5, 114.5}, {138.0, 18.0}}, identifier: 'twoBall.result'")
        self.assertEqual(distances(capture, tree=tree, identifier='twoBall.result')['_4'], 6.5)
        for bad in (tree.replace('404.0', '264.0'), tree.replace('44.0', '43.5'),
                    tree.replace('404.0', '401.0').replace('139.5', '142.5')):
            with self.assertRaisesRegex(ValueError, "viewport"):
                distances(capture, tree=bad, identifier='twoBall.result')
