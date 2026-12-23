"""Compare candidate tables to the app's actual key registry and Debug reader."""
import json
from pathlib import Path
import unittest

from check_pilot_bundle import check_ui_packet

LOCAL = Path(__file__).resolve().parents[3] / "CuePhys/Core/Localization"


class UIPacketTests(unittest.TestCase):
    def setUp(self):
        self.tables = json.loads((LOCAL / "CueLanguagePilot.json").read_bytes())

    def verify(self):
        raw = json.dumps(self.tables, ensure_ascii=False).encode()
        return check_ui_packet(LOCAL, raw)

    def test_two_languages_can_agree_on_the_same_wrong_key(self):
        for table in self.tables.values():
            table["retiredRestKey"] = table.pop("restEnded")
        with self.assertRaises(ValueError) as error:
            self.verify()
        for code in self.tables:
            self.assertIn(f"{code}/restEnded: missing", str(error.exception))
            self.assertIn(f"{code}/retiredRestKey: unexpected", str(error.exception))

    def test_native_rejections_are_not_counted_as_available(self):
        self.tables["en"]["homeCompletedOther"] = "{index} drills completed"
        self.tables["zh-Hant"]["skipRest"] = "略過 {time} {time}"
        self.tables["zh-Hant"]["tutorialZoom"] = "縮放 ｛count｝%"
        self.tables["en"]["quizResult"] = "Your answer {guess} · Actual {actual}°"
        with self.assertRaises(ValueError) as error:
            self.verify()
        for key in ("en/homeCompletedOther", "zh-Hant/skipRest", "zh-Hant/tutorialZoom", "en/quizResult"):
            self.assertIn(key, str(error.exception))
        self.assertNotIn("zh-Hant/quizResult", str(error.exception))

    def test_order_and_normalizable_unit_spacing_are_valid(self):
        self.tables["en"]["homeCompletedOther"] = "Of {count} drills, {index} completed"
        self.tables["zh-Hant"]["quizResult"] = "你答了 {guess}\u00a0°，實際是 {actual}°"
        self.assertEqual(self.verify(), self.tables)
