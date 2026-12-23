"""Regress the full offline Swift reader, not partial translation authoring."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import check_projection as projection
from crossrefs import DRAFTS, audit


class ProjectionTests(unittest.TestCase):
    def test_missing_pair_rejected_before_swift(self):
        with tempfile.TemporaryDirectory() as folder:
            drafts = Path(folder)
            for lang in ('en', 'zh-Hant'):
                (drafts / lang).mkdir()
                for path in (DRAFTS / lang).glob('*.json'):
                    if path.stem != 'plan_separation':
                        (drafts / lang / path.name).symlink_to(path)
            # The partial draft review remains usable while authoring a subset.
            self.assertNotIn('plan_separation', audit(drafts)['paired'])
            with patch.object(projection, 'audit', side_effect=lambda **kw: audit(drafts, **kw)):
                with self.assertRaisesRegex(ValueError, 'required-draft.*C47.*plan_separation'):
                    projection.check()

    def setUp(self):
        self.docs = [{'ID': 'drill_example', '节': '2', '图': '1'}]
        self.requests = [dict(id='drill_example', lang=lang, count=4, rotated={}, packetDigest=lang+'Hash',
                              probePath='tutorial/x/y/content')
                         for lang in ('en', 'zh-Hant')]
        self.lines = [
            'reader drill_example en 1 candidate original+scene missing+swapped cache 4',
            'drill_example en 4 2 0 enHash',
            'reader drill_example zh-Hant 1 candidate original+scene missing+swapped cache 4',
            'drill_example zh-Hant 4 2 0 zh-HantHash',
            'damaged drill_example en tutorial/x/y/content direction blank replacement',
            'damaged drill_example zh-Hant tutorial/x/y/content direction blank replacement',
        ]

    def verify(self, lines):
        projection.verify_output('\n'.join(lines), self.requests, self.docs, {'drill_example'})

    def test_swift_output_must_identify_each_pair_once(self):
        self.verify(self.lines[::-1])
        for bad in [self.lines[:-1], self.lines[:2] * 2, self.lines[1:], self.lines + [self.lines[1]]]:
            with self.subTest(lines=bad), self.assertRaises(ValueError):
                self.verify(bad)
        self.requests[1] = self.requests[0]
        with self.assertRaisesRegex(ValueError, 'inventory'):
            self.verify(self.lines)

    def test_field_section_rotation_digest_and_image_evidence(self):
        for original, bad in [('direction blank replacement', 'direction replacement'),
                              ('tutorial/x/y/content', 'nameZh'), ('damaged drill_example en', 'damaged drill_example zh-Hant'),
                              ('enHash', 'other'), ('4 2 0', '4 2 1'), ('4 2 0', '4 1 0'),
                              ('4 2 0', '3 2 0'), ('en 1', 'en 0'), ('missing+swapped', ''),
                              ('cache 4', 'cache 0'), ('cache 4', '')]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                self.verify([s.replace(original, bad) for s in self.lines])

    def test_text_only_requires_confirmed_no_images(self):
        self.docs[0]['图'] = '0'
        self.verify([s.replace(' 1 candidate original+scene missing+swapped', ' 0 current text-only')
                     for s in self.lines])
