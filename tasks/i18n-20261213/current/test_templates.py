import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import check_templates as check
import remaining_ui


class TemplateConsumerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        work = tempfile.TemporaryDirectory()
        cls.addClassCleanup(work.cleanup)
        cls.root = Path(work.name)
        (cls.root / "CuePhys").mkdir()
        (cls.root / "CuePhys/Probe.swift").write_text(r"""
func render() {
    language.text(.history).replacingOccurrences(of: "{name}", with:
        text(.count).replacingOccurrences(of: "{count}", with: "2"))
    let raw = text(.history).replacingOccurrences(of: "{name}", with: "x")
        .replacingOccurrences(of: "{name}", with: "y")
    let a = language.countText(n == 1 ? .one : .many, n)
    let b = language.progress(.progressKey, index: n, count: n)
    form(.score, ("points", amount), ("player", user))
    text(.score).replacingOccurrences(of: "{player}", with: name)
    text(.score).replacingOccurrences(of: "{player}", with: name)
        .replacingOccurrences(of: "{points}", with: "2")
    text(.score).replacingOccurrences(of: slot, with: name)
    print("language.text(.unused)")
    // language.countText(.unused, 2)
}
""")
        with patch.object(remaining_ui, "ROOT", cls.root):
            remaining_ui.scan(cls.root, check.HERE / "template_calls.swift", "rows.jsonl")
        cls.rows = list(map(json.loads, (cls.root / "rows.jsonl").read_text().splitlines()))

    def review(self, rows, table):
        with patch.object(check, "DYNAMIC", {}):
            tables = {lang: table for lang in ("zh-Hans", "zh-Hant", "en")}
            return check.inspect_calls(rows, tables, self.root)[1]["issues"]

    def test_callee_arguments_do_not_fill_outer_template(self):
        self.assertEqual(len(self.rows), 9)
        self.assertEqual(self.rows[0]["replacements"], ["{name}"])
        self.assertEqual(self.rows[1]["replacements"], ["{count}"])
        self.assertEqual(self.review(self.rows[:2], {"history": "{name}", "count": "{count}"}), [])
        self.assertTrue(self.review(self.rows[:1], {"history": "{name} {count}"}))

    def test_repeated_and_unresolved_substitutions(self):
        self.assertTrue(self.review(self.rows[2:3], {"history": "{name}"}))
        for i in (6, 8):
            self.assertTrue(self.review(self.rows[i:i+1], {"score": "{points} {player}"}))

    def test_plural_branches_helpers_and_tuple_arguments(self):
        values = {"one": "{count}", "many": "{count}", "progressKey": "{index} / {count}",
                  "score": "{points} {player}"}
        self.assertEqual(self.review(self.rows[3:6], values), [])
        self.assertTrue(self.review(self.rows[3:6], dict(values, many="{number}")))
        self.assertEqual(self.review(self.rows[7:8], {"score": "{points} {player}"}), [])

    def test_unlinked_keys_and_catalog_drift_fail(self):
        self.assertTrue(self.review([], {"neverUsed": "{value}"}))
        with self.assertRaises(ValueError):
            check.inspect_calls([], {"en": {"key": "{time}"}, "zh-Hant": {"key": "{time}"},
                                     "zh-Hans": {"key": "{duration}"}})

    def test_dynamic_route_requires_source_and_replacement(self):
        route = {("Probe", "text", "state"): "dynamic"}
        file = "CuePhys/Probe.swift"
        row = dict(file=file, line=3, function="text", argument="state", keys=[],
                   replacements=["{count}"], expression="language.text(state)")
        tables = {lang: {"dynamic": "{count}"} for lang in ["en", "zh-Hant", "zh-Hans"]}
        with tempfile.TemporaryDirectory() as tmp, patch.object(check, "DYNAMIC", route):
            path = Path(tmp) / file
            path.parent.mkdir()
            path.write_text("let state = .dynamicOther")
            self.assertTrue(check.inspect_calls([row], tables, Path(tmp))[1]["issues"])
            path.write_text("let state = .dynamic")
            self.assertFalse(check.inspect_calls([row], tables, Path(tmp))[1]["issues"])
            self.assertTrue(check.inspect_calls([dict(row, replacements=[])], tables, Path(tmp))[1]["issues"])

    def test_wrapper_implementation_must_match_declared_slots(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(check, "WRAPPERS", {"countText": ["{count}"]}):
            root = Path(tmp)
            file = "Helpers.swift"
            (root / file).write_text(r'''
                value.replacingOccurrences(of: "{\($1.0)}", with: $1.1)
                phrase.replacingOccurrences(of: "{" + part.0 + "}", with: language.text(part.1))
            ''')
            rows = [dict(file=file, scope=name, argument="key", function="text", replacements=[])
                    for name in ("form", "styleText")]
            row = dict(file=file, scope="countText", argument="key", function="text", replacements=["{count}"])
            self.assertEqual(check.check_helpers(rows + [row], root), 3)
            for damaged in (rows, rows + [row, row], rows + [dict(row, replacements=["{index}"])]):
                with self.assertRaises(ValueError):
                    check.check_helpers(damaged, root)
