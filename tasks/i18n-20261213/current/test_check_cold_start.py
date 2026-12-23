"""Regression checks for the process-wide reader audit."""
import unittest

from check_cold_start import PHASES, SCENARIOS, expected, packet_name, verify, verify_diagnostics


class ColdStartTests(unittest.TestCase):
    def setUp(self):
        self.requests = [
            dict(id=key, lang=lang, count=20, packetDigest=f"{key}-{lang}")
            for key in ("drill_c069", "plan_accuracy") for lang in ("en", "zh-Hant")
        ]
        self.valid = [
            f"{phase} {row['id']} {row['lang']} translated 20 {row['packetDigest']}"
            for phase in PHASES for row in self.requests
        ]

    def test_valid_warm_and_fresh_reads_required_once(self):
        self.assertEqual(sum(verify("healthy", self.requests, self.valid).values()), 8)
        for lines in (self.valid[:-1], self.valid + [self.valid[-1]], self.valid[:4] * 2):
            with self.assertRaises(ValueError):
                verify("healthy", self.requests, lines)

    def test_probes_require_exact_count_and_no_unexpected_fallback(self):
        probe = 'read[42:9] CueDrillText drill_c069 fallback: field("input revision")'
        verify_diagnostics("healthy", self.requests, [probe, probe])
        for lines in ([probe], [probe] * 3, [probe, probe, 'CueContentIndex fallback: field("content index revision")']):
            with self.assertRaises(ValueError):
                verify_diagnostics("healthy", self.requests, lines)

    def test_cache_retries_do_not_replace_the_other_diagnostic(self):
        probe = 'CueDrillText drill_c069 fallback: field("input revision")'
        drill = 'CueDrillText CueDrill-drill_c069-zh-Hant.json fallback: field("language")'
        plan = 'CuePlanText plan_accuracy zh-Hant fallback: field("packet revision")'
        verify_diagnostics("wrong-packets", self.requests, [probe, drill, drill, plan])
        for bad in (drill, plan.replace("zh-Hant", "en"), plan.replace("packet", "source")):
            with self.assertRaises(ValueError):
                verify_diagnostics("wrong-packets", self.requests, [probe, drill, bad])

    def test_image_failure_identifies_both_file_and_reason(self):
        request = [dict(id="drill_c023", lang="en")]
        line = ("CueDrillText CueDrill-drill_c023-en.json fallback: "
                "TutorialFigures/drill_c023_manual01_s01.heic: Error Domain=NSCocoaErrorDomain Code=260 文件不存在")
        verify_diagnostics("missing-image", request, [line])
        for bad in (line.replace("260", "2600"), line.replace("s01", "s02")):
            with self.assertRaises(ValueError):
                verify_diagnostics("missing-image", request, [bad])

    def test_wrong_translation_in_cache_cannot_pass_as_recovery(self):
        for replacement in ("revisit drill_c069 en translated 20 drill_c069-zh-Hant",
                            "revisit drill_c069 en fallback 20 drill_c069-en",
                            "revisit drill_c069 en translated 19 drill_c069-en"):
            with self.assertRaises(ValueError):
                verify("restored", self.requests, self.valid[:4] + [replacement] + self.valid[5:])

    def test_language_failures_are_isolated(self):
        for scenario, failed in (("no-english", "en"), ("wrong-packets", "zh-Hant")):
            partial = [line.replace("translated", "fallback") if line.split()[2] == failed else line
                       for line in self.valid]
            self.assertEqual(verify(scenario, self.requests, partial)["first", "fallback"], 2)
            with self.assertRaises(ValueError):
                verify(scenario, self.requests, self.valid)
            with self.assertRaises(ValueError):
                verify(scenario, self.requests, [line.replace("translated", "fallback") for line in partial])

    def test_independent_pilot_paths_and_broken_index(self):
        self.assertEqual(packet_name("plan_beginner", "en"), "CuePlan-en.json")
        self.assertEqual(packet_name("plan_accuracy", "zh-Hant"), "CuePlan-plan_accuracy-zh-Hant.json")
        self.assertEqual(expected("bad-index", "plan_beginner", "en"), "translated")
        self.assertEqual(expected("bad-index", "plan_accuracy", "en"), "unregistered")
        self.assertEqual(expected("bad-index", "drill_c069", "en"), "fallback")
        for scenario in ("healthy", "restored"):
            self.assertIn(scenario, SCENARIOS)
            self.assertEqual(expected(scenario, "plan_accuracy", "en"), "translated")

    def test_damage_must_be_limited_to_the_affected_drill(self):
        for lang in ("en", "zh-Hant"):
            self.assertEqual(expected("missing-image", "drill_c023", lang), "fallback")
            self.assertEqual(expected("missing-image", "drill_c022", lang), "translated")
            self.assertEqual(expected("old-source", "drill_c022", lang), "fallback")
            self.assertEqual(expected("old-source", "plan_fullskill", lang), "fallback")
            self.assertEqual(expected("old-source", "drill_c023", lang), "translated")
