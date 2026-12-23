"""Check a Debug app against a trusted checkout, compiling its Swift readers on the host."""
from functools import lru_cache
from pathlib import Path
from hashlib import sha256
import argparse
import json
import plistlib
import re
import subprocess
import tempfile
import unicodedata


def readable_translation(text):
    """Match CueTranslationObject for authored strings only, never user or historical text."""
    if not isinstance(text, str):
        return False
    visible = False
    for ch in text:
        if ch in "\n\r\t":
            continue
        category = unicodedata.category(ch)
        if category in {"Cc", "Cs"} or ch in "\ufffc\ufffd\u061c\u200e\u200f" or (
            "\u202a" <= ch <= "\u202e" or "\u2066" <= ch <= "\u2069"
        ):
            return False
        # Braille blank and default-ignorable Hangul fillers are classified as symbols/letters.
        if category[0] in "LNPS" and ch not in "\u2800\u115f\u1160\u3164\uffa0":
            visible = True
    return visible


def check_display_fields(path, fields):
    if not isinstance(fields, dict) or not fields:
        raise ValueError(f"{path}: expected display fields")
    for key, value in fields.items():
        if not readable_translation(value):
            raise ValueError(f"{path}/{key}: blank or invalid display text")


# Independent of the candidate checkout. Both probes can run over stdin on the worker.
# SHA-256 of the sorted filename -> original digest map from tutorial-figures-manifest.json.
PUBLISHED_ART = "981a5bb4d777ebfd6abdc61f68a2b76593f5221b6009bb21ca926025c5596f29"
# Both builds identify the same scenes. Only the isolated X1 fixture ships cropped HEIC files.
PILOT_MANIFEST = "8810f6a700dd898e5b061cca3d230bf3c94c02925cad7bc58f498fc847a745b6"
X1_MANIFEST = "8810f6a700dd898e5b061cca3d230bf3c94c02925cad7bc58f498fc847a745b6"


