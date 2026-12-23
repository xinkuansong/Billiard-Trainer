"""Regression checks for the v47 write-surface inventory."""

import contextlib
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import verify_v47_ui_baseline as gate


class WriteSurfaceTests(unittest.TestCase):
    def test_export_and_attachment(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            user_tests = root / "CuePhysTests"
            user_tests.mkdir()
            source = user_tests / "Export.swift"
            inventory = root / "inventory.txt"
            inventory.write_text("", encoding="utf-8")
            with patch.object(gate, "ROOT", root), patch.object(gate, "WRITE_SURFACES", inventory):
                for line in ("add(XCTAttachment(data: png))", "OtherSequenceVideoExporter.exportVideo()",
                             "SequenceVideoExporter.exportVideoPreview()"):
                    source.write_text(line, encoding="utf-8")
                    self.assertEqual(gate.current_write_surface_files(), [])
                for line in ("SequenceVideoExporter.exportVideo()", "SequenceVideoExporter\n . exportVideo\n (value)",
                             "try data.write(to: file)"):
                    source.write_text(line, encoding="utf-8")
                    self.assertEqual(gate.current_write_surface_files(), ["CuePhysTests/Export.swift"])
                    output = io.StringIO()
                    with contextlib.redirect_stdout(output), self.assertRaises(SystemExit) as failure:
                        gate.verify_write_surfaces()
                    self.assertEqual(failure.exception.code, 1)
                    self.assertIn("extra=['CuePhysTests/Export.swift']", output.getvalue())


if __name__ == "__main__":
    unittest.main()
