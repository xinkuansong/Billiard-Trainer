"""Reject a green result borrowed from another target, command or product."""
from copy import deepcopy
import unittest
from verify_candidate import verify_cases, verify_commands, verify_fingerprints, verify_resources


class CandidateTests(unittest.TestCase):
    def setUp(self):
        self.ids = ["CuePhysUITests/Flow/testLaunch"]
        self.details = {"testNodes": [{"nodeType": "UI test bundle", "name": "CuePhysUITests",
                         "children": [{"nodeType": "Test Case", "nodeIdentifier": "Flow/testLaunch()", "result": "Passed"}]}]}
        self.summary = dict(totalTestCount=1, passedTests=1, skippedTests=0, failedTests=0)
        self.commands = {}
        for i, name in enumerate(["build", "install", "launch", "tests"]):
            self.commands[name] = dict(started_at=10*i, finished_at=10*i+2, exit_code=0)
        self.commands["install"]["command"] = ["xcrun", "simctl", "install", "device",
            "/queue/job/build/DerivedData/Build/Products/Debug-iphonesimulator/CuePhys.app"]
        self.commands["launch"]["command"] = ["xcrun", "simctl", "launch", "device", "com.youbilliards.cuephys"]
        for tag, action, destination in (("build", "build-for-testing", "generic/platform=iOS Simulator"),
                                         ("tests", "test-without-building", "platform=iOS Simulator,id=device")):
            self.commands[tag]["command"] = ["make", "-f", "scripts/Makefile", "test", "BUILD_DIR=/queue/job/build",
                "TEST_ACTION=" + action, "TEST_DESTINATION=" + destination, "TEST_SELECTOR=-only-testing:" + self.ids[0]]
        first = dict(start=3, finish=5, count=100, sha256="a"*64, executables=[
            dict(name="CuePhys.app", sha="a"*64), dict(name="CuePhysLiveActivityExtension.appex", sha="b"*64)])
        self.samples = [dict(snapshot="v1"), first, dict(deepcopy(first), start=34, finish=35), dict(state="succeeded")]

    def test_one_product_one_device_and_exact_test(self):
        verify_commands(self.commands, "device", self.ids, "job")
        result = verify_cases(self.details, self.summary, self.ids)
        self.assertEqual(result, {self.ids[0]: "Passed"})
        self.assertEqual(verify_fingerprints(self.samples, self.commands, "v1")["count"], 100)

    def test_wrong_target_and_duplicate_execution(self):
        with self.assertRaisesRegex(ValueError, "Wrong"):
            verify_cases(self.details, self.summary, ["CuePhysTests/Flow/testLaunch"])
        self.details["testNodes"] *= 2
        with self.assertRaisesRegex(ValueError, "repeated"):
            verify_cases(self.details, dict(self.summary, totalTestCount=2, passedTests=2), self.ids)

    def test_rebuild_other_app_other_destination_or_other_selection(self):
        for key, index, new in (("tests", 5, "TEST_ACTION=test"), ("tests", 4, "BUILD_DIR=/other/job/build"),
                                ("install", 4, "/other/CuePhys.app"), ("launch", 3, "other"),
                                ("tests", 7, "TEST_SELECTOR=-only-testing:Other")):
            with self.subTest(key=key, index=index):
                changed = deepcopy(self.commands)
                changed[key]["command"][index] = new
                with self.assertRaises(ValueError):
                    verify_commands(changed, "device", self.ids, "job")

    def test_pre_install_and_post_test_boundaries_and_changed_extension(self):
        for index, field, value in [(1, "finish", 12), (2, "start", 31), (2, "sha256", "c"*64), (0, "snapshot", "v2")]:
            changed = deepcopy(self.samples)
            changed[index][field] = value
            with self.assertRaises(ValueError):
                verify_fingerprints(changed, self.commands, "v1")
        self.samples[2]["executables"][1]["sha"] = "c"*64
        with self.assertRaisesRegex(ValueError, "executables"):
            verify_fingerprints(self.samples, self.commands, "v1")

    def test_changed_content_with_unchanged_file_count(self):
        content = {f"item-{i}.json": str(i) for i in range(150)}
        files = {"CuePhys/Core/Localization/CueLanguagePilot.json": {"sha256": "ui"}}
        plans = {}
        for i, plan in enumerate(["plan_beginner"] + [f"plan_{i}" for i in range(11)]):
            files[f"CuePhys/Resources/Plans/{plan}.json"] = {"sha256": str(i)}
            for lang in ("en", "zh-Hant"):
                name = f"CuePlan-{plan}-{lang}.json" if i else f"CuePlan-{lang}.json"
                plans[name] = str(i)
                content[name] = "packet" + name
        for name, digest in content.items():
            files["CuePhys/Resources/LanguagePilot/" + name] = {"sha256": digest}
        bundle = dict(files=content, figures=704, pilot=dict(initial=92, scene=0, withFooter=612),
                      photoPurposes=["zh-Hans", "zh-Hant", "en"], planSourceSHA256=plans,
                      ui=dict(keysPerLanguage=4237, appAndExtensionSHA256="ui"))
        verify_resources(bundle, files)
        current = deepcopy(files)
        current["CuePhys/Data/Services/CueRecordText.swift"] = {"sha256": "reader"}
        with self.assertRaises(ValueError):
            verify_resources(bundle, current)
        current["CuePhys/Resources/LanguagePilot/CueRecordText.json"] = {"sha256": "recorded"}
        with self.assertRaises(ValueError):
            verify_resources(bundle, current)
        with_records = deepcopy(bundle)
        with_records["files"]["CueRecordText.json"] = "recorded"
        verify_resources(with_records, current)
        with_records["files"]["CueRecordText.json"] = "stale"
        with self.assertRaises(ValueError):
            verify_resources(with_records, current)
        prior = deepcopy(bundle)
        prior["ui"]["keysPerLanguage"] = 4175
        with self.assertRaises(ValueError):
            verify_resources(prior, files)
        snapshot = deepcopy(files)
        catalog = "a08120a74a8a89bd86e4265e56d98bb2e66929e44649af1fdae85fa94e32577d"
        snapshot["CuePhys/Core/Localization/CueLanguagePilot.json"]["sha256"] = catalog
        prior["ui"]["appAndExtensionSHA256"] = catalog
        verify_resources(prior, snapshot)
        prior["ui"]["keysPerLanguage"] = 4237
        with self.assertRaises(ValueError):
            verify_resources(prior, snapshot)
        archived = deepcopy(bundle)
        archived["ui"]["keysPerLanguage"] = 4171
        with self.assertRaises(ValueError):
            verify_resources(archived, files)
        past = "444f56704e329a665a00b758967327236c5de89f5413dd1ac32b158dd4d5d796"
        previous = deepcopy(files)
        previous["CuePhys/Core/Localization/CueLanguagePilot.json"]["sha256"] = past
        archived["ui"]["appAndExtensionSHA256"] = past
        verify_resources(archived, previous)
        archived["ui"]["keysPerLanguage"] = 4175
        with self.assertRaises(ValueError):
            verify_resources(archived, previous)
        for section, key in [("files", "item-6.json"), ("planSourceSHA256", "CuePlan-en.json"),
                             ("ui", "appAndExtensionSHA256")]:
            changed = deepcopy(bundle)
            changed[section][key] = "different"
            with self.assertRaises(ValueError):
                verify_resources(changed, files)
