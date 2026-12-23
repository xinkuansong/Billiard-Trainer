"""The release comparison must see extensions, local packages and non-Swift resources."""
from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from check_release_inputs import queue, verify


class ReleaseInputTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.staged = Path(tmp.name) / 'release'
        self.bundle = Path(tmp.name) / 'debug'
        source = self.bundle / 'source'
        for tree in [self.staged, source]:
            for root in ['CuePhys', 'CuePhysLiveActivity', 'Packages', 'CuePhysTests', 'CuePhysUITests']:
                (tree / root).mkdir(parents=True)
                (tree / root / 'Source.swift').write_text(root)
            (tree / 'CuePhys/Info.plist').write_text('metadata')
        manifest = {'schema': 1, 'files': queue.tree_files(source)}
        manifest['snapshot_id'] = sha256(queue.canonical(manifest)).hexdigest()
        (self.bundle / 'manifest.json').write_text(json.dumps(manifest))

    def test_extension_and_package_are_counted(self):
        result = verify(self.staged, self.bundle)
        self.assertEqual(result['files'], 6)
        self.assertEqual(len(result['swift']), 5)
        for folder in ('CuePhysLiveActivity', 'Packages'):
            self.assertEqual(result['groups'][folder], 1)

    def test_changed_extension_package_or_metadata(self):
        for name in ('CuePhysLiveActivity/Source.swift', 'Packages/Source.swift', 'CuePhys/Info.plist'):
            with self.subTest(name=name):
                path = self.staged / name
                original = path.read_bytes()
                path.write_text('changed')
                with self.assertRaisesRegex(ValueError, 'Build input mismatch'):
                    verify(self.staged, self.bundle)
                path.write_bytes(original)

    def test_local_config_does_not_enter_inventory(self):
        (self.staged / 'Config').mkdir()
        (self.staged / 'Config/Secrets.xcconfig').write_text('fixture')
        with self.assertRaisesRegex(ValueError, 'before local configuration'):
            verify(self.staged, self.bundle)

    def test_changed_snapshot_invalidates_baseline(self):
        (self.bundle / 'source/Packages/Source.swift').unlink()
        with self.assertRaisesRegex(ValueError, 'Snapshot content mismatch'):
            verify(self.staged, self.bundle)
