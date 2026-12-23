from hashlib import sha256
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from check_pilot_bundle import check_registered_plan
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
        for bad in [False, 8, None, "  ", "A\u202e12", "OK\ufffd", "\u2800"]:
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

    def test_pilot_requires_the_registered_file_in_its_own_locale(self):
        for group in ("CuePlan", "CueDrill-drill_c010"):
            en, hant = (self.pilot / f"{group}-{lang}.json" for lang in ("en", "zh-Hant"))
            english, traditional = en.read_bytes(), hant.read_bytes()
            en.write_bytes(traditional)
            hant.write_bytes(english)
            with self.subTest(group=group, fault="swapped"), self.assertRaisesRegex(ValueError, group):
                coverage(self.pilot)
            en.write_bytes(english)
            hant.write_bytes(traditional + b"\n")
            with self.subTest(group=group, fault="revision"), self.assertRaisesRegex(ValueError, hant.name):
                coverage(self.pilot)
            hant.write_bytes(traditional)

    def test_unsigned_offline_revisions_remain_countable_as_drafts_only(self):
        for path in self.pilot.glob("Cue*.json"):
            packet = json.loads(path.read_bytes())
            folder = self.pilot / packet["language"]
            folder.mkdir(exist_ok=True)
            (folder / (packet["id"] + ".json")).write_bytes(path.read_bytes() + b"\n")
            path.unlink()
        self.assertEqual(coverage(self.pilot, drafts=True)["fieldsPerLocale"]["paired"], 96)
        self.assertEqual(coverage(self.pilot)["fieldsPerLocale"]["paired"], 0)

    def test_approved_drill_bytes_must_still_load_through_the_debug_registry(self):
        # Leave every packet and digest intact. Only change the loader's wiring.
        app = self.pilot / "CuePhys"
        services = app / "Data/Services"
        services.mkdir(parents=True)
        for folder in ("Core", "Resources"):
            (app / folder).symlink_to(ROOT / "CuePhys" / folder)
        source = ROOT / "CuePhys/Data/Services"
        for filename in ("DrillContentService.swift", "PlanContentService.swift", "CuePlanText.swift"):
            (services / filename).symlink_to(source / filename)
        original = (source / "CueDrillText.swift").read_text()
        faults = [
            ('"drill_c010": lesson("fundamentals"', '"drill_c010": lesson("accuracy"'),
            ('table(en, english: true), .traditional: table(hant, english: false)',
             'table(hant, english: true), .traditional: table(en, english: false)'),
            ('"技术原理": "principle"', '"技术原理": "unknown"'),
        ]
        for old, new in faults:
            with self.subTest(binding=old), patch("progress.ROOT", self.pilot):
                self.assertIn(old, original)
                (services / "CueDrillText.swift").write_text(original.replace(old, new, 1))
                with self.assertRaisesRegex(ValueError, r"Drill reader mismatch: .*drill_c010-en.*drill_c010-zh-Hant"):
                    coverage(self.pilot)

    def test_bundle_plan_source_must_exist_and_match_the_registered_bytes(self):
        table = self.pilot / "CuePlan-en.json"
        relative = Path("Plans/plan_beginner.json")
        source = self.pilot / relative
        source.parent.mkdir()
        original = (ROOT / "CuePhys/Resources" / relative).read_bytes()
        with self.assertRaisesRegex(ValueError, str(relative)):
            check_registered_plan(ROOT, table, app=self.pilot)
        source.write_bytes(original + b"\n")
        with self.assertRaisesRegex(ValueError, str(relative)):
            check_registered_plan(ROOT, table, app=self.pilot)
        source.write_bytes(original)
        self.assertEqual(check_registered_plan(ROOT, table, app=self.pilot), sha256(original).hexdigest())

    def test_plan_hashes_must_match_their_own_swift_branches(self):
        relative = Path("CuePhys/Data/Services/CuePlanText.swift")
        registry = self.pilot / relative
        registry.parent.mkdir(parents=True)
        (self.pilot / "CuePhys/Resources").symlink_to(ROOT / "CuePhys/Resources")
        en, hant = (self.pilot / f"CuePlan-{lang}.json" for lang in ("en", "zh-Hant"))
        first, second = (sha256(path.read_bytes()).hexdigest() for path in (en, hant))
        original = (ROOT / relative).read_text()
        swapped = original.replace(first, "EN_PIN").replace(second, first).replace("EN_PIN", second)
        registry.write_text(swapped)
        for path in (en, hant):
            with self.subTest(path=path.name), self.assertRaisesRegex(ValueError, path.name):
                check_registered_plan(self.pilot, path)
        registry.write_text(original + "\n" + original)
        with self.assertRaisesRegex(ValueError, "registration"):
            check_registered_plan(self.pilot, en)
