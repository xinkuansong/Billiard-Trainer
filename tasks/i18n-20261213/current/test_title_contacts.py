import unittest
from title_contacts import source_numbers, verify_title


class ContactTests(unittest.TestCase):
    def shot(self, first, selected=''):
        return {'analysis': {'firstContact': {'ballKey': first} if first else None},
                'shot': {'targetKey': selected, 'freeAim': None if selected else {'x': 1, 'y': 0}}}

    def test_free_aim_is_not_no_contact(self):
        self.assertEqual(source_numbers('第一杆：8号球', self.shot('_8')), ([8], 'free-contact'))
        self.assertEqual(source_numbers('第一杆：母球 · 吃两库', self.shot(None)), ([], 'cue-only'))
        for title, step in [('第一杆：8号球', self.shot(None)), ('第一杆：母球', self.shot('_8')),
                            ('第一杆：8号球', self.shot('_1', '_8'))]:
            with self.assertRaisesRegex(ValueError, 'recorded first contact'):
                source_numbers(title, step)

    def test_intent_alone_does_not_override_first_contact(self):
        title = '第四杆：用1号传进11号'
        self.assertEqual(source_numbers(title, self.shot('_1', '_1')), ([1,11], 'selected'))
        with self.assertRaisesRegex(ValueError, 'selected target'):
            source_numbers(title, self.shot('_1', '_11'))

    def test_combination_and_ordinal_are_distinct(self):
        path = 'tutorial/manual01/drill_c060_s04/title'
        src = '第四杆：用1号传进11号'
        self.assertEqual(verify_title(path, src, [1,11], 'Shot 4 · Play the 1–11 combination'), {'review': 2})
        for s in ['Shot 1 · Play the 1–11 combination', 'Shot 4 · Play the 11–1 combination',
                  'Shot 4 · Play the 1–12 combination', 'Shot 4 · Play the 1']:
            with self.subTest(title=s), self.assertRaises(ValueError):
                verify_title(path, src, [1,11], s)
