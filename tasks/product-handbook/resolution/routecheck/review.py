"""Run from the project root with python3 -IB. Writes nothing."""
import csv
import difflib
import hashlib
import re
import runpy
import subprocess
from pathlib import Path

here = Path(__file__).resolve().parent
eng = here.parent / 'engineering'
v = runpy.run_path('scripts/verify_v47_ui_baseline.py')
base = 'd4d4bfa6a301a01ef104e109c2838c05a5fa6605'
old = v['parse_hash_manifest'](v['ROUTE_SIGNATURES'])
now = v['current_route_signatures']()
assert ''.join(f'{digest}  {path}\n' for path,digest in now.items()) == (eng/'current-route.sha256').read_text()
assert subprocess.check_output(['git','show',base+':docs/design/v47/route-surface-signatures.sha256']) == v['ROUTE_SIGNATURES'].read_bytes()
assert len(old) == len(v['ROUTE_SIGNATURES'].read_text().splitlines())
print('signatures',len(old),'->',len(now))
def window(text):
    lines = text.splitlines()
    return [s.strip() for i,line in enumerate(lines)
            if re.search(r'NavigationLink|\.navigationDestination|\.sheet\(|\.fullScreenCover\(|args\.contains\(|hasPrefix\("-deeplink',line)
            or re.fullmatch(r'case\s+[A-Za-z]\w*(?:\([^)]*\))?',line.strip(),re.ASCII)
            for s in lines[i:i+7] if s.strip()]

def digest(rows):
    return hashlib.sha256('\n'.join(rows).encode()).hexdigest()

raw = []
pbx = Path('CuePhys.xcodeproj/project.pbxproj').read_text()
for path in sorted(now.keys() | old.keys()):
    if path in old:
        before = window(subprocess.check_output(['git','show',base+':'+path]).decode())
        assert digest(before) == old[path],path
    else:
        before = []
    after = window(Path(path).read_text())
    if path in now:
        assert digest(after) == now[path],path
    if now.get(path) == old.get(path):
        continue
    assert f'/* {Path(path).name} in Sources */,' in pbx,path
    kind = 'enter' if path not in old else 'exit' if path not in now else 'change'
    print(kind,path)
    raw.append(f'{path} baseline match {path in old}')
    raw.extend(difflib.unified_diff(before,after,'commit','worktree',n=1))
assert '\n'.join(raw).strip() == (eng/'route-window-diffs.txt').read_text().strip()
print('old/new hashes, window diff and changed file Sources references matched')
rows = list(csv.DictReader(v['ROUTE_COVERAGE'].open()))
assert len(rows) == len(set(r['view'] for r in rows))
print('coverage rows',len(rows),'legacy placeholder rows',sum(bool(re.search('planned:|new-v47-',str(r))) for r in rows))
writes = v['current_write_surface_files']()
assert writes == (eng/'current-write.txt').read_text().splitlines()
tracked = v['WRITE_SURFACES'].read_text().splitlines()
assert set(tracked)-set(writes) == {'CuePhysTests/BTShotHUDBarRenderTests.swift','CuePhysTests/V29W6HistoryStatisticsKindTests.swift'}
export = sorted(str(p) for d in ('CuePhysTests','CuePhysUITests') for p in Path(d).rglob('*.swift') if 'SequenceVideoExporter.exportVideo(' in p.read_text())
print('write',len(tracked),'->',len(writes),'including direct video calls',len(set(export)|set(writes)))
print('undetected',sorted(set(export)-set(writes)))
for key in ('screenshots','routes','write_surfaces'):
    try:
        print(key,v['verify_'+key]())
    except SystemExit as exc:
        print(key,'exit',exc.code)
with (here/'candidate.tsv').open() as stream:
    proposals = list(csv.DictReader(stream,delimiter='\t'))
assert len(proposals) == len(set(r['view'] for r in proposals))
tests = '\n'.join(p.read_text() for p in Path('CuePhysUITests').rglob('*.swift'))
for row in proposals:
    assert any(r['view']==row['view'] for r in rows)
    suite,method = row['test_anchor'].split('/')
    assert re.search(r'(?:class|extension) '+suite+r'\b(?:(?!\n}).)*?func '+method+r'\(',tests,re.S),method
print('existing host and test symbols',len(proposals))
