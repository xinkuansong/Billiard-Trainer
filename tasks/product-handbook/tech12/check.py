"""Read-only evidence checks for the 2026-12-21 technical review."""
import csv, hashlib, json, re, sys
from pathlib import Path
from urllib.parse import unquote

here = Path(__file__).resolve().parent
root = here.parents[2]
out = root / "output/product-handbook/tech12"
sys.path.insert(0, str(root / "scripts/handbook"))
import kb, followup

def read(path):
    return json.loads(path.read_bytes())

def sha(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()

def check_links(path):
    for link in re.findall(r'\]\(([^)]+)\)', path.read_text()):
        if link.startswith(('https://', 'http://', '#')):
            continue
        assert (path.parent / unquote(link.split('#')[0])).exists(), (path, link)

def check_batch(key, count, case_count, expected_id):
    batch = out/key
    receipt = read(batch / ('remote-'+key) / 'fetch-verification.json')
    assert receipt['verified'] and receipt['snapshot_id']==expected_id
    selectors = (batch / ('selectors-'+key)).read_text().splitlines()
    results = read(batch / 'cases.json')
    assert set(selectors)==set(results) and len(results)==count
    assert sum(t.startswith('CuePhysTests/') for t in selectors)==case_count
    assert set(results.values())=={'Passed'}
    review = batch/('review-'+key)
    summary = read(review/'summary.json')
    assert summary['totalTestCount']==summary['passedTests']==count
    assert summary['skippedTests']==summary['failedTests']==0
    frames = read(review/'frames.json')
    texts = {}
    for row in frames:
        file = review/'all'/row['fn']
        assert sha(file) == row['sha'] and row['method'] in results
        if file.suffix=='.txt':
            texts[row['name']] = file.read_text()
    print(key, count, 'passed, checked', len(frames), 'attachments')
    return texts

def check_raw():
    base = out / 'history'
    snapshot = read(base / 'remote-v03/fetch-verification.json')
    assert snapshot['verified'] and snapshot['snapshot_id'] in (root / 'tasks/test-plans/CuePhys-1.0-technical-20261221.md').read_text()
    cases = read(base / 'cases.json')
    assert set(cases) == set((base / 'selectors-v03').read_text().splitlines())
    assert len(cases) == 36 and set(cases.values()) == {'Passed'}
    assert sum(t.startswith('CuePhysTests/') for t in cases) == 14
    frames = read(base / 'review-v03/frames.json')
    for row in frames:
        assert row['method'] in cases
        assert sha(base / 'review-v03/all' / row['fn']) == row['sha']
    assert sum(row['fn'].endswith('.png') for row in frames) == 93
    assert sum(row['fn'].endswith('.txt') for row in frames) == 62
    business = {r['name'] for r in frames if 'V03HistoryEvidenceUITests' in r['method']
                and not r['name'].startswith('V03-failure-')}
    shots = {n for n in business if not n.endswith('-tree')}
    assert len(shots) == 21 and {n+'-tree' for n in shots} == business - shots
    print('1395 verified, 36/36, 93 PNG, 62 text, 21 paired V03 business frames')
    original = check_batch('after', 7, 4, '19d4bbf72090d47aaa16f6cf7bdbcac5c1be7b03a6e085f92b8f28d85560a415')
    assert '个人信息、中八 · 球龄 不到 1 年' in original['guest-roots-guest-tree']
    guest_snapshot = '7e1c82d558531ea391c14db3c301652505a752aa1cdda64b952be6fa33d22a58'
    fixed = check_batch('guest', 10, 9, guest_snapshot)
    assert guest_snapshot in (root/'tasks/test-plans/CuePhys-1.0-guest-20261221.md').read_text()
    frames = read(out/'guest/review-guest/frames.json')
    assert len(frames) == 20 and len(fixed) == 10
    assert {f['name']+'-tree' for f in frames if f['fn'].endswith('.png')} == set(fixed)
    guest = fixed['guest-roots-guest-tree']
    assert "label: '个人信息'" in guest and '个人信息、' not in guest
    assert '个人信息、中八 · 球龄 不到 1 年' in fixed['guest-roots-profile-return-tree']
    for phase, expected in [('empty', (False, False)), ('sport-only', (True, False)), ('selected', (True, True))]:
        tree = fixed['guest-roots-profile-' + phase + '-tree']
        for label, selected in zip(('中八', '不到 1 年'), expected):
            lines = [s for s in tree.splitlines() if 'Button,' in s and f"label: '{label}'" in s]
            assert len(lines) == 1 and ('Selected' in lines[0]) == selected, (phase, lines)
    print('1396 to 1397 guest summary and selection states checked')
    before = here / 'calendar/before'
    for line in (before/'SHA256.txt').read_text().splitlines():
        digest, file = line.split()
        assert sha(before / file) == digest
    now = (here / 'calendar/result.log').read_text()
    old = (before / 'result.log').read_text()
    assert 'firstWeekday 1 home/goal [3, 1]' in old and 'firstWeekday 1 home/goal [0, 1]' in old
    for day, result in [('03','3, 3'),('04','0, 0')]:
        for first in [1, 2]:
            assert f'2027-01-{day} firstWeekday {first} home/goal [{result}]' in now
    assert 'course 60 s block 1 min' in now and 'wall -65s vs continuous +120s' in now
    assert 'PASS same east and return output' in (here/'clockstore/result.log').read_text()
    migration = (here/'storage/replay.log').read_text()
    assert migration.count('PASS stable Z_UUID/row IDs') == 4
    assert 'Executed 2 tests, with 0 failures' in migration
    assert migration.count('absent / foreign / malformed / missing rows / stale after edit') == 2
    print('Frozen inputs, migration guards, time and projection checks passed')
    with (here/'qa/more/originals.tsv').open() as f:
        rows = list(csv.DictReader(f, delimiter='\t'))
    assert len(rows)==24 and len({row['view'] for row in rows})==4
    for row in rows:
        assert sha(root/row['png']) == row['sha256']
    with (here/'qa/placeholders.tsv').open() as f:
        mapping = list(csv.DictReader(f,delimiter='\t'))
    missing = {x['view'] for x in mapping if not x['screenshot']} - {x['view'] for x in rows}
    assert len(mapping)==23 and missing == {'BatchBallExtractionView','TrainingDataEditorView','V57PracticeCountFixtureHost'}
    print('23 route placeholders, 24 extra historical PNG, 3 missing source images')

if __name__ == '__main__':
    check_raw()
    if '--raw' in sys.argv:
        raise SystemExit()
    # The five files in calendar/before are archived as-is. Its former relative
    # links are resolved by the updated report one level above.
    for f in here.rglob('*.md'):
        if f.parent != here/'calendar/before':
            check_links(f)
    for topic in ['technical', 'R01', 'recovery', 'guest']:
        check_links(root/f'tasks/test-plans/CuePhys-1.0-{topic}-20261221.md')
    check_links(root/'tasks/archive/PROGRESS-20261221-十二月八日训练与动作库.md')
    data = kb.current()
    stale,missing = kb.health(data)
    assert not stale and not missing
    items = kb.table(data['items'])
    base = kb.load_edition('fbecb0e322113067f8d4')
    original = {i for i,stage in followup.current(base,[]).items() if stage==followup.TECH}
    remaining = {i for i,stage in followup.current(data,[]).items() if stage==followup.TECH}
    assert len(original)==12 and remaining <= original
    assert original-remaining=={'guide.V03','inventory.testcase.t13'}
    for i in original:
        x = items[i]
        assert any(p.startswith('tasks/test-plans/CuePhys-1.0-technical-20261221.md#L') for p in x['assessment']['evidence'])
        assert (x['state']=='待核' and x['assessment']['gap']) if i in remaining else (x['state']=='已核' and x['assessment']['scope']=='实测记录')
    assert '暂缓' in json.dumps(items['inventory.releasecheck.r17']['assessment'],ensure_ascii=False)
    print('Local links, technical queue 12 to 10, two scoped checks, R17 paused')
