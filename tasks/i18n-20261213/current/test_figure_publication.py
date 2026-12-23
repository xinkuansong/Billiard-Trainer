"""Check both production decisions with isolated, read-only copies of one artwork pair."""
import contextlib
import io
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "scripts"))
import publish_tutorial_figures as pub


class PublicationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.folder = Path(self.temp.name) / pub.PUBLISH_DIR.name
        self.folder.mkdir()
        self.name = "drill_c010_s04.heic"
        self.original = pub.PUBLISH_DIR / self.name
        self.entry = pub.load_manifest()[self.name]
        self.dst = self.folder / self.name
        shutil.copyfile(self.original, self.dst)

    def decisions(self, entry, valid):
        images = {self.name: pub.MASTERS_DIR / self.entry["src"]}
        before = self.dst.read_bytes()
        output = io.StringIO()
        with patch.object(pub, "PUBLISH_DIR", self.folder), \
                patch.object(pub, "load_manifest", return_value={self.name: entry}), \
                patch.object(pub, "write_manifest") as write, \
                patch.object(pub, "encode_heic") as encode, contextlib.redirect_stdout(output):
            self.assertEqual(pub.run_check(images, {}, []), 0 if valid else 1)
            self.assertEqual(pub.run_publish(images, {}, [], 70, False, True), 0)
            self.assertIn("复用 1" if valid else "复用 0", output.getvalue())
            self.assertEqual("PUBLISH " in output.getvalue(), not valid)
            write.assert_not_called()
            encode.assert_not_called()
        self.assertEqual(self.dst.read_bytes(), before)

    def test_exact_legacy_layout(self):
        self.decisions(self.entry, True)

    def test_missing_contract_and_changed_metadata(self):
        self.decisions({k: self.entry[k] for k in ("src", "src_md5", "bytes", "quality")}, False)
        for field, value in (("pixels", [1440, 2560]), ("outputLayout", "scene-only-v1"),
                             ("src", "drill_c010_s05.png"), ("sha256", "0"*64),
                             ("quality", 75), ("bytes", 0)):
            with self.subTest(field=field):
                self.decisions({**self.entry, field: value}, False)

    def test_wrong_shot_and_equal_size_change(self):
        shutil.copyfile(self.original.with_name("drill_c010_s05.heic"), self.dst)
        self.decisions(self.entry, False)
        # A file length check alone would accept a corrupted artifact.
        data = self.original.read_bytes()
        self.dst.write_bytes(data[:-1] + bytes([data[-1] ^ 1]))
        self.decisions(self.entry, False)

    def test_stale_scene_when_rolling_back(self):
        self.decisions({**self.entry, "pixels": [1440, 2560], "outputLayout": "scene-only-v1"}, False)
        shutil.copyfile(self.original.with_name("drill_c010_initial.heic"), self.dst)
        self.decisions(self.entry, False)
