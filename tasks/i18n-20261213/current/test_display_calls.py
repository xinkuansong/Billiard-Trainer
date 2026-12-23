import csv
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import check_display_calls as calls
import remaining_ui


class DisplayCallTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        work = tempfile.TemporaryDirectory()
        cls.addClassCleanup(work.cleanup)
        cls.path = Path(work.name)
        (cls.path / "CuePhys").mkdir()
        (cls.path / "CuePhys/Probe.swift").write_text(r'''
struct Screen {
    var body: some View {
        ScrollView { Text("Hello") }
            .accessibilityIdentifier("settings.content")
            .accessibilityValue(enabled ? "dark" : "light")
        Text("first".uppercased()).accessibilityLabel("caption")
        Text(verbatim: "60s")
        Label("按钮", systemImage: "circle")
        Button("Save") {}
        Text.init(String(format: "还剩%d次", n))
        Button(action: { print("ignore") }) { Text("确定") }
        BTCustomCard(title: "\u{6d4b}试")
        view.accessibilityAction(named: "Pause") { print("ignored") }
        #if DEBUG
        BTCard(name: "开发")
        #else
        BTCard(name: "正式")
        #endif
    }
}
#Preview { BTCard(name: "预览") }
''')
        with patch.object(remaining_ui, "ROOT", cls.path):
            remaining_ui.scan(cls.path, calls.HERE / "display_calls.swift", "hits.jsonl")
        cls.rows = [json.loads(line) for line in (cls.path / "hits.jsonl").read_text().splitlines()]
        cls.by_value = {row["value"]: row for row in cls.rows}

    def test_chained_modifiers_and_closures(self):
        self.assertEqual([r["value"] for r in self.rows if r["call"] == "accessibilityValue"], ["dark", "light"])
        self.assertEqual(self.by_value["first"]["call"], "Text")
        self.assertEqual(self.by_value["caption"]["call"], "accessibilityLabel")
        self.assertEqual(self.by_value["Pause"]["parameter"], "named")
        self.assertEqual(self.by_value["确定"]["call"], "Text")
        self.assertFalse({"settings.content", "ignore", "ignored"} & self.by_value.keys())

    def test_literals_and_context(self):
        self.assertEqual(self.by_value["还剩%d次"]["wrappers"], ["String"])
        self.assertEqual(self.by_value["测试"]["parameter"], "title")
        self.assertEqual(self.by_value["测试"]["scope"], "Screen.body")
        self.assertEqual(self.by_value["开发"]["guards"], ["#if DEBUG"])
        self.assertEqual(self.by_value["正式"]["guards"], ["#if DEBUG / #else"])
        self.assertFalse(calls.focus(self.by_value["预览"]))
        self.assertTrue(calls.focus(dict(self.by_value["预览"], preview=False)))

    def test_exception_does_not_transfer_to_other_branch_or_duplicate(self):
        initial = self.by_value["开发"]
        ledger = self.path / "ledger.tsv"
        with ledger.open("w", newline="") as stream:
            writer = csv.writer(stream, delimiter="\t")
            writer.writerow((*calls.FIELDS, "reason"))
            writer.writerow((*calls.identity(initial), "仅开发"))
        self.assertEqual(calls.compare([dict(initial, line=999)], ledger)[1:], ([], []))
        self.assertEqual(len(calls.compare([initial, initial], ledger)[1]), 1)
        self.assertEqual(tuple(map(len, calls.compare([dict(initial, guards=[])], ledger)[1:])), (1, 1))

    def test_english_literals_require_review_but_symbols_are_only_indexed(self):
        for value in ["60s", "Save", "dark", "light", "Pause"]:
            self.assertTrue(calls.focus(self.by_value[value]), value)
        self.assertFalse(calls.focus(self.by_value["circle"]))
        self.assertFalse(calls.focus(self.by_value["还剩%d次"]))

    def test_fingerprint_detects_new_file(self):
        with patch.object(remaining_ui, "ROOT", self.path):
            before = remaining_ui.fingerprint()
            (self.path / "CuePhys/Added.swift").touch()
            self.assertNotEqual(before, remaining_ui.fingerprint())
