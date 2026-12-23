from pathlib import Path
import tempfile
import unittest

from enroll_catalog import verify_files


class CatalogVerificationTests(unittest.TestCase):
    def test_read_only_and_ignores_plist_catalog(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "InfoPlist.xcstrings").write_bytes(b"untouched")
            (root / "entry.json").write_bytes(b"original")
            verify_files(root, {"entry.json": b"original"})
            self.assertEqual((root / "InfoPlist.xcstrings").read_bytes(), b"untouched")

    def test_report_all_differences_without_repairing_them(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "stale.json").write_bytes(b"before")
            (root / "extra.json").write_bytes(b"extra")
            with self.assertRaisesRegex(ValueError, "missing.json.*extra.json.*stale.json"):
                verify_files(root, {"missing.json": b"x", "stale.json": b"after"})
            self.assertFalse((root / "missing.json").exists())
            self.assertEqual((root / "stale.json").read_bytes(), b"before")
            self.assertEqual((root / "extra.json").read_bytes(), b"extra")
