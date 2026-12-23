"""Check language pilot exclusions and the shared figure set in a built Release app."""
from hashlib import sha256
import json
from pathlib import Path
import plistlib
import sys


# Independent of the candidate checkout. Both probes can run over stdin on the worker.
# SHA-256 of the sorted filename -> original digest map from tutorial-figures-manifest.json.
PUBLISHED_ART = "981a5bb4d777ebfd6abdc61f68a2b76593f5221b6009bb21ca926025c5596f29"


def inventory_digest(files):
    return sha256(json.dumps(files, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def verify(app, source):
    resources = source / "CuePhys/Resources"
    extension = app / "PlugIns/CuePhysLiveActivityExtension.appex"
    languages = {}
    for bundle in (app, extension):
        info = plistlib.loads((bundle / "Info.plist").read_bytes())
        if bundle == app:
            assert info["NSPhotoLibraryAddUsageDescription"] == "将训练分享卡保存到相册"
        assert (bundle / info["CFBundleExecutable"]).is_file(), bundle
        assert info["CFBundleDevelopmentRegion"] == "zh-Hans", bundle
        advertised = set(info.get("CFBundleLocalizations", []))
        advertised.update(p.stem for p in bundle.glob("*.lproj"))
        assert advertised <= {"Base", "zh", "zh-Hans"}, (bundle, advertised)
        languages[bundle.name] = sorted(advertised)
    for pattern in ("InfoPlist.xcstrings", "CueLanguagePilot.json", "CueDrill-*.json", "CuePlan-*.json", "CueContentIndex.json", "CueTutorialFigures.json", "CueRecordText.json"):
        matches = list(app.rglob(pattern))
        assert not matches, matches
    for source_file in (resources / "LanguagePilot").glob("*.json"):
        assert not list(app.rglob(source_file.name)), source_file.name
    assert not (app / "DrillTutorials").exists() and not list(app.rglob("drill_*_s*.png"))
    originals = {p.name: sha256(p.read_bytes()).hexdigest()
                 for p in (resources / "TutorialFigures").glob("*.heic")}
    assert originals and inventory_digest(originals) == PUBLISHED_ART, "Release requires verified original artwork"
    images = list(app.rglob("*.heic"))
    assert len(images) == len(originals)
    for p in images:
        assert p.parent == app / "TutorialFigures"
        assert sha256(p.read_bytes()).hexdigest() == originals[p.name], p
    expected = {p.name for p in (resources / "DrillThumbnails").glob("drill_*.png")}
    drills = {p.stem + ".png" for p in (resources / "Drills").rglob("drill_*.json")}
    assert expected and expected == drills, sorted(expected ^ drills)
    shipped = list(app.rglob("drill_*.png"))
    assert len(shipped) == len(expected) and {p.name for p in shipped} == expected
    for p in shipped:
        assert p.parent == app / "DrillThumbnails"
        assert p.read_bytes() == (resources / "DrillThumbnails" / p.name).read_bytes(), p
    return dict(thumbnails=len(shipped), region="zh-Hans", checkedBundles=list(languages), localizations=languages, pilotFiles=0,
                figures=len(images), bytes=sum(p.stat().st_size for p in images))


if __name__ == "__main__":
    print(json.dumps(verify(Path(sys.argv[1]), Path(sys.argv[2])), indent=2))
