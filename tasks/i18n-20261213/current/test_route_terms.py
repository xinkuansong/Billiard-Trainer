import unittest
from route_terms import catalog, classify, check_theory, check_open_table


class RouteTermsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.values = catalog()

    def change(self, key, text, locale=2):
        row = list(self.values[key])
        row[locale] = text
        return {**self.values, key: tuple(row)}

    def test_source_and_distinct_meanings(self):
        groups = classify(self.values)
        self.assertGreater(check_theory(self.values), 0)
        self.assertEqual(groups['flowBlockedNote'], '视线')
        self.assertEqual(groups['practiceHomeIntro'], '难度星级')
        self.assertEqual(groups['sceneAppearance'], 'T03')
        self.assertEqual(groups['theoryT10RightHide'], 'R04')
        self.assertEqual(groups['markerKick'], 'R02')

    def test_offer_keeps_cushions_separate_from_sights_and_names_the_correct_ball(self):
        groups = classify(self.values)
        self.assertEqual(groups["offerBank"], "R01")
        self.assertEqual(groups["offerDiamondDetail"], "R02+T03")
        for key, bad, language in [("offerLessons", "共 {count} 堂課，從遠檯切球到多顆星走位", 1),
                                   ("offerSpin", "加塞碰顆星圖譜", 1),
                                   ("offerBankDetail", "The cue ball rebounds into the pocket.", 2),
                                   ("offerDiamondDetail", "觀察目標球碰庫入袋的路線。", 1)]:
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, key):
                classify(self.change(key, bad, language))

    def test_kick_is_not_the_only_way_out(self):
        for key in ['theoryT10Opponent', 'theoryT10MissA', 'theoryT10PriorityBody', 'theoryT10RightHide']:
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'general escape'):
                classify(self.change(key, 'Consider kicks.'))

    def test_same_paragraph_needs_both_meanings(self):
        key = 'theoryT10RailBody'
        for text in ['Check the escapes.', 'Play a one-rail kick.', 'Check escapes, including a two-rail kick.']:
            with self.subTest(text=text), self.assertRaises(ValueError):
                classify(self.change(key, text))

    def test_cushion_not_marking(self):
        with self.assertRaisesRegex(ValueError, 'table marking'):
            classify(self.change('styleShowSights', '顯示顆星', 1))

    def test_shot_roles_and_foul_order_survive_short_labels(self):
        self.assertEqual(classify(self.values)["kickDirect"], "R02")
        for key, other in [("sceneKick", "sceneBank"), ("markerBank", "markerKick"),
                           ("proBenefitDiamondTool", "proBenefitBankTool"),
                           ("kickNoRail", "kickDirect"), ("kickPairTask", "kickSingleTask")]:
            for lang in (1, 2):
                with self.subTest(key=key, lang=lang), self.assertRaisesRegex(ValueError, key):
                    classify(self.change(key, self.values[other][lang], lang))
        key = "solverKickAbout"
        wrong = self.values[key][2].replace("the cue ball rebounds", "the object ball rebounds")
        with self.assertRaisesRegex(ValueError, key):
            classify(self.change(key, wrong))

    def test_no_solution_advice_matches_the_shot_and_filter(self):
        # A kick has no target pocket. Removing a rail filter and changing
        # the target pocket are different remedies even within bank shots.
        for key, other in [("solverBankNoCount", "solverKickNoCount"),
                           ("solverKickNoCount", "solverBankNoCount"),
                           ("solverBankNoPocket", "solverBankNoCount"),
                           ("solverKickNoRoute", "solverKickNoCount")]:
            for lang in (0, 1, 2):
                with self.subTest(key=key, lang=lang), self.assertRaisesRegex(ValueError, key):
                    classify(self.change(key, self.values[other][lang], lang))

    def test_new_context_and_editorial_drift(self):
        with self.assertRaisesRegex(ValueError, 'unclassified'):
            classify({**self.values, 'unclassified': ('解球', '解球', 'Escape')})
        with self.assertRaisesRegex(ValueError, 'theoryT10PracticeNote'):
            check_theory(self.change('theoryT10PracticeNote', 'Stale'))

    def test_rule_term_is_not_a_layout_description(self):
        self.assertEqual(check_open_table(self.values), 11)
        for key, text in [('theoryT10Opponent', 'On an open table, use the rails.'),
                          ('dailyRuleOpen', 'The balls are spread out')]:
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'group assignment'):
                check_open_table(self.change(key, text))
