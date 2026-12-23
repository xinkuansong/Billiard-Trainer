"""Verify which native tour attachments may be used for the current artwork."""
from hashlib import sha256
import json
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[3]
PRESENTATION = Path("CuePhys/Features/Profile/Views/IntroPresentation.swift")
ASSETS = Path("CuePhys/Resources/Assets.xcassets")


def expected(root):
    files = [PRESENTATION, Path("CuePhys/Features/Profile/Views/OnboardingView.swift"),
             Path("CuePhys/Core/Components/BTPlanCover.swift"),
             Path("CuePhys/Core/DesignSystem/AtmosphereCatalog.swift"),
             Path("CuePhys/Core/Localization/CueLanguage.swift"),
             Path("CuePhys/Core/Localization/CueLanguagePilot.json")]
    tour = (root / files[1]).read_text()
    if "BrandFilm(name: filmName" in tour:
        # The first five videos share artwork. Page six contains localized course UI.
        if 'currentPage == 5 && language != .simplified ? number + "-" + language.rawValue : number' not in tour:
            raise ValueError("review localized tour film selection")
        files = [PRESENTATION, files[1], PRESENTATION.with_name("BrandPresentation.swift"), *files[-2:]]
        films = Path("CuePhys/Resources/BrandFilms")
        for stem in ("01", "02", "03", "04", "05", "06", "06-en", "06-zh-Hant"):
            files.extend(films / (stem + ext) for ext in (".jpg", ".mp4"))
        files.extend(films / name for name in ("quiet.jpg", "start.jpg", "strike.mp4", "table.jpg"))
        if any(not (root / file).stat().st_size for file in files):
            raise ValueError("empty tour input")
        return {str(path): sha256((root / path).read_bytes()).hexdigest() for path in files}

    # Derive the referenced artwork including the layers below translated labels.
    swift = (root / PRESENTATION).read_text()
    art = set(re.findall(r'(?:crop|Image)\("(Intro\w+)"', swift))
    if not {"IntroAim", "IntroSeparation", "IntroPosition", "IntroSpin", "IntroClearance3D"} <= art:
        raise ValueError("unrecognized tour illustration layout")
    groups = {ASSETS / (name + ".imageset") for name in art}
    # IntroArtwork uses the default list variant, not the wide hero variant.
    groups.update(ASSETS / "Atmosphere" / (name + ".imageset")
                  for name in ("coverPlanBeginner", "coverPlanAccuracy"))
    for directory in sorted(groups):
        index = directory / "Contents.json"
        images = [item["filename"] for item in json.loads((root / index).read_bytes())["images"]
                  if "filename" in item]
        if not images or any(Path(name).name != name for name in images):
            raise ValueError(f"missing or invalid image reference in {index}")
        files.append(index)
        files.extend(directory / name for name in images)
    return {str(path): sha256((root / path).read_bytes()).hexdigest() for path in files}


def verify(manifest, current):
    body = {key: value for key, value in manifest.items() if key != "snapshot_id"}
    raw = json.dumps(body, sort_keys=True, ensure_ascii=False, separators=(",", ":")).encode()
    if sha256(raw).hexdigest() != manifest["snapshot_id"]:
        raise ValueError("snapshot digest mismatch")
    changed = [name for name, digest in current.items()
               if manifest["files"].get(name, {}).get("sha256") != digest]
    if changed:
        raise ValueError("new screenshots required for changed inputs: " + ", ".join(changed))
    return len(current)


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    package = json.loads(args.manifest.read_bytes())
    print(package["snapshot_id"], verify(package, expected(args.root)), "tour inputs match")
