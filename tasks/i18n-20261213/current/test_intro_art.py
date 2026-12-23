"""Geometry guards for shared onboarding art. Keep the native screenshot check as well."""
from hashlib import sha256
from pathlib import Path
import json
import re
import unittest

from content import ROOT
from check_intro_inputs import expected, verify
from check_intro_labels import CHAPTERS, check_page, languages


RESOURCES = ROOT / "CuePhys/Resources"
PRESENTATION = ROOT / "CuePhys/Features/Profile/Views/IntroPresentation.swift"


class IntroIllustrationTests(unittest.TestCase):
    def test_screenshot_snapshot_matches_film_poster_copy_and_presentation(self):
        inputs = expected(ROOT)
        manifest = {"files": {path: {"sha256": digest} for path, digest in inputs.items()}}
        encoded = json.dumps(manifest, sort_keys=True, separators=(",", ":")).encode()
        manifest["snapshot_id"] = sha256(encoded).hexdigest()
        self.assertEqual(verify(manifest, inputs), len(inputs))
        for name in ("06.mp4", "06-zh-Hant.mp4", "06-en.mp4", "06-en.jpg", "01.jpg",
                     "IntroPresentation.swift", "OnboardingView.swift", "BrandPresentation.swift",
                     "CueLanguage.swift", "CueLanguagePilot.json"):
            path, = [p for p in inputs if p.endswith(name)]
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "new screenshots required"):
                verify(manifest, {**inputs, path: "f" * 64})
        manifest["files"].pop(path)
        with self.assertRaisesRegex(ValueError, "digest mismatch"):
            verify(manifest, inputs)

    def test_recheck_label_placement_when_the_backdrop_changes(self):
        for asset, digest in {
            "IntroAim": "1e5496c69483f1dfb7b83325968c4f296942e6aec52c3b1e9b8bac31eb5ca22b",
            "IntroSeparation": "3927a83bebab8799bf813f64a8b4757307ff8859940ed1231a0ffeb40ec8c6b0"
        }.items():
            image = RESOURCES / "Assets.xcassets" / (asset + ".imageset") / "art.png"
            self.assertEqual(sha256(image.read_bytes()).hexdigest(), digest, asset)

    def test_aim_and_separation_captions_identify_their_own_lines(self):
        loc = ROOT / "CuePhys/Core/Localization"
        tables = json.loads((loc / "CueLanguagePilot.json").read_bytes())
        tables["zh-Hans"] = dict(re.findall(r'case \.(intro\w+Caption): return "([^"]+)"',
                                            (loc / "CueLanguage.swift").read_text()))
        for language, dashed, pocket, black, side in [
            ("zh-Hans", "虚线", "左上角袋", "黑色虚线", "右侧中袋"),
            ("zh-Hant", "虛線", "左上角袋", "黑色虛線", "右側中袋"),
            ("en", "dashed", "top left corner pocket", "dashed black", "right side pocket")
        ]:
            with self.subTest(language=language):
                aim = tables[language]["introAimCaption"].lower()
                separation = tables[language]["introSeparationCaption"].lower()
                self.assertNotIn("black" if language == "en" else "黑", aim)
                for word in (dashed, pocket, "30°"):
                    self.assertIn(word, aim)
                self.assertIn(black, separation)
                self.assertIn(side, separation)

    def test_current_film_order_and_text_match_the_scene(self):
        source = PRESENTATION.with_name("OnboardingView.swift").read_text()
        if "BrandFilm(name: filmName" not in source:
            self.check_legacy_geometry()
            return
        rows = re.findall(r"Chapter\(topic: \.intro(\w+), title: \.introFilm(\w+)Title, body: \.introFilm(\w+)Body\)", source)
        self.assertEqual(rows, [(name, name, name) for name in CHAPTERS])
        captions = languages()
        for code, table in captions.items():
            for name, balls in zip(CHAPTERS, [["1"], ["3"], [], ["5", "9"], ["13", "14"], []]):
                self.assertEqual(re.findall(r"\d+", table["introFilm" + name + "Body"]), balls, (code, name))
        self.assertIn("碰庫", captions["zh-Hant"]["introFilmSpinBody"])
        self.assertIn("兩庫", captions["zh-Hant"]["introFilmPositionBody"])
        self.assertIn("two rails", captions["en"]["introFilmPositionBody"])
        inputs = expected(ROOT)
        for ext in (".jpg", ".mp4"):
            digests = {value for name, value in inputs.items() if Path(name).name.startswith("06") and name.endswith(ext)}
            self.assertEqual(len(digests), 3)

    def test_current_film_tree_rejects_mixed_copy_and_clipping(self):
        table = languages()["en"]
        elements = [("title.0", "introFilmAimTitle", 200), ("image.0", "introFilmAimTitle", 60),
                    ("skip", "introSkipTour", 10), ("message.0", "introFilmAimBody", 260),
                    ("continue", "introContinue", 360)]
        tree = "Window (Main), {{0, 0}, {390, 844}}\n" + "\n".join(
            "  StaticText, {{20, %d}, {350, 44}}, identifier: 'onboarding.%s', label: '%s'" % (y, key, table[field])
            for key, field, y in elements)
        check_page(tree, table, 0, False, film=True, code="en")
        for bad in [tree.replace(table["introFilmAimBody"], "简中"), tree.replace("260", "340")]:
            with self.assertRaises(ValueError):
                check_page(bad, table, 0, False, film=True, code="en")

    def check_legacy_geometry(self):
        # Measured in the cropped 370-point source illustration, before window fitting.
        source = PRESENTATION.read_text().split("@ViewBuilder private var illustration:", 1)[1]
        boxes = [
            {"sceneObjectLine": (105, 127, 124, 135), "settingsAimLine": (207, 176, 241, 188)},
            {"sceneTipHigh": (34, 20, 46, 33), "sceneTipLow": (323, 20, 335, 33),
             "settingsAimLine": (130, 148, 159, 158), "sceneObjectLine": (239, 154, 270, 165)}
        ]
        # IntroAim 1122 × 1216, cropped at y = 56.0606 on the 370 pt canvas.
        # Protect the pocket, descending line, 30° and the balls on this backdrop.
        self.assertIn('crop("IntroAim", width: 370, height: 344.9376, imageWidth: 370, '
                      'imageHeight: 400.9982, y: -56.0606)', source)
        clear = [[(54, 119, 83, 129), (75, 127, 99, 138), (99, 136, 165, 161),
                  (123, 154, 139, 164), (165, 144, 194, 169), (170, 190, 199, 222)],
                 [(52, 9, 314, 43), (186, 178, 207, 196), (222, 203, 252, 219)]]
        for page, labels in enumerate(boxes):
            fragment = source.split(f"case {page}:", 1)[1].split(f"case {page + 1}:", 1)[0]
            found = re.findall(r"legend\(\.(\w+), x: ([\d.]+), y: ([\d.]+), width: ([\d.]+)\)", fragment)
            self.assertCountEqual([row[0] for row in found], labels.keys())
            for key, x, y, width in found:
                x, y, width = map(float, (x, y, width))
                x0, x1 = x - width / 2, x + width / 2
                y0, y1 = y - 10, y + 10
                a, b, c, d = labels[key]
                self.assertTrue(0 <= x0 <= a < c <= x1 <= 370 and y0 <= b < d <= y1, key)
                for left, top, right, bottom in clear[page]:
                    self.assertTrue(x1 <= left or x0 >= right or y1 <= top or y0 >= bottom,
                                    (key, (x0, y0, x1, y1), (left, top, right, bottom)))

    def test_plan_examples_still_agree_with_the_caption(self):
        for plan in ["plan_beginner", "plan_accuracy"]:
            stages = json.loads((RESOURCES / "Plans" / (plan + ".json")).read_bytes())["stages"]
            self.assertEqual(len(stages), 3)
            self.assertEqual(sum(len(stage["lessons"]) for stage in stages), 9)
        for language in ["en", "zh-Hant"]:
            catalog = json.loads((ROOT / "CuePhys/Core/Localization/CueLanguagePilot.json").read_bytes())
            self.assertEqual(re.findall(r"\d+", catalog[language]["introPlansCaption"]), ["3", "9", "1", "75", "12", "15", "80"] if language == "en" else ["3", "9", "1", "75", "15", "12", "80"])
