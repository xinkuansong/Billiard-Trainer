import unittest
from rule_reader import terms, verify_label, passed


class RuleReaderTests(unittest.TestCase):
    def test_single_matching_ruling(self):
        values = terms('en')
        expected = 'Foul (Scratch). Visit over · Ball in hand'
        line = f"StaticText, identifier: 'dailyClearance.notice', label: '{expected}'"
        self.assertEqual(verify_label(line, values), expected)
        for bad in ['', line + "\nImage, identifier: 'dailyClearance.notice', label: '错误'",
                    line.replace('Scratch', 'The cue ball left the table'), line + '\n' + line,
                    line.replace('StaticText', 'Image'), line.replace('Ball in hand', 'Ball in…')]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                verify_label(bad, values)
        with self.assertRaises(ValueError):
            verify_label(line, terms('zh-Hant'))

    def test_distinguish_actual_shot_from_placement_and_required_first_contact(self):
        for code in ('en', 'zh-Hant'):
            values = terms(code)
            self.assertNotEqual(values['dailyRuleHand'], values['dailyRuleHeadHand'])
            self.assertNotEqual(values['multiScratch'], values['dailyRuleCueOff'])
            self.assertEqual(values['dailyRuleShouldHit'].format(ball=3).count('3'), 1)

    def test_check_only_exact_daily_method(self):
        case = 'CueLanguageUITests/testDailyRulesTraditional'
        good = dict(nodeType='Test Case', nodeIdentifier=case+'()', result='Passed')
        other = dict(good, nodeIdentifier='CueLanguageUITests/testKickLanguagesKeepCueBallSequence()', result='Failed')
        self.assertTrue(passed([dict(nodeType='Test Suite', children=[good, other])], case))
        for rows in [[], [other], [good, good], [dict(good, result='Failed')], [dict(good, result='Skipped')]]:
            self.assertFalse(passed(rows, case))
