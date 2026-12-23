"""Verify Debug and Release simulator products, including the embedded extension."""
import hashlib
import json
import plistlib
import sys
from pathlib import Path

products = Path(sys.argv[1])
root = Path(__file__).resolve().parents[3]
pilot = root / "CuePhys/Core/Localization/CueLanguagePilot.json"
source_images = root / "CuePhys/Resources/TutorialFigures"
expected = {p.name: hashlib.sha256(p.read_bytes()).digest() for p in source_images.glob("*.heic")}
assert len(expected) == 704
for config in ("Debug", "Release"):
    app = products / (config + "-iphonesimulator") / "CuePhys.app"
    actual = list(app.rglob("*.heic"))
    for image in actual:
        assert image.parent == app / "TutorialFigures" and image.name in expected, image
        assert hashlib.sha256(image.read_bytes()).digest() == expected[image.name], image
    assert len(actual) == len(expected)
    assert not (app / "DrillTutorials").exists() and not list(app.rglob("drill_*_s*.png"))
    print(config, len(actual), "unchanged HEIC files,", sum(f.stat().st_size for f in actual), "bytes")
    for bundle in (app, app / "PlugIns" / "CuePhysLiveActivityExtension.appex"):
        info = plistlib.loads((bundle / "Info.plist").read_bytes())
        assert (bundle / info["CFBundleExecutable"]).is_file()
        assert info.get("CFBundleDevelopmentRegion") == "zh-Hans"
        locales = info.get("CFBundleLocalizations", [])
        folders = sorted(p.stem for p in bundle.glob("*.lproj"))
        plans = list(bundle.glob("CuePlan-*.json"))
        if bundle == app and config == "Debug":
            from check_pilot_bundle import check_registered_plan, content_index
            indexed = content_index(root)
            assert len(plans) == 24
            for actual_table in plans:
                check_registered_plan(root, actual_table, app=app)
                packet = json.loads(actual_table.read_bytes())
                expected_table = Path(__file__).parent / "drafts" / packet["language"] / (packet["id"] + ".json")
                assert actual_table.read_bytes() == expected_table.read_bytes()
        else:
            assert not list(bundle.rglob("CuePlan-*.json")), bundle
        extra = list(bundle.rglob("CueDrill-*.json")) + list(bundle.rglob("CueTutorialFigures.json")) + list(bundle.rglob("CueContentIndex.json")) + list(bundle.rglob("CueRecordText.json"))
        if config == "Debug" and bundle == app:
            expected_names = {"CueTutorialFigures.json", "CueContentIndex.json", "CueRecordText.json"} | {
                f"CueDrill-{drill}-{lang}.json" for drill in indexed if drill.startswith("drill_")
                for lang in ("en", "zh-Hant")
            }
            assert {resource.name for resource in extra} == expected_names
            for resource in extra:
                assert resource.parent == app
                assert resource.read_bytes() == (root / "CuePhys/Resources/LanguagePilot" / resource.name).read_bytes()
        else:
            assert not extra, extra
        print(config, bundle.name, "tutorial pilot", len(extra))
        print(config, bundle.name, "plan tables", sorted(p.name for p in plans))
        table = bundle / pilot.name
        if config == "Debug":
            assert table.read_bytes() == pilot.read_bytes()
            assert set(json.loads(table.read_bytes())) == {"zh-Hant", "en"}
        else:
            assert not list(bundle.rglob(pilot.name))
            assert not (set(locales + folders) - {"Base", "zh", "zh-Hans"})
        print(config, bundle.name, "development", info.get("CFBundleDevelopmentRegion"),
              "localizations", locales, "folders", folders, "pilot", table.exists())
