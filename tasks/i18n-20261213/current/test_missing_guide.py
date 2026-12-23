from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

import stage_missing_guide as guide
from check_missing_guide_pair import verify_pair


class MissingGuideTests(unittest.TestCase):
    @staticmethod
    def make_source(source):
        image = source / guide.OMIT
        image.parent.mkdir(parents=True)
        image.write_bytes(b'original')
        for n in range(703):
            (image.parent / f'frame{n}.heic').write_bytes(str(n).encode())
        suite = source / guide.SUITE
        suite.parent.mkdir()
        suite.write_bytes(b'original suite')
        return image, suite

    def test_queue_pair_rejects_unrelated_change_even_with_a_valid_new_manifest(self):
        def record(bundle):
            manifest = dict(schema=1, files=guide.queue.tree_files(bundle / 'source'))
            manifest['snapshot_id'] = sha256(guide.queue.canonical(manifest)).hexdigest()
            (bundle / 'manifest.json').write_text(json.dumps(manifest))

        with TemporaryDirectory() as temp:
            control, missing = Path(temp) / 'control', Path(temp) / 'missing'
            source = control / 'source'
            self.make_source(source)
            guide.stage(source, missing / 'source')
            record(control)
            record(missing)
            self.assertEqual(verify_pair(control, missing)['unchanged'], 703)
            other = (missing / 'source' / guide.OMIT).with_name('frame702.heic')
            other.write_bytes(b'wrong image')
            record(missing)
            with self.assertRaisesRegex(ValueError, 'frame702.heic'):
                verify_pair(control, missing)

    def test_staging_is_exclusive_and_rejects_a_source_checkout(self):
        with TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / 'repo'
            source.mkdir()
            with self.assertRaises(ValueError):
                guide.stage(source, source / 'CuePhys' / 'scratch')
            self.assertFalse((source / 'CuePhys').exists())
            with self.assertRaises(FileExistsError):
                guide.stage(source, root)
            with self.assertRaises(ValueError):
                guide.stage(source, root / 'new')
            self.assertFalse((root / 'new').exists())

    def test_only_excludes_one_image_and_extends_the_ui_suite(self):
        with TemporaryDirectory() as temp:
            root = Path(temp)
            source, target = root / 'repo', root / 'copy'
            image, suite = self.make_source(source)
            meta = guide.stage(source, target)
            self.assertEqual(meta['figures'], 703)
            self.assertFalse((target / guide.OMIT).exists())
            self.assertEqual(image.read_bytes(), b'original')
            self.assertEqual(suite.read_bytes(), b'original suite')
            self.assertEqual((target / guide.SUITE).read_bytes(),
                             suite.read_bytes() + b'\n' + (guide.HERE / 'MissingGuideTests.swift').read_bytes())
            self.assertEqual((target / guide.OMIT).with_name('frame702.heic').read_bytes(), b'702')
