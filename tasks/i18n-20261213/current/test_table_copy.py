"""Verify shared control and scene strings, source bindings and stable orientations."""
from collections import defaultdict
import csv
import json
from pathlib import Path
import re
from string import Formatter
import unittest

from content import ROOT, unique
from layout_copy import check

HERE = Path(__file__).parent / "table-copy"
LOCALES = ("zh-Hans", "zh-Hant", "en")


def read(name):
    with (HERE / (name + ".tsv")).open(newline="") as file:
        return list(csv.DictReader(file, delimiter="\t"))


class TableCopyTests(unittest.TestCase):
    def test_first_person_hint_uses_the_button_availability(self):
        source = (ROOT / "CuePhys/Core/Components/BTShotInstrumentColumn.swift").read_text()
        button = source.split('id: "shotCamera.firstPerson"', 1)[1].split(
            ".accessibilityElement(", 1)[0]
        self.assertIn("var permitsFirstPerson: Bool { !observationOnly && firstPersonAvailable }", source)
        self.assertIn(".disabled(temporaryTopDownActive || !permitsFirstPerson)", button)
        # Temporary overhead view disables the button without claiming the camera is missing.
        self.assertIn('.accessibilityHint(permitsFirstPerson ? "" : language.text(.tableUnavailableView))', button)

    def test_practice_alerts_reach_both_translations(self):
        # The models supply Chinese sentences. A punctuation change can silently
        # miss the display lookup even when the two catalogs have identical keys.
        features = ROOT / "CuePhys/Features"
        localization = ROOT / "CuePhys/Core/Localization"
        pilot = json.loads((localization / "CueLanguagePilot.json").read_bytes(),
                           object_pairs_hook=unique)
        simplified = dict(re.findall(r'case \.(\w+): return "([^"\n]+)"',
                                     (localization / "CueLanguage.swift").read_text()))

        def source(feature, suffix):
            return (features / feature / f"{feature}{suffix}.swift").read_text()

        def notices(model):
            return set(re.findall(r'\bmessage\s*=\s*(?:limiter\.quotaError\s*\?\?\s*)?"([^"\n]+)"', model))

        quota = set(re.findall(r'\bquotaError\s*=\s*"([^"\n]+)"',
                               (features / "AngleTraining/AngleUsageLimiter.swift").read_text()))
        self.assertIn("暂时无法更新练习次数，请重试。", quota)

        def check_mapping(messages, mapping):
            self.assertFalse(messages - mapping.keys(), messages - mapping.keys())
            for message in messages:
                key = mapping[message]
                for locale in ("zh-Hant", "en"):
                    value = pilot[locale][key]
                    self.assertTrue(value.strip(), (locale, key))
                    if locale == "en":
                        self.assertNotRegex(value, "[一-鿿]", key)

        def cases(feature, method):
            body = source(feature, "View").split(f"func {method}(", 1)[1].split("default:", 1)[0]
            return dict(re.findall(r'case "([^"\n]+)": return text\(\.(\w+)\)', body))

        self.assertIn("default: return positionMessage(source)", source("AccuracyPractice", "View"))
        shot = cases("TwoBallPractice", "positionMessage") | cases("AccuracyPractice", "shotPracticeMessage")
        for feature in ("AccuracyPractice", "SeparationPractice"):
            self.assertIn('language.shotPracticeMessage(vm.message ?? "")', source(feature, "View"))
            messages = notices(source(feature, "ViewModel"))
            self.assertIn("账号已切换，请重新开始练习。", messages)
            if feature == "SeparationPractice":
                self.assertIn("本题的轨迹记录过大，请调整打点或力度后重试；尚未扣除题数。", messages)
                self.assertIn("未能保存本杆，请重试保存；尚未扣除题数。", messages)
            check_mapping(messages | quota, shot)

        view = source("SpatialQuiz", "View")
        self.assertIn('language.spatialQuizMessage(vm.message ?? "")', view)
        keys = re.findall(r'\.(\w+)', view.split("static let spatialQuizKeys:", 1)[1]
                          .split("let keys: [Key] = [", 1)[1].split("]", 1)[0])
        spatial = {simplified[key]: key for key in keys}
        self.assertEqual(len(spatial), len(keys))
        model = source("SpatialQuiz", "ViewModel")
        messages = notices(model + "\n" + source("SpatialQuiz", "Session"))
        messages.update(re.findall(r'\breport\([^\n]*?\btext:\s*"([^"\n]+)"', model))
        messages.update(re.findall(r'\bcalculationUnconfirmed\([^\n]*?\bmessage:\s*"([^"\n]+)"', model))
        self.assertIn("本次成绩未能保存，请重试保存。", messages)
        self.assertIn("暂时无法开始练习，请重试。", messages)
        self.assertIn("本次击球数据未能确认，请重试计算", messages)
        check_mapping(messages | quota, spatial)

    def test_coverage_and_placeholders(self):
        pilot = json.loads((ROOT/"CuePhys/Core/Localization/CueLanguagePilot.json").read_bytes(),
                           object_pairs_hook=unique)
        layout = set(check())
        existing = set(pilot["en"])
        swift = (ROOT / "CuePhys/Core/Localization/CueLanguage.swift").read_text()
        # The angle history reader shares the first four bands with the exercise
        # picker. Its final 71–90° band remains separate from the 71–85° bank.
        shared = {"sceneAngle", "sceneAimPoint", "sceneStraightBand", "sceneSmallBand",
                  "sceneMediumBand", "sceneLargeBand"}
        drafts = {}
        for group in ("g4", "g6", "room", "consumers", "hud"):
            for row in read(group):
                key = row["key"]
                self.assertRegex(key, "^[a-z][a-zA-Z]+$")
                self.assertIn(key, existing)
                self.assertNotIn(key, layout)
                for lang in ("zh-Hant", "en"):
                    self.assertEqual(pilot[lang][key], row[lang].replace("\\n", "\n"))
                self.assertIn(f'case .{key}: return "{row["zh-Hans"]}"', swift)
                self.assertNotIn(key, drafts)
                drafts[key] = row
                fields = re.findall(r"{([a-zA-Z]+)}", row["zh-Hans"])
                example = {field: field + " {role} 3D" for field in fields}
                self.assertNotRegex(row["en"], "[一-鿿]")
                for lang in LOCALES:
                    text = row[lang]
                    self.assertTrue(text and text.strip() == text and text.isprintable(), key)
                    self.assertEqual([x for _, x, _, _ in Formatter().parse(text) if x is not None], fields, key)
                    self.assertEqual(text.count("{"), len(fields), key)
                    self.assertEqual(text.count("}"), len(fields), key)
                    self.assertEqual(text.count(r"\n"), row["zh-Hans"].count(r"\n"), key)
                    for value in example.values():
                        self.assertIn(value, text.format(**example), key)
        self.assertTrue(shared <= set(drafts))
        self.assertEqual(len(drafts), 244)
        files, used, orientations = {}, set(), defaultdict(list)
        refs = read("references") + read("hud-references")
        self.assertEqual(len(refs), 326)
        for row in refs:
            path = ROOT/row["path"]
            if path not in files:
                files[path] = {line.strip() for line in path.read_text().splitlines()}
            self.assertIn(row["source"], files[path], path)
            for key in row["keys"].split():
                if key in {"!材质识别", "!条件判定", "!调试", "!预览"}:
                    continue
                self.assertTrue(key in existing or key in drafts, key)
                used.add(key)
            if row["role"]:
                entry = drafts[row["keys"]]
                if "[" in row["role"]:
                    slots = re.findall(r"\.(scenePocket[A-Z][a-zA-Z]+)", row["source"])
                    self.assertEqual(len(slots), 6)
                    index = int(row["role"].split("[")[1][:-1])
                    self.assertEqual(slots[index], row["keys"])
                    orientations[row["role"].split("[")[0]].append(row["keys"].removeprefix("scenePocket"))
                else:
                    self.assertIn(entry["zh-Hans"], row["source"])
                if entry["key"].endswith("Band"):
                    for lang in LOCALES:
                        self.assertEqual(re.findall(r"\d+–\d+°", entry[lang]),
                                         re.findall(r"\d+–\d+°", entry["zh-Hans"]))
        self.assertEqual(set(drafts) - used, set())
        self.assertEqual(orientations["portrait"], ["BottomLeft", "TopLeft", "BottomRight", "TopRight", "Left", "Right"])
        self.assertEqual(orientations["landscape"], ["TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom"])


    def test_practice_control_copy(self):
        pilot = json.loads((ROOT/"CuePhys/Core/Localization/CueLanguagePilot.json").read_bytes(),
                           object_pairs_hook=unique)
        swift = (ROOT / "CuePhys/Core/Localization/CueLanguage.swift").read_text()
        controls = ROOT / "CuePhys/Core/Components"
        views = "\n".join((controls / (name + ".swift")).read_text() for name in
            ("BTDailyLimitGate", "BTFloatingIndicator", "PracticeRecoveryIssue", "BTTrainingSettingsResetSection"))
        with (HERE.parent / "practice-controls.tsv").open(newline="") as file:
            rows = list(csv.DictReader(file, delimiter="\t"))
        self.assertEqual(len({row["key"] for row in rows}), 17)
        for row in rows:
            key = row["key"]
            self.assertRegex(views, rf"\.{key}\b")
            self.assertIn(f'case .{key}: return "{row["zh-Hans"]}"', swift)
            for lang in ("en", "zh-Hant"):
                self.assertEqual(pilot[lang][key], row[lang])
                self.assertEqual(sorted(re.findall(r"{\w+}", row[lang])),
                                 sorted(re.findall(r"{\w+}", row["zh-Hans"])))

    def test_scene_and_multiball_settings_preserve_existing_line_breaks(self):
        base = ROOT / "CuePhys/Core/Localization"
        pilot = json.loads((base / "CueLanguagePilot.json").read_bytes(), object_pairs_hook=unique)
        swift = (base / "CueLanguage.swift").read_text()
        for lang, strings in pilot.items():
            for key, text in strings.items():
                self.assertNotIn(r"\n", text, (lang, key))
        keys = set()
        for name, expected in (("scene-settings.tsv", 78), ("multi-settings.tsv", 19),
                               ("multi-live.tsv", 69), ("position-live.tsv", 57),
                               ("contact-live.tsv", 39), ("table-window.tsv", 9),
                               ("practice-home.tsv", 105), ("rail-practice.tsv", 25),
                               ("snake-live.tsv", 22), ("defense-live.tsv", 60),
                               ("goals-reminders.tsv", 15), ("manual-training.tsv", 14),
                               ("recovery-banner.tsv", 6)):
            with (HERE.parent / name).open(newline="") as file:
                rows = list(csv.DictReader(file, delimiter="\t"))
            self.assertEqual(len(rows), expected)
            for row in rows:
                key = row["key"]
                self.assertNotIn(key, keys)
                keys.add(key)
                words = {lang: row[lang].replace(r"\n", "\n") for lang in LOCALES}
                original = json.dumps(words["zh-Hans"], ensure_ascii=False)
                self.assertIn(f"case .{key}: return {original}", swift)
                for lang in ("en", "zh-Hant"):
                    self.assertEqual(pilot[lang][key], words[lang], key)
                    self.assertEqual(words[lang].count("\n"), words["zh-Hans"].count("\n"), key)

    def test_free_play_uses_raw_messages_for_rulings(self):
        page = (ROOT / "CuePhys/Features/PositionPlay/Views/FreePlayView.swift").read_text()
        callback = page.split("vm.onShotSettled = {", 1)[1].split("extension CueLanguage", 1)[0]
        self.assertIn('ruling.message != "继续击球"', callback)
        self.assertNotIn("layoutLanguage", callback)
        self.assertIn("dailyController.scoreNotice == score.text", page)
        self.assertIn("if let editor { return editor.title }", page)

    def test_live_keys_reach_their_own_pages(self):
        features = ROOT / "CuePhys/Features"
        free = "PositionPlay/Views/FreePlayView"
        paths = {
            "contact-live": ["KBallPractice/KBallPracticeView", "KBallPractice/KBallPracticeSettings"],
            "position-live": ["TwoBallPractice/TwoBallPracticeView", "ThreeBallPractice/ThreeBallPracticeView"],
            "multi-live": ["MultiBallPractice/MultiBallPracticeController", free, "TwoBallPractice/TwoBallPracticeView"],
            "practice-home": ["AngleTraining/Views/AngleHomeView"],
            "rail-practice": [project + "Practice/" + project + "Practice" + screen
                              for project in ("Bank", "Kick") for screen in ("Settings", "View")],
            "snake-live": ["SnakePractice/SnakePracticeView", free],
            "defense-live": ["DefensePractice/DefensePracticeView", "DefensePractice/DefensePracticeSettings"],
            "history-simulation": ["History/Views/HistorySummaryRow"],
            "goals-reminders": ["Profile/Views/TrainingGoalView", "Training/Views/Utilities/TrainingReminderView",
                                "../Data/Services/TrainingReminderScheduler"],
            "manual-training": ["Training/Views/Utilities/ManualTrainingView"],
            "dynamic-angle": ["AngleTraining/Views/AngleDynamicView"],
            "geometric-quiz": ["AngleTraining/Views/GeometricAngleQuizView", "AngleTraining/Views/NumericKeypadHUD"],
            "tryout-live": ["PositionPlay/Views/DrillTryoutBrief", "PositionPlay/ViewModels/PositionPlayViewModel", free],
            "planning-live": ["PositionPlay/Views/PlanThreeView", "PositionPlay/Views/SiluTrainerView", "PositionPlay/ViewModels/PlanThreeViewModel", "AngleTraining/Views/SolverStageChrome"],
            "rail-solvers": ["AngleTraining/Views/" + view for view in ("BankShotView", "DiamondSystemView", "SolverStageChrome")],
            "aiming-feel": ["AngleTraining/Views/BallFeelView"],
            "aiming-adjustments": ["AngleTraining/Views/AimingCorrectionView", "AngleTraining/LearnControlStrip"],
            "spin-atlas": ["AngleTraining/Views/CushionEnglishAtlasView", "AngleTraining/Views/SeparationAngleAtlasView"],
            "aim-methods": ["AngleTraining/Views/AimingMethodsView"],
            "aim-chart": ["AngleTraining/Views/ContactPointTableView", "AngleTraining/Views/AimingPrincipleView"],
            "ghost-aim": ["AngleTraining/Views/AimPointTrainingView"],
            "scene-aiming": ["AngleTraining/Views/" + view for view in ("SceneTrainingSettings", "SceneAimingView", "AimPointSceneTrainingView")],
            "theory-spin": ["AngleTraining/Theory/TheoryT03View", "AngleTraining/Theory/TheoryT09View", "AngleTraining/Views/SpinAndEnglishView"],
            "theory-10": ["AngleTraining/Theory/TheoryT10View"],
            "theory-08": ["AngleTraining/Theory/TheoryT08View"],
            "theory-patterns": ["AngleTraining/Theory/TheoryT0" + n + "View" for n in ("5","6","7")],
            "theory-routine": ["AngleTraining/Theory/TheoryFlowView", "AngleTraining/Theory/TheoryQuickRefView"],
            "theory-cut": ["AngleTraining/LearnControlStrip", "AngleTraining/Theory/TheoryT01View", "AngleTraining/Theory/TheoryT02View"],
            "photo-layout": ["BallExtraction/Views/BallExtractionView"],
            "formation": ["CustomFormationPractice/CustomFormationPracticeView"],
            "formation-errors": ["CustomFormationPractice/CustomFormationPracticeView"],
            "composer": ["PositionPlay/Views/PositionPlayComposerView"],
            "theory-index": ["AngleTraining/Theory/TheoryIndexView"],
            "theory-links": ["AngleTraining/Theory/" + name for name in (
                "TheoryPageChrome", "TheoryFlowView", "TheoryQuickRefView",
                *(f"TheoryT{n:02}View" for n in range(1, 11) if n != 4))],
            "theory-speeds": ["AngleTraining/Theory/TheoryPageChrome", "AngleTraining/Theory/TheoryT04View"],
            "board-recovery": ["../Core/PositionPlay/BoardMemory"],
            "selection-notices": [free],
            "free-controls": [free],
            "free-readings": [free],
            "daily-rules": [free, "PositionPlay/Views/DailyHUDPanel", "PositionPlay/Views/DailyTemplateHeader", "../Core/Rack/BreakFlowRunner"],
            "tutorial-nav": ["DrillLibrary/Views/DrillTutorialView"],
            "accuracy-practice": ["AccuracyPractice/AccuracyPracticeView", "PocketTolerance/PocketToleranceView", "SeparationPractice/SeparationPracticeView"],
            "spatial-practice": ["SpatialPractice/SpatialPracticeView", "SpatialQuiz/SpatialQuizView", "SpatialQuiz/SpatialQuizSettings"],
            "recovery-banner": ["../App/RootView", "../App/MainTabView", "AngleTraining/Views/AngleSaveErrorBanner"],
            "table-window": [free, "PositionPlay/Views/DailySpinTransparencyPanel"],
        }
        for name, files in paths.items():
            views = "\n".join((features / (f + ".swift")).read_text() for f in files)
            references = set(re.findall(r"\.([a-zA-Z][a-zA-Z0-9_]*)\b", views))
            with (HERE.parent / (name + ".tsv")).open(newline="") as file:
                for row in csv.DictReader(file, delimiter="\t"):
                    key = row["key"]
                    self.assertIn(key, references, key)
                    fields = sorted(re.findall(r"{\w+}", row["zh-Hans"]))
                    for lang in ("zh-Hant", "en"):
                        self.assertEqual(sorted(re.findall(r"{\w+}", row[lang])), fields, (key, lang))
                    self.assertNotRegex(row["en"], "[一-鿿]", key)

    def test_running_and_reverse_match_rebound_angles_in_the_drawn_figure(self):
        from math import atan2
        source = (ROOT / "CuePhys/Features/AngleTraining/Views/SpinAndEnglishView.swift").read_text()
        figure = source.split("struct CushionEnglishFigure: View {", 1)[1]
        points = {name: (float(x), float(z)) for name, x, z in re.findall(
            r"let (\w+) = CGPoint\(x: ([-.\d]+), y: ([-.\d]+)\)", figure)}
        x0, z0 = points["impact"]

        def from_normal(name):
            x, z = points[name]
            self.assertGreater(x, x0)
            self.assertLess(z, z0)
            return atan2(x - x0, z0 - z)

        self.assertGreater(from_normal("running"), from_normal("noSpin"))
        self.assertGreater(from_normal("noSpin"), from_normal("reverse"))
        self.assertIn("let y = hit.y", figure)
        # Keep both coordinates tied to the projected endpoint. Only the caption
        # moves away from the line, with the clearance verified on the SE.
        for name, tag, x_offset, y_offset, label, spoken in [
            ("running", "aRun", " + 30", " + 12", "learnSpinOpens", "learnSpinWider"),
            ("reverse", "aRev", "", " - 14", "learnSpinCloses", "learnSpinNarrower"),
        ]:
            self.assertIn(f"let {tag} = proj.point(x: {name}.x, z: {name}.y)", figure)
            anchor = f"target: CGPoint(x: {tag}.x{x_offset}, y: {tag}.y{y_offset})"
            self.assertRegex(figure, re.escape(anchor) + rf"\) \{{\s*BTFigureTag\(text: language\.text\(\.{label}\),[^\n]*"
                             rf"\s*\.accessibilityLabel\(language\.text\(\.{spoken}\)\)")
