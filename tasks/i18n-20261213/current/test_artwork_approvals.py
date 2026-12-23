"""Independent checkpoints for the two standalone bundle probes."""
import json
from pathlib import Path
import unittest

import check_pilot_bundle as pilot
import check_release_language as release

ROOT = Path(__file__).resolve().parents[3]


class ArtworkApprovals(unittest.TestCase):
    def test_both_probes_match_published_inventory(self):
        catalog = json.loads((ROOT / "content/tutorial-figures-manifest.json").read_bytes())
        originals = {k: v["sha256"] for k, v in catalog["figures"].items()}
        self.assertEqual(len(originals), 704)
        self.assertEqual(pilot.PUBLISHED_ART, release.PUBLISHED_ART)
        for probe in (pilot, release):
            self.assertEqual(probe.inventory_digest(originals), probe.PUBLISHED_ART)

    def test_pilot_pin_and_enrolled_prefixes(self):
        file = ROOT / "CuePhys/Resources/LanguagePilot/CueTutorialFigures.json"
        self.assertEqual(pilot.digest(file), pilot.PILOT_MANIFEST)
        self.assertEqual(pilot.PILOT_MANIFEST, pilot.X1_MANIFEST)
        entries = json.loads(file.read_bytes())
        self.assertEqual(len(entries), 704)
        registry = (ROOT / "CuePhys/Data/Services/CueDrillText.swift").read_text()
        self.assertEqual(registry.count('Registry(posterSHA256: "' + pilot.PILOT_MANIFEST + '"'), 1)
        drills = [key for key in pilot.content_index(ROOT) if key.startswith("drill_")]
        self.assertEqual(len(drills), 74)
        self.assertTrue(all(name.startswith(tuple(key + "_" for key in drills)) for name in entries))

    def test_every_scene_uses_its_own_drill_prefix(self):
        names = set()
        for path in (ROOT / "CuePhys/Resources/Drills").glob("*/drill_*.json"):
            drill = json.loads(path.read_bytes())
            tutorial = drill["tutorial"]
            for group in tutorial.get("formations", [tutorial]):
                for section in group["sections"]:
                    if name := section.get("image"):
                        self.assertTrue(name.startswith(drill["id"] + "_"), name)
                        self.assertNotIn(name, names)
                        names.add(name)
        self.assertEqual(len(names), 704)
