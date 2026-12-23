import unittest
from check_aim_terms import RULE, check_rule, probe, verify


class AimRuleTests(unittest.TestCase):
    def test_current_rule(self):
        check_rule(RULE.read_text())

    def test_swapped_thickness(self):
        text = RULE.read_text()
        old = '| 48.6° | 1.50 | 75% | 25% | 1/4 球 |'
        self.assertIn(old, text)
        with self.assertRaisesRegex(ValueError, 'D1'):
            check_rule(text.replace(old, old.replace('1/4', '3/4')))


class RuntimeTermsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.result = probe()

    def test_actual_tables(self):
        verify(self.result)

    def test_swaps_cannot_pass_even_when_half_is_correct(self):
        for i, row in enumerate(self.result['languages']):
            for field, left, right in [('theory',1,4), ('compact',1,3), ('spoken',1,3), ('points',0,1)]:
                with self.subTest(code=row['code'], field=field):
                    values = row[field].copy()
                    values[left], values[right] = values[right], values[left]
                    rows = self.result['languages'].copy()
                    rows[i] = dict(row, **{field:values})
                    with self.assertRaisesRegex(ValueError, field):
                        verify(dict(self.result, languages=rows))
