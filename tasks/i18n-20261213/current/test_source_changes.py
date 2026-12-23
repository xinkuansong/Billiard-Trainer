"""Mutation checks against the v1 sources, never the user's saved data."""
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from content import fields
from source_changes import compare, catalog_changes, originals, ROOT, RESOURCES


class SourceChangeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.base = originals()

    def revise(self, key, mutate):
        obj = json.loads(self.base[key])
        mutate(obj)
        raw = json.dumps(obj).encode()
        with self.assertRaises(ValueError):
            fields(key, raw)
        return compare(self.base, {**self.base, key: raw})

    def test_only_changed_caption_and_linked_lesson(self):
        def mutate(obj):
            obj['tutorial']['sections'][2]['caption'] += '!'
        result = self.revise('drill_c010', mutate)
        self.assertFalse(result['unresolved'])
        change = result['changes']['drill_c010']
        self.assertEqual(change['text'], {'tutorial/manual01/drill_c010_s01/caption': 'changed'})
        self.assertEqual(change['figures'], ['drill_c010_s01'])
        self.assertEqual(change['lessons'], ['plan_beginner.stage03.lesson01'])
        self.assertFalse(change['referencingFields'])

    def test_review_projection_does_not_relax_admission(self):
        with self.assertRaisesRegex(ValueError, 'missing figure directory'):
            fields('drill_c010', self.base['drill_c010'], None)

    def test_name_change_keeps_old_title_references(self):
        result = self.revise('drill_c010', lambda obj: obj.update(nameZh='renamed'))
        change = result['changes']['drill_c010']
        self.assertIn('plan_beginner/plan_beginner.stage03.lesson01/title', change['referencingFields'])
        self.assertEqual(change['text'], {'nameZh': 'changed'})
        self.assertFalse(change['figures'])

    def test_item_label_is_identity_not_offset(self):
        def edit(obj):
            obj['tutorial']['sections'][2]['items'][0]['label'] = 'modified'
        value = self.revise('drill_c065', edit)['changes']['drill_c065']
        self.assertEqual(sorted(value['text'].values()), ['added', 'added', 'removed', 'removed'])
        self.assertEqual(value['order'], {'tutorial/rules/play/items': 'changed'})
        self.assertFalse(value['figures'])

    def test_swapped_formation_and_bad_id_require_remapping(self):
        for edit in [lambda d: d['tutorial']['formations'].reverse(), lambda d: d.update(id='drill_c010'),
                     lambda d: d['tutorial']['formations'][1]['sections'].pop(1)]:
            with self.subTest(edit=edit):
                result = self.revise('drill_c076', edit)
                self.assertIn('drill_c076', result['unresolved'])
                self.assertNotIn('text', result['changes']['drill_c076'])

    def test_lesson_dose_and_order_are_not_translation_fields(self):
        def dose(obj):
            obj['stages'][2]['lessons'][0]['phases'][1]['drills'][0]['dose']['formations'][0]['rounds'] += 1
        change = self.revise('plan_beginner', dose)['changes']['plan_beginner']
        self.assertFalse(change['text'])
        self.assertEqual(change['facts'], {'plan_beginner.stage03.lesson01/phases': 'changed'})
        self.assertEqual(change['lessons'], ['plan_beginner.stage03.lesson01'])
        change = self.revise('plan_beginner', lambda d: d['stages'].reverse())['changes']['plan_beginner']
        self.assertEqual(change['order'], {'stages': 'changed'})
        self.assertIn('plan_beginner.stage03.lesson01', change['lessons'])
        self.assertFalse(change['text'])

    def test_figure_bytes_and_board_change_without_text_edits(self):
        for filename in ('TutorialFigures/drill_c076_manual02_s01.heic',
                         'DrillBoards/drill_c076__manual02-example.json'):
            with self.subTest(filename=filename):
                result = compare(self.base, self.base, {filename: ['old', 'new']})
                self.assertFalse(result['unresolved'])
                change = result['changes']['drill_c076']
                self.assertNotIn('text', change)
                self.assertIn('drill_c076_manual02_s01', change['figures'])
                self.assertTrue(all('manual02' in name for name in change['figures']))
                self.assertEqual(len(change['figures']), 1 if filename.endswith('.heic') else 15)

    def test_missing_document_and_unmapped_asset_are_not_clean(self):
        candidate = self.base.copy()
        del candidate['drill_c010']
        result = compare(self.base, candidate, {'TutorialFigures/unknown.heic': [None, 'new']})
        self.assertEqual(len(result['unresolved']), 2)
        self.assertIn('plan_beginner.stage03.lesson01', result['changes']['drill_c010']['lessons'])

    def test_json_whitespace_does_not_reopen_prose(self):
        data = self.base.copy()
        data['drill_c010'] += b'\n'
        result = compare(self.base, data)['changes']['drill_c010']
        self.assertEqual(result['other'], 'serialization only')
        self.assertFalse(result['text'] or result['lessons'] or result['figures'])

    def test_different_source_identities_never_merge(self):
        for bad in (b'{"id":"drill_c010","id":"drill_c010"}', b'{', b'[]'):
            result = compare(self.base, {**self.base, 'drill_c010': bad})
            self.assertIn('drill_c010', result['unresolved'])

    def test_catalog_duplicate_and_stale_title(self):
        with TemporaryDirectory() as td:
            root = Path(td)
            for directory in ('Plans', 'Drills'):
                (root / directory).mkdir()
                path = Path(directory) / 'index.json'
                data = json.loads((ROOT / RESOURCES / path).read_bytes())
                if directory == 'Plans':
                    data['plans'][0]['nameZh'] = 'outdated'
                else:
                    ids = data['categories'][0]['drills']
                    ids.append(ids[0])
                (root / path).write_text(json.dumps(data))
            result = catalog_changes(root, self.base)
            self.assertEqual(result['Plans/index.json']['issues'][0]['mismatches'], {'nameZh': 'changed'})
            self.assertTrue(result['Drills/index.json']['issues'][0]['duplicate'])

    def test_catalog_requires_all_decoded_fields_even_with_unchanged_source(self):
        with TemporaryDirectory() as td:
            root = Path(td)
            for folder in ('Plans', 'Drills'):
                (root / folder).mkdir()
                path = Path(folder) / 'index.json'
                (root / path).write_bytes((ROOT / RESOURCES / path).read_bytes())
            self.assertEqual(catalog_changes(root, self.base), {})
            for folder, group, keys in [
                ('Plans', 'plans', ['id', 'nameZh', 'targetLevel', 'isPremium']),
                ('Drills', 'categories', ['category', 'drills']),
            ]:
                path = Path(folder) / 'index.json'
                raw = (root / path).read_bytes()
                for key in keys + ['version']:
                    with self.subTest(folder=folder, field=key):
                        data = json.loads(raw)
                        row = data if key == 'version' else data[group][0]
                        del row[key]
                        (root / path).write_text(json.dumps(data))
                        error = catalog_changes(root, self.base)[str(path)]['error']
                        self.assertIn('.' + key + ':', error)
                        if key == 'nameZh':
                            self.assertIn('plan_beginner', error)
                (root / path).write_bytes(raw)

    def test_catalog_does_not_coerce_arrays_or_flags(self):
        from source_changes import catalog_entries
        plans = json.loads((ROOT / RESOURCES / 'Plans/index.json').read_bytes())
        plans['plans'][0]['isPremium'] = 0
        with self.assertRaisesRegex(ValueError, 'isPremium'):
            list(catalog_entries('Plans', plans))
        for value in ('drill_c010', [True], [None]):
            catalog = dict(version=2, categories=[dict(category='fundamentals', drills=value)])
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, 'drills'):
                list(catalog_entries('Drills', catalog))

    def test_missing_stage_title_cannot_break_other_reports(self):
        result = self.revise('plan_beginner', lambda d: d['stages'][0].pop('title'))
        self.assertIn('missing stage title', result['unresolved']['plan_beginner'])
        self.assertIn('plan_beginner.stage01.lesson01', result['changes']['plan_beginner']['lessons'])

    def test_simultaneous_unmapped_nested_change_survives(self):
        def edit(obj):
            section = obj['tutorial']['sections'][2]
            section['caption'] += '!'
            section['newHint'] = 'second edit'
        result = self.revise('drill_c010', edit)['changes']['drill_c010']
        path = 'tutorial/manual01/drill_c010_s01/'
        self.assertEqual(result['facts'], {path + 'unmapped': 'added'})
        self.assertEqual(result['text'], {path + 'caption': 'changed'})
        self.assertEqual(result['figures'], ['drill_c010_s01'])

    def test_nonfinite_values_require_remapping(self):
        result = self.revise('drill_c010', lambda d: d.update(unknown=float('inf')))
        self.assertIn('drill_c010', result['unresolved'])
