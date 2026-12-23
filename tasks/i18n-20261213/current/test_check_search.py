import copy
import unittest
from check_search import COLUMNS, verify, verify_region


class SearchAuditTests(unittest.TestCase):
    def setUp(self):
        self.queries = {('drill_c009', 'zh-Hant'): '底袋直線出桿', ('drill_c010', 'en'): 'Stop Shots',
                        ('drill_c065', 'en'): 'Solo Chinese 8-Ball · Ghost Game',
                        ('drill_c065', 'legacy'): 'Ghost Game Solo Practice'}
        self.rows = [dict(id=k, kind=lang, query=q, **{c: [k] for c in COLUMNS})
                     for (k, lang), q in self.queries.items()]
        for col in COLUMNS:
            if col.startswith(('references', 'addHant')):
                for i in (1, 2):
                    self.rows[i][col] = []

    def test_partial_title_and_multiple_matches_are_distinct(self):
        self.rows[0]['proposedPicker'].insert(0, 'drill_c065')
        verify(self.rows, self.queries)

    def test_region_requires_actual_locale_and_the_same_hits_in_both_views(self):
        self.assertEqual(verify_region('tr_TR', {'tr_TR': self.rows}, self.queries), self.rows)
        with self.assertRaisesRegex(ValueError, 'wrong process locale'):
            verify_region('tr_TR', {'en_US': self.rows}, self.queries)
        self.rows[0]['proposedPicker'].append('drill_c065')
        with self.assertRaisesRegex(ValueError, 'consumer mismatch'):
            verify_region('tr_TR', {'tr_TR': self.rows}, self.queries)

    def test_missing_owner_is_not_a_hit(self):
        for i in range(4):
            for c in COLUMNS:
                if i in (1, 2) and c.startswith(('references', 'addHant')):
                    continue
                rows = copy.deepcopy(self.rows)
                rows[i][c] = ['drill_c009' if i else 'drill_c010']
                with self.subTest(row=i, consumer=c), self.assertRaises(ValueError):
                    verify(rows, self.queries)

    def test_full_enrollment_requires_both_live_consumers_even_for_non_pilot(self):
        for col in ('activeLibrary', 'activePicker'):
            rows = copy.deepcopy(self.rows)
            rows[2][col] = []
            with self.subTest(col=col), self.assertRaisesRegex(ValueError, 'owner missing'):
                verify(rows, self.queries)

    def test_consumers_agreeing_on_spurious_live_match_is_not_enough(self):
        for col in ('activeLibrary', 'activePicker'):
            self.rows[2][col].append('drill_c010')
        with self.assertRaisesRegex(ValueError, 'enrolled results differ'):
            verify_region('en_US', {'en_US': self.rows}, self.queries)

    def test_both_indexes_and_consumers_must_match_titles_independently(self):
        for col in COLUMNS:
            self.rows[1][col].append('drill_c065')
        with self.assertRaisesRegex(ValueError, 'unexpected title matches'):
            verify_region('en_US', {'en_US': self.rows}, self.queries)
        self.queries['drill_c065', 'legacy'] = self.rows[3]['query'] = 'Long STOP SHOTS'
        verify_region('en_US', {'en_US': self.rows}, self.queries)
        for col in COLUMNS:
            self.rows[1][col].remove('drill_c065')
        with self.assertRaisesRegex(ValueError, 'unexpected title matches'):
            verify_region('en_US', {'en_US': self.rows}, self.queries)

    def test_partial_rollout_preserves_secondary_matches(self):
        for prefix in ('addEnglish', 'addHant'):
            rows = copy.deepcopy(self.rows)
            for col in COLUMNS:
                if not col.startswith(prefix):
                    rows[0][col].append('drill_c065')
            with self.subTest(prefix=prefix), self.assertRaisesRegex(ValueError, 'alias regression'):
                verify(rows, self.queries)

    def test_partial_rollout_must_not_invent_unrelated_hits(self):
        self.rows[2]['addHantPicker'].append('drill_c010')
        with self.assertRaisesRegex(ValueError, 'alias regression'):
            verify(self.rows, self.queries)

    def test_partial_output_must_be_present(self):
        del self.rows[2]['addHantLibrary']
        with self.assertRaisesRegex(ValueError, 'invalid result set'):
            verify(self.rows, self.queries)

    def test_malformed_evidence(self):
        for bad in [self.rows[:-1], self.rows + self.rows[:1], self.rows[1:] + self.rows[1:2]]:
            with self.assertRaises(ValueError):
                verify(bad, self.queries)
        for values in [['unknown'], ['drill_c065'] * 2, ['drill_c009']]:
            self.rows[2]['activePicker'] = values
            with self.assertRaises(ValueError):
                verify(self.rows, self.queries)

    def test_same_full_title_on_two_ids(self):
        self.queries['drill_c065', 'en'] = 'STOP SHOTS'
        with self.assertRaisesRegex(ValueError, 'conflicting complete title'):
            verify(self.rows, self.queries)