def inventory_digest(files):
    return sha256(json.dumps(files, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def compile_content_reader(root, work, driver):
    """Compile an offline driver with the project’s actual DTOs and text readers."""
    app = root / "CuePhys"
    (work / "CueContentIndex.json").write_bytes((app / "Resources/LanguagePilot/CueContentIndex.json").read_bytes())
    services = app / "Data/Services"
    raw = (services/"DrillContentService.swift").read_text().split("// MARK: - Index")[0]
    plan = (services/"PlanContentService.swift").read_text().split("// MARK: - Plan Index")[0]
    intent = (app/"Core/Physics/ShotIntent.swift").read_text()
    pocket = (app/"Core/Components/BTSpinPad.swift").read_text()
    pocket = pocket[pocket.index("enum PocketDisplay {"):pocket.index("/// Drill prose is authored")]
    lookup = intent[intent.index("    static func pocketIndex("):intent.index("    static func pocketId(")]
    intent = intent[intent.index("struct ShotIntent: Codable"):intent.index("extension ShotIntent {")]
    (work/"DTO.swift").write_text("\n".join([raw, intent, plan, "extension ShotIntent {", lookup, "}", pocket]))
    subprocess.run(["xcrun", "--sdk", "macosx", "swiftc", "-swift-version", "5", "-DDEBUG", work/"DTO.swift",
                    app/"Core/Localization/CueLanguage.swift", services/"CuePlanText.swift",
                    services/"CueDrillText.swift", driver,
                    "-o", work/"read"], check=True)


def check_drill_loading(root, files, resources, pilot):
    """Exercise the Debug registry against these exact packets, source drills and shared images."""
    requests = []
    for file in sorted(files):
        packet = json.loads(file.read_bytes(), object_pairs_hook=unique_object)
        identifier, locale = packet["id"], packet["language"]
        if not re.fullmatch("drill_[a-z0-9_]+", identifier) or locale not in {"en", "zh-Hant"}:
            raise ValueError(f"{file.name}: invalid drill or language")
        sources = list((resources / "Drills").glob(f"*/{identifier}.json"))
        if len(sources) != 1 or file.name != f"CueDrill-{identifier}-{locale}.json":
            raise ValueError(f"{file.name}: check drill location")
        requests.append(dict(id=identifier, locale=locale, title=packet["strings"]["nameZh"],
                             packet=str(file), source=str(sources[0])))
    if not requests:
        return
    driver = """
import Foundation
struct Request: Decodable {
    let id, locale, title, packet, source: String
}
let resources = URL(fileURLWithPath: CommandLine.arguments[1])
let pilot = URL(fileURLWithPath: CommandLine.arguments[2])
let input = FileHandle.standardInput.readDataToEndOfFile()
var accepted = [String]()
for r in try JSONDecoder().decode([Request].self, from: input) {
    let url = URL(fileURLWithPath: r.packet)
    let name = url.lastPathComponent
    let bytes = try Data(contentsOf: URL(fileURLWithPath: r.source))
    let drill = try JSONDecoder().decode(DrillContent.self, from: bytes)
    guard drill.id == r.id, let language = CueLanguage(rawValue: r.locale) else { continue }
    let result = CueDrillText.resolve(drill: drill, language: language) { path in
        if path == name { return try Data(contentsOf: url) }
        let base = path == "CueTutorialFigures.json" ? pilot : resources
        return try Data(contentsOf: base.appendingPathComponent(path))
    }
    if result.isLocalized && !result.isFallback && result.name == r.title {
        accepted.append(name)
    }
}
FileHandle.standardOutput.write(try JSONEncoder().encode(accepted))
"""
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        main = work / "main.swift"
        main.write_text(driver)
        compile_content_reader(root, work, main)
        run = subprocess.run([work / "read", resources, pilot], input=json.dumps(requests).encode(),
                             capture_output=True, check=True)
    expected = [Path(r["packet"]).name for r in requests]
    accepted = json.loads(run.stdout)
    if accepted != expected:
        missing = sorted(set(expected) - set(accepted))
        raise ValueError(f"Drill reader mismatch: {missing}, accepted {accepted}. "
                         + run.stderr.decode(errors="replace")[:500])


INDEX_SHA = "6998b13142e137565431563ac467f7dae793e533589f3e15a188dd9270d0ee99"


def content_index(root):
    data = (root / "CuePhys/Resources/LanguagePilot/CueContentIndex.json").read_bytes()
    swift = (root / "CuePhys/Data/Services/CueDrillText.swift").read_text()
    if sha256(data).hexdigest() != INDEX_SHA or swift.count('digest(data) == "' + INDEX_SHA + '"') != 1:
        raise ValueError("Unapproved content index")
    return json.loads(data, object_pairs_hook=unique_object)


def check_registered_drill(root, file):
    """Match a complete packet to its lesson and locale, including the in-app allowlist."""
    table = json.loads(file.read_bytes())
    registry = (root / 'CuePhys/Data/Services/CueDrillText.swift').read_text()
    item = content_index(root)[table["id"]]
    assert item["source"] == table["sourceSHA256"] and item["languages"][table["language"]]["sha256"] == digest(file), file.name
    if table["id"] not in ("drill_c001", "drill_c010", "drill_c076"):
        return
    key = '"' + table['id'] + '": lesson('
    if registry.count(key) != 1:
        raise AssertionError(file.name)
    record = registry.split(key, 1)[1].split('roles:', 1)[0]
    language = {'en': 'en', 'zh-Hant': 'hant'}[table['language']]
    if ('source: "' + table['sourceSHA256'] + '"' not in record or
            language + ': "' + digest(file) + '"' not in record):
        raise AssertionError(file.name)


def check_registered_plan(root, file, *, app=None):
    """Read the live loader's source pin and ordered language branches, never the draft loader."""
    registry = (root / "CuePhys/Data/Services/CuePlanText.swift").read_text()

    def binding(pattern):
        matches = re.findall(r"^\s*" + pattern, registry, re.MULTILINE)
        if len(matches) != 1:
            raise ValueError(f"{file.name}: check CuePlanText.swift registration")
        return matches[0]

    plan_id = binding(r'private static let pilotID\s*=\s*"(plan_[a-z0-9_]+)"')
    revision = binding(r'var checked\s*=\s*load\(planID:\s*pilotID,\s*language:\s*language,\s*'
                       r'revision:\s*"([a-f0-9]{64})"')
    en, hant = binding(r'let approved\s*=\s*language\s*==\s*\.english\s*'
                       r'\?\s*"([a-f0-9]{64})"\s*:\s*"([a-f0-9]{64})"')
    data = file.read_bytes()
    packet = json.loads(data, object_pairs_hook=unique_object)
    lang = packet["language"]
    approved = {"en": en, "zh-Hant": hant}
    filename = f"CuePlan-{lang}.json"
    if packet["id"] != plan_id:
        plan_id = packet["id"]
        item = content_index(root).get(plan_id, {})
        if not item.get("drills"):
            raise ValueError(f"{file.name}: unregistered plan")
        revision = item["source"]
        approved = {key: value["sha256"] for key, value in item["languages"].items()}
        filename = f"CuePlan-{plan_id}-{lang}.json"
    if lang not in approved or file.name != filename:
        raise ValueError(f"{file.name}: wrong plan or language")
    source = Path("Plans") / f"{plan_id}.json"
    if packet["sourceSHA256"] != revision or digest(root / "CuePhys/Resources" / source) != revision:
        raise ValueError(f"{file.name}: unapproved source {source}")
    if app is not None and (not (app / source).is_file() or digest(app / source) != revision):
        raise ValueError(f"{file.name}: missing or changed bundle source {source}")
    if sha256(data).hexdigest() != approved[lang]:
        raise ValueError(f"{file.name}: unapproved {lang} plan translation")
    return revision


def unique_object(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError("Duplicate JSON key")
    return obj


@lru_cache(maxsize=1)
def native_ui_diagnostics(swift, packet):
    """Use the same reader as the app and extension. Cache only identical input bytes."""
    # This verifier also runs over stdin on the build host. Keep it self-contained.
    main = """
import Foundation
let bytes = FileHandle.standardInput.readDataToEndOfFile()
var issues = [String]()
let tables = CueLanguage.loadTranslations(read: { bytes }, report: { issues.append($0) })
let expected = Set(CueLanguage.Key.allCases.map { $0.rawValue })
let raw = try JSONDecoder().decode([String: [String: String]].self, from: bytes)
for (locale, fields) in raw.sorted(by: { $0.key < $1.key }) {
    let supplied = Set(fields.keys)
    let accepted = Set((tables[locale] ?? [:]).keys)
    let prefix = "CueLanguagePilot.json/" + locale + "/"
    for name in supplied.subtracting(expected).sorted() {
        issues.append(prefix + name + ": unexpected")
    }
    if expected != accepted {
        issues.append(prefix + "incomplete runtime coverage")
    }
}
FileHandle.standardOutput.write(try JSONEncoder().encode(issues))
"""
    with tempfile.TemporaryDirectory() as folder:
        tmp = Path(folder)
        source, entry, exe = tmp / "CueLanguage.swift", tmp / "main.swift", tmp / "reader"
        source.write_bytes(swift)
        entry.write_text(main)
        subprocess.run(["xcrun", "--sdk", "macosx", "swiftc", "-DDEBUG", "-swift-version", "5",
                        source, entry, "-o", exe], check=True)
        return tuple(json.loads(subprocess.check_output([exe], input=packet)))


def check_ui_packet(localization, data):
    tables = json.loads(data, object_pairs_hook=unique_object)
    if not isinstance(tables, dict) or set(tables) != {"zh-Hant", "en"}:
        raise ValueError("CueLanguagePilot.json: unexpected language tables")
    for locale, table in tables.items():
        check_display_fields(f"CueLanguagePilot.json/{locale}", table)
    issues = native_ui_diagnostics((localization / "CueLanguage.swift").read_bytes(), data)
    if issues:
        raise ValueError("\n".join(issues))
    if tables["en"].keys() != tables["zh-Hant"].keys():
        raise ValueError("UI language key mismatch")
    return tables


def photo_purposes(app, resources):
    catalog = resources / "LanguagePilot/InfoPlist.xcstrings"
    if not catalog.exists():  # Earlier frozen snapshots predate the Debug catalog.
        return []
    key = "NSPhotoLibraryAddUsageDescription"
    doc = json.loads(catalog.read_bytes(), object_pairs_hook=unique_object)
    assert doc["sourceLanguage"] == "zh-Hans"
    values = doc["strings"][key]["localizations"]
    assert set(values) == {"zh-Hans", "zh-Hant", "en"}
    base = plistlib.loads((app / "Info.plist").read_bytes())
    assert base[key] == values["zh-Hans"]["stringUnit"]["value"]
    for code, entry in values.items():
        path = app / (code + ".lproj") / "InfoPlist.strings"
        data = subprocess.check_output(["/usr/bin/plutil", "-convert", "xml1", "-o", "-", str(path)])
        value = plistlib.loads(data)[key]
        assert readable_translation(value) and value == entry["stringUnit"]["value"], code
    return sorted(values)


def verify(app, root, *, x1_scenes=False):
    if not __debug__:
        raise RuntimeError("Bundle checks require Python assertions")
    resources = root / 'CuePhys/Resources'
    props = plistlib.loads((app / 'Info.plist').read_bytes())
    assert props['CFBundleDevelopmentRegion'] == 'zh-Hans'
    assert (app / props['CFBundleExecutable']).is_file()
    text = resources / 'LanguagePilot'
    files = list(text.glob('Cue*.json'))
    index = content_index(root)
    drills = {key: item["category"] for key, item in index.items() if "category" in item}
    plan_ids = {key for key, item in index.items() if "drills" in item}
    assert len(drills) == 74 and len(plan_ids) == 12 and len(index) == 86
    expected_tables = {f'CueDrill-{drill}-{lang}.json' for drill in drills for lang in ('en', 'zh-Hant')}
    plans = {("CuePlan" if key == "plan_beginner" else "CuePlan-" + key) + "-" + code + ".json"
             for key in plan_ids for code in ("en", "zh-Hant")}
    assert {p.name for p in files} == expected_tables | {'CueTutorialFigures.json', 'CueContentIndex.json', 'CueRecordText.json'} | plans
    assert set(app.rglob('CueDrill-*.json')) == {app / name for name in expected_tables}
    difference = set(app.rglob('CuePlan-*.json')) ^ {app / name for name in plans}
    if difference:
        raise ValueError(f"Missing or unexpected plan files: {sorted(str(p.relative_to(app)) for p in difference)}")
    plan_sources = {}
    for path in files:
        assert list(app.rglob(path.name)) == [app / path.name]
        assert digest(path) == digest(app / path.name)
        packet = json.loads(path.read_bytes(), object_pairs_hook=unique_object)
        if path.name.startswith(("CueDrill-", "CuePlan-")):
            check_display_fields(path.name, packet["strings"])
        if path.name in plans:
            plan_sources[path.name] = check_registered_plan(root, app / path.name, app=app)
    for file in app.glob('CueDrill-*.json'):
        table = json.loads(file.read_bytes())
        drill = table['id']
        assert file.name == 'CueDrill-' + drill + '-' + table['language'] + '.json'
        path = Path('Drills') / drills[drill] / (drill + '.json')
        assert digest(app / path) == digest(resources / path) == table['sourceSHA256']
        check_registered_drill(root, file)
        if drill == 'drill_c076':
            assert len(table['strings']) == 120
    check_drill_loading(root, app.glob("CueDrill-*.json"), app, app)
    assert not (app / 'DrillTutorials').exists()
    assert not list(app.rglob('drill_*_s*.png'))
    language_file = 'CueLanguagePilot.json'
    extension = app / 'PlugIns/CuePhysLiveActivityExtension.appex'
    expected = digest(root / 'CuePhys/Core/Localization' / language_file)
    assert {app / language_file, extension / language_file} == set(app.rglob(language_file))
    assert expected == digest(app / language_file) == digest(extension / language_file)
    tables = check_ui_packet(root / "CuePhys/Core/Localization", (app / language_file).read_bytes())
    assert tables['en']['language'] == 'Language' and tables['zh-Hant']['language'] == '語言'
    identities = json.loads((app / 'CueTutorialFigures.json').read_bytes())
    approved = digest(app / "CueTutorialFigures.json")
    registry = (root / "CuePhys/Data/Services/CueDrillText.swift").read_text()
    assert registry.count('Registry(posterSHA256: "' + approved + '"') == 1, "unapproved artwork manifest"
    assert approved == (X1_MANIFEST if x1_scenes else PILOT_MANIFEST), "unexpected artwork revision"
    if x1_scenes:
        # Only the explicit, isolated X1 test fixture can exercise scene-only inventory.
        # The translation packet allowlist above still applies unchanged.
        drills = {p.stem: p.parent.name for p in (resources / "Drills").glob("*/drill_*.json")}
        assert len(drills) == 74
    expected_art = {}
    for identifier, category in drills.items():
        path = Path("Drills") / category / (identifier + ".json")
        assert digest(app / path) == digest(resources / path)
        source = json.loads((app / path).read_bytes(), object_pairs_hook=unique_object)
        assert source["id"] == identifier
        tutorial = source['tutorial']
        for group in tutorial.get('formations', [tutorial]):
            for section in group['sections']:
                if image := section.get('image'):
                    assert image not in expected_art
                    expected_art[image] = section.get('params') is not None
    assert {k: v['shot'] for k, v in identities.items()} == expected_art
    images = sorted(app.rglob('*.heic'))
    assert len(images) == 704
    inventory = {p.name: digest(p) for p in (resources / 'TutorialFigures').glob('*.heic')}
    assert len(inventory) == 704
    originals = dict(inventory)
    for key, row in identities.items():
        originals[key + ".heic"] = row["original"]
    assert inventory_digest(originals) == PUBLISHED_ART, "unapproved original or non-pilot artwork"
    if x1_scenes:
        assert inventory_digest(inventory) == "ef50a6d49b64fa46f3c68d0b1b186162e3f35108eb543cbddef4941b54e67073", "unapproved X1 scenes"
    groups = {'initial': 0, 'scene': 0, 'withFooter': 0}
    for image in images:
        assert image.parent == app / 'TutorialFigures'
        value = digest(image)
        assert value == inventory.pop(image.name)
        if image.stem in identities:
            info = identities[image.stem]
            assert value in (info['scene'], info['original'])
            if not info['shot']:
                groups['initial'] += 1
            elif value == info['scene']:
                groups['scene'] += 1
            else:
                groups['withFooter'] += 1
    assert not inventory
    if x1_scenes:
        assert len(identities) == 704 and groups == {"initial": 92, "scene": 612, "withFooter": 0}
    else:
        assert len(identities) == 704 and groups == {"initial": 92, "scene": 0, "withFooter": 612}
    return dict(figures=len(images), bytes=sum(i.stat().st_size for i in images), pilot=groups,
                photoPurposes=photo_purposes(app, resources), planSourceSHA256=plan_sources,
                ui=dict(keysPerLanguage=len(tables['en']), appAndExtensionSHA256=expected),
                files={f.name: digest(f) for f in files})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('app', type=Path)
    parser.add_argument('source', type=Path)
    parser.add_argument("--x1-scenes", action="store_true", help="isolated scene-only fixture, not the current pilot")
    args = parser.parse_args()
    print(json.dumps(verify(args.app, args.source, x1_scenes=args.x1_scenes), indent=2))
