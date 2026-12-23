"""Do not silently exempt other call sites, even in the same file."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from remaining_ui import review_display


class DisplayReviewTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "ledger.tsv"
        self.header = "批次\t源文件\t调用\t模板\t判定\t入口与依据\n"
        self.path.write_text(self.header + "A1\tTest.swift\tText\t样例\t预览\t#Preview\n")
        self.row = ("A1", "Test.swift", 987, "Text", "样例")

    def test_shift_and_duplicates(self):
        result = review_display([self.row], self.path)
        self.assertEqual(result, dict(reasons={"预览": 1}, unreviewed=[], obsolete=[]))
        duplicate = review_display([self.row, self.row], self.path)
        self.assertEqual(duplicate["unreviewed"], [("A1", "Test.swift", "Text", "样例")])

    def test_reclassification(self):
        for field in [0, 1, 3, 4]:
            changed = list(self.row)
            changed[field] += "x"
            result = review_display([changed], self.path)
            self.assertEqual(len(result["unreviewed"]), 1)
            self.assertEqual(len(result["obsolete"]), 1)

    def test_requires_evidence(self):
        self.path.write_text(self.header + "A1\tTest.swift\tText\t样例\t预览\t\n")
        with self.assertRaises(ValueError):
            review_display([self.row], self.path)
