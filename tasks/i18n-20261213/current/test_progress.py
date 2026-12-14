import json
from pathlib import Path
import tempfile
import unittest

from content import ROOT
from progress import coverage, ui_language_review


class LanguageReviewTests(unittest.TestCase):
    def test_flags_unexpected_script_without_changing_strings_or_screening_user_input(self):
        tables = {"en": {"homeOK": "確定", "language": "Language", "status": "Set {count}", "app": "CuePhys"},
                  "zh-Hant": {"homeOK": "確定", "language": "Languages", "status": "{count}%", "app": "CuePhys"}}
        self.assertEqual([row["path"] for row in ui_language_review(tables)],
                         ["CueLanguagePilot.json/en/homeOK", "CueLanguagePilot.json/zh-Hant/language"])
        self.assertEqual(tables["en"]["homeOK"], "確定")

    def test_damaged_literal_reports_locale_and_key(self):
        for bad in [False, 8, None, "  "]:
            with self.assertRaisesRegex(ValueError, "CueLanguagePilot.json/en/homeOK"):
                ui_language_review({"en": {"homeOK": bad}})


class ProgressTests(unittest.TestCase):
    def setUp(self):
        # Only copy the first plan and two matching drills so future pilots can expand.
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.pilot = Path(temp.name)
        for source in (ROOT / "CuePhys/Resources/LanguagePilot").glob("Cue*.json"):
            if not source.name.startswith(("CueDrill-", "CuePlan-")):
                continue
            if json.loads(source.read_bytes())["id"] in ("drill_c001", "drill_c010", "plan_beginner"):
                (self.pilot / source.name).write_bytes(source.read_bytes())

    def test_lesson_needs_all_drill_tables_and_each_gap_counts_once(self):
        result = coverage(self.pilot)
        self.assertEqual(result["fieldsPerLocale"], dict(paired=96, total=3988, remaining=3892, percent=2.41))
        self.assertEqual(sum(result["remainingFieldsByPack"].values()), 3892)
        self.assertEqual(result["lessonsWithAllDrillTables"], ["plan_beginner.stage03.lesson01"])
        dependencies = result["missingPacksForPairedLessons"]
        self.assertEqual(dependencies["C01 + C02"], ["plan_beginner.stage02.lesson01"])
        missing = [lesson for group in dependencies.values() for lesson in group]
        self.assertEqual(len(missing), 8)
        self.assertEqual(set(missing), set(result["missingDrillsInPairedPlans"]))

    def test_only_paired_complete_resources_count(self):
        source = self.pilot / "CuePlan-en.json"
        data = source.read_bytes()
        source.unlink()
        with self.assertRaisesRegex(ValueError, "Unpaired"):
            coverage(self.pilot)
        partial = json.loads(data)
        del partial["strings"]["description"]
        source.write_text(json.dumps(partial))
        with self.assertRaisesRegex(ValueError, "missing"):
            coverage(self.pilot)
        source.write_bytes(data)
        (self.pilot / "CuePlan-copy.json").write_bytes(data)
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            coverage(self.pilot)
