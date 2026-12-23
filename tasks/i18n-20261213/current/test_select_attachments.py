"""Exercise both new and old xcresulttool export modes without a simulator."""
from fnmatch import fnmatchcase
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from select_attachments import collect


class AttachmentExportTests(unittest.TestCase):
    def run_export(self, supports=True, ignore=False, conflict=False):
        calls = []
        files = {"one.png": "page.png", "two.txt": "page-tree.txt", "movie.mp4": "video.mp4",
                 "a.png": "language-theory-nav-en-theoryT08_0_x.zoneFigure",
                 "b.txt": "language-theory-nav-en-theoryT08_0_x.zoneFigure-tree",
                 "c.png": "language-theory-nav-en-theoryT08_0_x.flowFigure"}

        def export(cmd, check):
            self.assertTrue(check)
            root = Path(cmd[cmd.index("--output-path") + 1])
            root.mkdir()
            calls.append(root.name)
            pattern = "*" if ignore or not supports else cmd[cmd.index("--filter") + 1]
            items = []
            for name, suggested in files.items():
                if fnmatchcase(suggested, pattern):
                    (root / name).write_text(name + ("!" if conflict and len(calls) == 2 else ""))
                    items.append(dict(exportedFileName=name, suggestedHumanReadableName=suggested))
            (root / "manifest.json").write_text(json.dumps([
                dict(testIdentifier="case", testIdentifierURL="test://case", attachments=items)
            ]))

        with TemporaryDirectory() as folder, patch("select_attachments.subprocess.run", export), \
                patch("select_attachments.subprocess.check_output", return_value="--filter" if supports else ""):
            base = Path(folder)
            source = base / "audit.xcresult"
            source.mkdir()
            self.assertEqual(collect(source, base), 5)
            self.assertEqual({p.name for p in (base / "all").iterdir()},
                             (set(files) - {"movie.mp4"}) | {"manifest.json"})
            self.assertEqual(len(calls), 3 if supports else 1)
            with self.assertRaises(ValueError):
                collect(source, base)

    def test_suggested_name_filters_keep_dotted_ids(self):
        self.run_export()

    def test_old_tool_exports_once(self):
        self.run_export(supports=False)

    def test_ignored_filter_preserves_only_one_copy(self):
        self.run_export(ignore=True)

    def test_same_name_with_different_bytes_cannot_be_merged(self):
        with self.assertRaisesRegex(ValueError, "Conflicting attachment"):
            self.run_export(ignore=True, conflict=True)
