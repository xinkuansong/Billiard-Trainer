import json
from pathlib import Path
import tempfile
import unittest

from check_content_map import BOARDS, audit, check_board
from content import SOURCES, fields, tutorial_groups, validate


def drill(identifier):
    return json.loads(SOURCES[identifier][0].read_bytes())


class ContentMapTests(unittest.TestCase):
    def test_all_frozen_sources(self):
        result = audit()
        self.assertEqual(len(result["sources"]), 86)
        self.assertEqual(result["totals"], {
            "drillFields": 3620, "planFields": 368, "sections": 998,
            "boards": 92, "steps": 612, "images": 704, "rules": 3,
            "distinctDisplayID": 16, "nonDefaultSingleToken": 5,
        })
        for key, (path, sha) in SOURCES.items():
            with self.subTest(key=key):
                table = fields(key, path.read_bytes())
                # A source-language fixture checks the shape of a packet, never its translation.
                packet = dict(schema=1, id=key, sourceSHA256=sha, language="en", strings=table)
                self.assertEqual(validate(key, "en", json.dumps(packet)), table)

    def test_legacy_and_single_group_ids(self):
        for key, expected in [
            ("drill_c022", ["Snipaste_2026_06_02_00_19_36", "Snipaste_2026_06_02_00_22_05"]),
            ("drill_c024", ["manual01"]),
            ("drill_c063", ["Snipaste_2026_06_19_17_58_23"]),
            ("drill_c065", ["rules"]),
        ]:
            self.assertEqual([name for name, _ in tutorial_groups(key, drill(key))], expected)

    def test_swapped_duplicated_and_missing_series(self):
        key = "drill_c022"
        obj = drill(key)
        groups = obj["tutorial"]["formations"]
        groups.reverse()
        with self.assertRaisesRegex(ValueError, "order"):
            tutorial_groups(key, obj)
        groups[0] = groups[1]
        with self.assertRaisesRegex(ValueError, "order"):
            tutorial_groups(key, obj)
        obj = drill(key)
        row = next(s for s in obj["tutorial"]["formations"][0]["sections"] if s.get("image"))
        row["image"] = key + "_initial"
        with self.assertRaisesRegex(ValueError, "image series"):
            tutorial_groups(key, obj)

    def test_reject_wrong_board_or_changed_readout(self):
        key = "drill_c024"
        token, group = tutorial_groups(key, drill(key))[0]
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaisesRegex(ValueError, "unique board"):
                check_board(key, token, group, Path(tmp))
            board = next(BOARDS.glob(f"{key}__{token}-*.json"))
            data = json.loads(board.read_bytes())
            data["steps"][0]["shot"]["velocity"] += 0.1
            (Path(tmp) / board.name).write_text(json.dumps(data))
            with self.assertRaisesRegex(ValueError, "shot parameters"):
                check_board(key, token, group, Path(tmp))
