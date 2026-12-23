"""Run with python3 -B tasks/i18n-20261213/current/test_export_figures.py -v."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import export_figures as export
import figure_inputs


class FigureTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temporary = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temporary.cleanup)
        cls.root = Path(temporary.name)
        cls.candidate = cls.root / "candidate"
        cls.directory = cls.candidate / "TutorialFigures"
        cls.report = export.run(cls.candidate)
        cls.quality, cls.queue = export.inputs()
        cls.helper = cls.root / "verify"
        export.compile_helper(cls.helper)

    def test_frozen_batches_are_disjoint_and_keep_previous_inputs(self):
        groups = export.batches()
        self.assertEqual(groups["C00"], export.DRILLS)
        self.assertEqual(groups["C01-C02"], export.NEXT_DRILLS)
        self.assertEqual([len(group) for group in groups.values()], [2, 4, 11, 22, 22, 13])
        self.assertEqual(len(set().union(*groups.values())), 74)
        self.assertFalse(any("plan_" in name for group in groups.values() for name in group))

    def test_scenes_rehashed_after_swap_do_not_become_their_own_baseline(self):
        from check_figure_batches import verified_inventory
        self.assertEqual(verified_inventory("C00", self.candidate, export.DRILLS), self.report)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "changed"
            shutil.copytree(self.candidate, root)
            folder = root / "TutorialFigures"
            first, second = (folder / f"drill_c010_s0{n}.heic" for n in (4, 5))
            a, b = first.read_bytes(), second.read_bytes()
            self.assertNotEqual(a, b)
            first.write_bytes(b)
            second.write_bytes(a)
            with self.assertRaisesRegex(ValueError, "changed since verification"):
                verified_inventory("C00", root, export.DRILLS)
            report = export.inventory(folder, self.quality, self.queue)
            (root / "manifest.json").write_text(json.dumps(report))
            with self.assertRaisesRegex(ValueError, "independent master rebuild"):
                verified_inventory("C00", root, export.DRILLS)

    def test_reject_duplicate_drill_and_missing_batch(self):
        from check_figure_batches import reconcile
        with self.assertRaisesRegex(ValueError, "every batch"):
            reconcile({"C00": self.candidate})
        with self.assertRaisesRegex(ValueError, "duplicate figure"):
            export.inputs([export.DRILLS[0], export.DRILLS[0]])

    def test_rules_only_lessons_have_no_board_or_media(self):
        from content import SOURCES, tutorial_groups
        for name in ("drill_c065", "drill_c068", "drill_c070"):
            self.assertEqual(figure_inputs.collect(name, {}), {})
            obj = export.read_json(SOURCES[name][0])
            obj["tutorial"]["sections"][0]["image"] = "unexpected"
            with self.assertRaisesRegex(ValueError, "unexpected media in rules"):
                tutorial_groups(name, obj)

    def test_real_inventory_and_check(self):
        self.assertEqual(self.report, export.run(self.candidate, check=True))
        self.assertEqual(self.report["count"], 14)
        self.assertEqual(len(list(self.directory.iterdir())), 14)
        for filename, row in self.report["figures"].items():
            self.assertEqual(row["pixels"], [1440, 2560])
            if filename.endswith("_initial.heic"):
                self.assertEqual((self.directory / filename).read_bytes(),
                                 (export.FIGURES / filename).read_bytes())
            else:
                self.assertEqual(row["sourcePixels"], [1440, 2720])
                self.assertEqual(row["scenePixels"], [0, 0, 1440, 2560])
                self.assertEqual(row["layout"], "shot-with-footer-v1")
                self.assertNotEqual(row["publishedSHA256"], row["sha256"])

    def test_output_protection(self):
        for path in (self.candidate, export.MASTERS, export.FIGURES):
            with self.assertRaises(FileExistsError):
                export.run(path)
        link = self.root / "alias"
        link.symlink_to(export.FIGURES, target_is_directory=True)
        with self.assertRaisesRegex(ValueError, "output/"):
            export.run(link / "candidate")

    def test_publication_drift(self):
        for field, wrong in (("quality", 69), ("src_md5", "old"), ("src", "other.png"),
                             ("pixels", [1440, 2560]), ("outputLayout", "scene-only-v1"),
                             ("sha256", "0" * 64)):
            publication = export.read_json(export.PUBLICATION)
            publication["figures"]["drill_c001_s01.heic"][field] = wrong
            with self.subTest(field=field), patch.object(export, "read_json", return_value=publication):
                with self.assertRaisesRegex(ValueError, "drill_c001_s01"):
                    export.inputs()

    def test_reject_wrong_shot_and_missing_parameter(self):
        shadow = self.root / "shadow"
        boards = shadow / "DrillBoards"
        boards.mkdir(parents=True)
        (shadow / "DrillTutorials").symlink_to(export.MASTERS, target_is_directory=True)
        real, = (export.RESOURCES / "DrillBoards").glob("drill_c010__manual01-*.json")
        board = export.read_json(real)
        shot = board["steps"][3]["shot"]
        for mode in ("wrong", "missing"):
            if mode == "wrong":
                shot["velocity"] += 1
            else:
                del shot["velocity"]
            (boards / real.name).write_text(json.dumps(board))
            with self.subTest(mode=mode), patch.object(figure_inputs, "RESOURCES", shadow):
                with self.assertRaisesRegex((ValueError, KeyError), "drill_c010_s04|velocity"):
                    figure_inputs.collect("drill_c010", export.read_json(export.PUBLICATION))

    def test_reject_extra_and_missing_files(self):
        directory = self.root / "partial"
        directory.mkdir()
        (directory / "en.lproj").mkdir()
        with self.assertRaisesRegex(ValueError, "missing files.*drill_c010_s04.*en.lproj"):
            export.inventory(directory, self.quality, self.queue)

    def test_reject_replaced_initial(self):
        directory = self.root / "modified"
        shutil.copytree(self.directory, directory)
        shutil.copyfile(directory / "drill_c010_initial.heic", directory / "drill_c001_initial.heic")
        with self.assertRaisesRegex(ValueError, "byte-identical"):
            export.inventory(directory, self.quality, self.queue)

    def test_stale_manifest_same_source_and_quality(self):
        candidate = self.root / "stale"
        shutil.copytree(self.candidate, candidate)
        path = candidate / "manifest.json"
        path.write_text(path.read_text().replace("scene-only-v1", "shot-with-footer-v1", 1))
        with self.assertRaisesRegex(ValueError, "stale candidate"):
            export.run(candidate, check=True)

    def test_reject_old_heic_center_crop_and_wrong_type(self):
        directory = self.root / "wrong"
        directory.mkdir()
        stem = "drill_c010_s04"
        master = export.MASTERS / (stem + ".png")
        path = directory / (stem + ".heic")

        def reject(reason):
            result = subprocess.run([self.helper, "check", export.MASTERS, export.FIGURES,
                                     directory, str(self.quality), stem], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(reason, result.stderr)

        shutil.copyfile(export.FIGURES / path.name, path)
        reject("public.heic 1440x2560")
        path.unlink()
        subprocess.run(["sips", "-c", "2560", "1440", "-s", "format", "heic",
                        master, "--out", path], check=True)
        reject("best offset 80")
        shutil.copyfile(export.MASTERS / "drill_c010_initial.png", path)
        reject("public.heic 1440x2560")


if __name__ == "__main__":
    unittest.main()
