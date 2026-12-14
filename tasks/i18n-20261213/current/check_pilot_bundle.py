"""Hash a built Debug app against the frozen source. Does not mutate the app or simulator."""
from pathlib import Path
from hashlib import sha256
import argparse
import json
import plistlib


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def unique_object(pairs):
    obj = dict(pairs)
    assert len(obj) == len(pairs), "Duplicate JSON key"
    return obj


def verify(app, root):
    resources = root / 'CuePhys/Resources'
    props = plistlib.loads((app / 'Info.plist').read_bytes())
    assert props['CFBundleDevelopmentRegion'] == 'zh-Hans'
    assert (app / props['CFBundleExecutable']).is_file()
    text = resources / 'LanguagePilot'
    files = list(text.glob('Cue*.json'))
    assert len(files) == 7
    for path in files:
        assert list(app.rglob(path.name)) == [app / path.name]
        assert digest(path) == digest(app / path.name)
        json.loads(path.read_bytes(), object_pairs_hook=unique_object)
    for file in app.glob('CueDrill-*.json'):
        table = json.loads(file.read_bytes())
        drill = table['id']
        assert file.name == 'CueDrill-' + drill + '-' + table['language'] + '.json'
        assert digest(app / 'Drills/fundamentals' / (drill + '.json')) == table['sourceSHA256']
    assert not (app / 'DrillTutorials').exists()
    assert not list(app.rglob('drill_*_s*.png'))
    language_file = 'CueLanguagePilot.json'
    extension = app / 'PlugIns/CuePhysLiveActivityExtension.appex'
    expected = digest(root / 'CuePhys/Core/Localization' / language_file)
    assert {app / language_file, extension / language_file} == set(app.rglob(language_file))
    assert expected == digest(app / language_file) == digest(extension / language_file)
    tables = json.loads((app / language_file).read_bytes(), object_pairs_hook=unique_object)
    assert set(tables) == {'zh-Hant', 'en'} and tables['en'].keys() == tables['zh-Hant'].keys()
    assert tables['en']['language'] == 'Language' and tables['zh-Hant']['language'] == '語言'
    identities = json.loads((app / 'CueTutorialFigures.json').read_bytes())
    images = sorted(app.rglob('*.heic'))
    assert len(images) == 704
    inventory = {p.name: digest(p) for p in (resources / 'TutorialFigures').glob('*.heic')}
    assert len(inventory) == 704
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
    assert not inventory and len(identities) == 14 and groups['initial'] == 2
    assert sorted((groups['scene'], groups['withFooter'])) == [0, 12]
    return dict(figures=len(images), bytes=sum(i.stat().st_size for i in images), pilot=groups,
                ui=dict(keysPerLanguage=len(tables['en']), appAndExtensionSHA256=expected),
                files={f.name: digest(f) for f in files})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('app', type=Path)
    parser.add_argument('source', type=Path)
    args = parser.parse_args()
    print(json.dumps(verify(args.app, args.source), indent=2))
