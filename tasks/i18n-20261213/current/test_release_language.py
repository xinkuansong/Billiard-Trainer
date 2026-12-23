"""Fixture coverage for the unsigned Release resource check."""
from pathlib import Path
import plistlib
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from check_release_language import verify


class ReleaseLanguageTests(unittest.TestCase):
    def setUp(self):
        # Frozen independently for the one-image fixture. A changed source must still fail.
        pin = patch("check_release_language.PUBLISHED_ART",
                    "2804f36c38a99ad0679f0d3b7aaba1f9eda8e3fddf7ec7708f92560ac44eb934")
        pin.start()
        self.addCleanup(pin.stop)
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.app = self.root / 'CuePhys.app'
        self.extension = self.app / 'PlugIns/CuePhysLiveActivityExtension.appex'
        for bundle in (self.app, self.extension):
            bundle.mkdir(parents=True)
            (bundle / 'Info.plist').write_bytes(plistlib.dumps({
                'CFBundleExecutable': bundle.stem,
                'CFBundleDevelopmentRegion': 'zh-Hans',
                **({"NSPhotoLibraryAddUsageDescription": "将训练分享卡保存到相册"} if bundle == self.app else {})
            }))
            (bundle / bundle.stem).touch()
        for path in (self.root / 'CuePhys/Resources', self.app):
            (path / 'TutorialFigures').mkdir(parents=True)
            (path / 'TutorialFigures/shot.heic').write_bytes(b'shared')

            (path / 'DrillThumbnails').mkdir()
            (path / 'DrillThumbnails/drill_c001.png').write_bytes(b'preview')
        drills = self.root / 'CuePhys/Resources/Drills'
        drills.mkdir()
        (drills / 'drill_c001.json').touch()

    def test_thumbnail_must_match_single_drill_and_original_bytes(self):
        path = self.app / 'DrillThumbnails/drill_c001.png'
        duplicate = self.extension / path.name
        duplicate.write_bytes(path.read_bytes())
        with self.assertRaises(AssertionError):
            verify(self.app, self.root)
        duplicate.unlink()
        path.write_bytes(b'replaced')
        with self.assertRaises(AssertionError):
            verify(self.app, self.root)
        path.unlink()
        with self.assertRaises(AssertionError):
            verify(self.app, self.root)

    def test_matching_app_and_source_cannot_replace_originals_together(self):
        for folder in (self.root / "CuePhys/Resources", self.app):
            (folder / "TutorialFigures/shot.heic").write_bytes(b"new scene without footer")
        with self.assertRaisesRegex(AssertionError, "verified original"):
            verify(self.app, self.root)

    def test_shared_images(self):
        result = verify(self.app, self.root)
        self.assertEqual((result['figures'], result['bytes'], result['pilotFiles']), (1, 6, 0))

    def test_no_internal_tables_in_app_or_extension(self):
        for bundle in (self.app, self.extension):
            for name in ('InfoPlist.xcstrings', 'CueLanguagePilot.json', 'CuePlan-en.json',
                         'CueDrill-drill_c001-zh-Hant.json', 'CueTutorialFigures.json', 'CueRecordText.json'):
                with self.subTest(bundle=bundle.name, file=name):
                    file = bundle / name
                    file.touch()
                    with self.assertRaises(AssertionError):
                        verify(self.app, self.root)
                    file.unlink()

    def test_release_excludes_debug_photo_localizations_and_keeps_base(self):
        for locale in ("zh-Hant", "en"):
            directory = self.app / (locale + ".lproj")
            directory.mkdir()
            with self.assertRaises(AssertionError):
                verify(self.app, self.root)
            directory.rmdir()
        target = self.app / "Info.plist"
        info = plistlib.loads(target.read_bytes())
        info["NSPhotoLibraryAddUsageDescription"] = ""
        target.write_bytes(plistlib.dumps(info))
        with self.assertRaises(AssertionError):
            verify(self.app, self.root)

    def test_extension_cannot_advertise_pilot_localizations(self):
        plist = self.extension / 'Info.plist'
        info = plistlib.loads(plist.read_bytes())
        info['CFBundleLocalizations'] = ['en']
        plist.write_bytes(plistlib.dumps(info))
        with self.assertRaises(AssertionError):
            verify(self.app, self.root)

    def test_duplicate_or_modified_figure(self):
        duplicate = self.extension / 'shot.heic'
        duplicate.write_bytes(b'shared')
        with self.assertRaises(AssertionError):
            verify(self.app, self.root)
        duplicate.unlink()
        (self.app / 'TutorialFigures/shot.heic').write_bytes(b'edited')
        with self.assertRaises(AssertionError):
            verify(self.app, self.root)
