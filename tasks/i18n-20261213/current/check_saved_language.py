"""Check the foreground SwiftUI scroll view, not the home screen underneath a sheet."""
from hashlib import sha256
from pathlib import Path
import json
import sys

from check_record_scenes import labels, names


def scenes():
    warm, stop, _ = names['en']
    account = 'testSavedOfficialLessonSurvivesAccountRelaunch'
    switch = 'testSummaryHistoryAfterSwitchRelaunch'
    preview = 'testSummaryHistoryAfterEnglishSharePreview'
    yield preview, 'lesson-summarySaved-en', [warm, '1. 慢 slow', '1. session note']
    for method, suffix in [(preview, 'preview'), (switch, 'switch-direct'), (account, 'account-reopened')]:
        yield method, f'lesson-results-{suffix}-en', [stop, '2/105', '2/15', '1. 慢 slow']
    for method, suffix, code in [(switch, 'switch-direct', 'en'), (account, 'account', 'zh-Hant')]:
        yield method, f'lesson-editor-{suffix}-en', [warm]
        yield method, f'lesson-reopened-{suffix}-{code}', [names[code][1], '4/105', '4/15', '1. 慢 slow']
    for code, (drill, _, plan) in names.items():
        yield 'testStoredRecordLabelsAndDisclosure', 'lesson-record-' + code, [plan, drill]
        yield 'testStoredRecordLabelsAndDisclosure', 'lesson-savedDetail-' + code, [drill]
    personal = 'testChinesePersonalTemplateKeepsItsNameBesideTranslatedDrills'
    yield personal, 'personal-template-original-en', ['赛前热身 · Template', warm]
    yield personal, 'personal-source-original-en', ['My templates › 1 drill › 赛前热身', warm]


def foreground(tree, name, expected):
    visible = list(labels(tree))
    missing = [term for term in expected if term not in visible]
    mixed = [] if name.endswith('zh-Hans') else [
        term for term in names['zh-Hans'] if any(term in text for text in visible)]
    if missing or mixed:
        raise ValueError(f'{name}: missing={missing}, mixed={mixed}')


def check(folder, method, name, expected, rows):
    def read(suffix, ext):
        row, = (r for r in rows if r['name'] == name + suffix and
                r['method'].removeprefix('CuePhysUITests/') == 'CueLanguageUITests/' + method)
        f = Path(row['fn'])
        if f.name != row['fn'] or f.suffix != ext:
            raise ValueError(f'Unexpected attachment for {name}')
        data = (folder / 'all' / f).read_bytes()
        if sha256(data).hexdigest() != row['sha']:
            raise ValueError(f'Incorrect digest for {name}')
        return data
    if not read('', '.png').startswith(b'\x89PNG\r\n\x1a\n'):
        raise ValueError(f'Invalid screenshot for {name}')
    foreground(read('-tree', '.txt').decode(), name, expected)


if __name__ == '__main__':
    folders = [Path(p) for p in sys.argv[1:]]
    frames = {p: json.loads((p / 'frames.json').read_bytes()) for p in folders}
    for method, name, expected in scenes():
        folder, = (p for p in folders if any(r['name'] == name for r in frames[p]))
        check(folder, method, name, expected, frames[folder])
        print(folder.name, name, 'OK')
