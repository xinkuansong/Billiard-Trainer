import unittest
from content import PILOT
from export_figures import NEXT_DRILLS
from reference_candidates import applicable, project


class ReferenceCandidatesTests(unittest.TestCase):
    def test_next_drills_require_search_aliases_without_activating_the_targets(self):
        enabled = set(PILOT) | set(NEXT_DRILLS)
        result = project(enabled)
        self.assertEqual(result["activeLinks"], 12)
        self.assertEqual({(row["target"], row["locale"], row["term"]) for row in result["searchOnly"]}, {
            ("drill_c014", "zh-Hant", "定桿距離階梯"),
            ("drill_c016", "en", "Short Follow and Draw"),
            ("drill_c016", "zh-Hant", "短跟與短拉"),
        })

    def test_reference_requires_both_revisions_and_the_named_target(self):
        row = dict(origin="a", target="b", term="Short Follow and Draw", packetSHA256="v2", targetSHA256="v3")
        self.assertTrue(applicable(row, {"a"}, "v2", "Try Short Follow and Draw.", "v3"))
        for enabled, digest, field, target_revision in [
                (set(), "v2", row["term"], "v3"), ({"a", "b"}, "v2", row["term"], "v3"),
                ({"a"}, "v1", row["term"], "v3"), ({"a"}, "v2", row["term"], "v4"),
                ({"a"}, "v2", "Short Follow and Drawing", "v3")]:
            self.assertFalse(applicable(row, enabled, digest, field, target_revision))
