import csv
import json
from hashlib import sha256
import tempfile
import unittest
from pathlib import Path

from check_pilot_bundle import check_registered_drill, check_display_fields
from content import ROOT, PILOT, SOURCES, fields, validate
from review_content import checks, PILOT as LESSON_DRILLS


class PilotContentTests(unittest.TestCase):
    def setUp(self):
        self.identifier = "drill_c010"
        path, sha = SOURCES[self.identifier]
        self.source = path.read_bytes()
        self.table = fields(self.identifier, self.source)
        self.packet = dict(schema=1, id=self.identifier, sourceSHA256=sha, language="en", strings=self.table)

    def check(self, packet):
        return validate(self.identifier, "en", json.dumps(packet))

    def test_unreadable_translation_rejected_before_review_and_in_bundle(self):
        for bad in ["\ufeff", "\u0301", "\u200b", "\u3164", "\uffa0", "\u2800", "\ud801",
                    "A\u202e12", "8\u2067left\u2069", "A\ufffd", "A\ufffc", "A\x0b", "A\x85"]:
            with self.subTest(value=ascii(bad)):
                self.table["nameZh"] = bad
                with self.assertRaisesRegex(ValueError, "drill_c010/en: .*nameZh"):
                    self.check(self.packet)
                with self.assertRaisesRegex(ValueError, "CueDrill-drill_c010-en.json/nameZh"):
                    check_display_fields("CueDrill-drill_c010-en.json", self.table)

    def test_authored_text_preserves_spacing_and_emoji_verbatim(self):
        for valid in ["e\u0301", "3\u202f°", "球\n桿", "A\r\nB\tC", "👩‍🦽", "❤️", "🎱"]:
            self.table["nameZh"] = valid
            self.assertEqual(self.check(self.packet)["nameZh"], valid)

    def test_debug_drills_reject_unregistered_caption_changes(self):
        for path in (ROOT / "CuePhys/Resources/LanguagePilot").glob("CueDrill-*.json"):
            check_registered_drill(ROOT, path)
            with self.subTest(packet=path.name), tempfile.TemporaryDirectory() as directory:
                altered = Path(directory) / path.name
                packet = json.loads(path.read_bytes())
                key = next((key for key in packet["strings"] if key.endswith("/caption")), "nameZh")
                packet["strings"][key] += "!"
                altered.write_text(json.dumps(packet, ensure_ascii=False))
                with self.assertRaises(AssertionError):
                    check_registered_drill(ROOT, altered)

    def test_shot_captions_use_geometric_cut_not_post_contact_measurements(self):
        drafts = Path(__file__).resolve().parent / "drafts"
        resources = ROOT / "CuePhys/Resources"
        checked = 0
        for drill, (source, _) in SOURCES.items():
            if not drill.startswith("drill_"):
                continue
            original = fields(drill, source.read_bytes())
            angles = {key: value for key, value in original.items()
                      if key.endswith("/caption") and "瞄准角约" in value}
            if not angles:
                continue
            packets = {}
            for language in ("zh-Hant", "en"):
                packet = json.loads((drafts / language / (drill + ".json")).read_bytes())["strings"]
                packets[language] = packet
                if drill in PILOT:
                    shipped = resources / f"LanguagePilot/CueDrill-{drill}-{language}.json"
                    self.assertEqual(json.loads(shipped.read_bytes())["strings"], packet)
            boards = {}
            for key, source_text in angles.items():
                with self.subTest(drill=drill, key=key):
                    _, formation, image, _ = key.split("/")
                    if formation not in boards:
                        board, = (resources / "DrillBoards").glob(f"{drill}__{formation}-*.json")
                        boards[formation] = json.loads(board.read_bytes())["steps"]
                    number = int(image.rsplit("_s", 1)[1])
                    self.assertGreater(number, 0)
                    step = boards[formation][number - 1]
                    angle = step["analysis"]["aim"]["aimAngleDegrees"]
                    self.assertTrue(0 <= angle <= 90)
                    self.assertEqual(source_text, f"第{number}杆：瞄准角约 {angle:.1f}°")
                    self.assertEqual(packets["zh-Hant"][key], f"第 {number} 桿 · 切角約 {angle:.1f}°")
                    self.assertEqual(packets["en"][key], f"Shot {number} · Cut angle ≈ {angle:.1f}°")
                    checked += 1
        self.assertEqual(checked, 557)

    def test_structures_and_complete_tables(self):
        for identifier in PILOT:
            path, sha = SOURCES[identifier]
            table = fields(identifier, path.read_bytes())
            with self.subTest(identifier=identifier):
                if identifier == "plan_beginner":
                    self.assertIn("plan_beginner.stage03.lesson01/title", table)
                if identifier == "drill_c001":
                    self.assertTrue(any("/items/" in key for key in table))
                if identifier == "drill_c076":
                    for token in ("manual01", "manual02"):
                        self.assertIn(f"tutorial/{token}/drill_c076_{token}_s01/title", table)
                for language in ("zh-Hant", "en"):
                    packet = dict(schema=1, id=identifier, sourceSHA256=sha, language=language, strings=table)
                    self.assertEqual(validate(identifier, language, json.dumps(packet)), table)

    def test_drafts_match_sources(self):
        drafts = Path(__file__).parent / "drafts"
        lessons = {identifier: checks(identifier, drafts)[0] for identifier in LESSON_DRILLS}
        for identifier, size in (("drill_c001", 34), ("drill_c010", 36)):
            for language in ("zh-Hant", "en"):
                self.assertEqual(len(lessons[identifier][language]), size)
                packed = ROOT / "CuePhys/Resources/LanguagePilot" / f"CueDrill-{identifier}-{language}.json"
                self.assertEqual((drafts / language / (identifier + ".json")).read_bytes(), packed.read_bytes())
        for language in ("zh-Hant", "en"):
            data = (drafts / language / "drill_c076.json").read_bytes()
            self.assertEqual(len(validate("drill_c076", language, data)), 120)
            packed = ROOT / "CuePhys/Resources/LanguagePilot" / f"CueDrill-drill_c076-{language}.json"
            self.assertEqual(data, packed.read_bytes())
        plans = {lang: validate("plan_beginner", lang, (drafts / lang / "plan_beginner.json").read_bytes())
                 for lang in ("en", "zh-Hant")}
        for language in plans:
            self.assertEqual((drafts / language / "plan_beginner.json").read_bytes(),
                             (ROOT / "CuePhys/Resources/LanguagePilot" / f"CuePlan-{language}.json").read_bytes())
        ui = json.loads((ROOT / "CuePhys/Core/Localization/CueLanguagePilot.json").read_bytes())
        seen = set()
        with (drafts / "C00.tsv").open(encoding="utf-8") as stream:
            for row in csv.DictReader(stream, delimiter="\t"):
                identifier = row["id"]
                source = fields(identifier, SOURCES[identifier][0].read_bytes())
                token = row["球形"]
                key = (f"tutorial/{token}/" if token else "") + row["字段"]
                self.assertIn(key, source)
                self.assertNotIn((identifier, key), seen)
                seen.add((identifier, key))
                for language, plan in plans.items():
                    self.assertTrue(row[language].strip())
                    self.assertEqual(row[language], lessons[identifier][language][key])
                    if key == "nameZh":
                        self.assertEqual(row[language], ui[language][{"drill_c001":"halfTableStraight", "drill_c010":"stopShots"}[identifier]])
                    if identifier == "drill_c010" and key == "nameZh":
                        self.assertEqual(row[language], plan["plan_beginner.stage03.lesson01/title"])
        self.assertTrue({("drill_c001", "nameZh"), ("drill_c010", "nameZh")} <= seen)

    def test_c03_direction_belongs_to_the_success_criterion_only(self):
        from review_content import direction_pairs
        records, _, images = checks("drill_c011", Path(__file__).parent / "drafts")
        self.assertNotIn("drill_c011", LESSON_DRILLS)
        self.assertEqual(len(images), 6)
        horizontal = direction_pairs("drill_c011", records)
        for code in records:
            self.assertEqual(set(horizontal[code]), {"standardCriteria"})
            pocket = "top left corner pocket" if code == "en" else "左上角袋"
            self.assertIn(pocket, horizontal[code]["standardCriteria"])
            self.assertNotIn(pocket, records[code]["standardCriteria"])
            for number in range(1, 6):
                key = f"tutorial/manual01/drill_c011_s{number:02d}/title"
                self.assertIn("bottom left" if code == "en" else "左下角袋", records[code][key])

    def test_pilot_figure_identity(self):
        resources = ROOT / "CuePhys/Resources"
        data = json.loads((resources / "LanguagePilot/CueTutorialFigures.json").read_bytes())
        expected = set()
        for drill, order in LESSON_DRILLS.items():
            initial = drill + "_initial"
            expected.add(initial)
            for n in range(1, len(order) + 1):
                expected.add(f"{drill}_s{n:02d}")
        for token in ("manual01", "manual02"):
            expected.add(f"drill_c076_{token}_initial")
            expected.update(f"drill_c076_{token}_s{n:02d}" for n in range(1, 15))
        self.assertEqual({name for name in data if name.startswith(("drill_c001_", "drill_c010_", "drill_c076_"))}, expected)
        self.assertEqual(set(data), {p.stem for p in (resources / "TutorialFigures").glob("*.heic")})
        for name, record in data.items():
            with self.subTest(name=name):
                published = resources / "TutorialFigures" / (name + ".heic")
                self.assertEqual(record["original"], sha256(published.read_bytes()).hexdigest())
                self.assertEqual(record["shot"], not name.endswith("_initial"))
                self.assertEqual(record["original"] != record["scene"], record["shot"])
                self.assertRegex(record["scene"], "^[0-9a-f]{64}$")

    def test_shot_number_cannot_stand_in_for_target_or_angle(self):
        drafts = Path(__file__).parent / "drafts"
        with tempfile.TemporaryDirectory() as tmp:
            dest = Path(tmp)
            for code in ("zh-Hant", "en"):
                (dest / code).mkdir()
                (dest / code / "drill_c001.json").write_bytes((drafts / code / "drill_c001.json").read_bytes())
            en = dest / "en/drill_c001.json"
            original = en.read_text()
            for old, new in [("Shot 1 · 1 ball", "Shot 1 · 8 ball"), ("0.2°", "10.2°"),
                             ("bottom left corner pocket", "top left corner pocket")]:
                self.assertIn(old, original)
                en.write_text(original.replace(old, new, 1))
                with self.subTest(new=new), self.assertRaises(AssertionError):
                    checks("drill_c001", dest)

    def test_section_drift(self):
        for mutation in ("insert", "delete", "reorder"):
            obj = json.loads(self.source)
            sections = obj["tutorial"]["sections"]
            if mutation == "insert":
                sections.insert(1, sections[0])
            elif mutation == "delete":
                sections.pop(0)
            else:
                sections.reverse()
            with self.subTest(mutation=mutation), self.assertRaisesRegex(ValueError, "revision"):
                fields(self.identifier, json.dumps(obj).encode())

    def test_identity_and_allowed_fields(self):
        for key, invalid in [("id", "drill_c001"), ("language", "zh-Hant"), ("sourceSHA256", "old"),
                             ("schema", 2), ("sets", {})]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.check({**self.packet, key: invalid})
        for name in ("dose", "params", "sets", "image", "shotIntent", "isPremium", "drillId"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, name):
                self.check({**self.packet, "strings": {**self.table, name: "1"}})
        self.table.pop("description")
        with self.assertRaisesRegex(ValueError, "description"):
            self.check(self.packet)
        self.table["description"] = " "
        with self.assertRaisesRegex(ValueError, "description"):
            self.check(self.packet)

    def test_duplicate_and_missing_figure(self):
        with self.assertRaisesRegex(ValueError, "duplicate"):
            validate(self.identifier, "en", '{"strings":{"title":"a","title":"b"}}')
        with tempfile.TemporaryDirectory() as directory, self.assertRaisesRegex(ValueError, "drill_c010_initial"):
            fields(self.identifier, self.source, Path(directory))


if __name__ == "__main__":
    unittest.main()
