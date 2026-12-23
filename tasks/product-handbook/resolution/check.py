"""Read-only acceptance for the 1.0 handbook changes. Run from the repository root."""
import csv
import json
import re
import sys
from pathlib import Path
from urllib.parse import unquote
from collections import Counter

here = Path(__file__).resolve().parent
book = here.parent
root = book.parents[1]
sys.path.insert(0, str(root/'scripts/handbook'))
import kb
import followup

d = kb.current()
stale, missing = kb.health(d)
assert not stale and not missing, (stale, missing)
items = kb.table(d['items'])
rows = list(items.values())
assert not [x['id'] for x in rows if x['state']=='冲突']
assert not [c['id'] for x in rows for c in x['claims'] if c['review_state']!='已复核']
assert items['drill_c042']['state'] == items['view.RoomStyleSelectionView']['state'] == '已核'
assert any(c['kind']=='决定' and '已废止' in c['value'] for c in items['drill_c042']['claims'])
assert any(c['key']=='V04.sequence' and '四次台面衔接一致' in c['value'] for c in items['guide.V04']['claims'])
assert '4/155' in items['guide.V03']['assessment']['finding']
assert '走位Ⅱ' in items['inventory.testcase.t08']['claims'][0]['value']
cache = items['trace.cache']
assert cache['assessment']['scope'] == '静态实现' and '串行队列' in cache['assessment']['finding']
for name in ('asset.camera','asset.decal','view.SubscriptionView','daily','trace.daily','trace.cache'):
    assert items[name]['state']=='已核',name
assert items['guide.V11']['state']=='已核' and items['guide.V11']['assessment']['scope']=='实测记录'
assert {'visual','retest'} == {c['key'] for c in items['guide.V11']['claims'] if 'ZDIV' in c['conditions']}
for key in ['inventory.releasecheck.r10','inventory.testcase.t01','inventory.evidence.visual']:
    assert items[key]['state']=='待核' and items[key]['assessment']['gap'],key
old = kb.load_edition('0e5dbcfd2eefaa534793')
assert {x['id'] for x in old['items'] if x['state']=='冲突'} == {'view.RoomStyleSelectionView','drill_c042'}
assert 'followup' not in old
queues = followup.current(d, stale)
assert set(queues) == {x['id'] for x in rows if x['state']=='待核'}
assert set(queues.values()) == set(followup.GROUPS) and not d['followup']['unassigned']
folder = kb.DOC/'editions'/d['generation']
for f in ['catalog.tsv','pending.tsv']:
    with (folder/f).open() as file:
        tab = list(csv.DictReader(file,delimiter='\t'))
        assert len(tab) == (len(items) if f=='catalog.tsv' else len(queues))
        assert {x['id']:x['stage'] for x in tab if x['stage']} == queues
site = (folder/'index.html').read_text()
visible = json.loads(site.partition('<script id="data" type="application/json">')[2].partition('</script>')[0])
assert {x['id']:x['stage'] for x in visible['items'] if x.get('stage')} == queues
opening = (book/'depth/OPEN.md').read_text()
found = re.findall(r'#item/([\w.-]+)\)',opening)
assert d['generation'] in opening and len(found)==len(queues) and set(found)==set(queues)
assert all(f'## {s} · {n}' in opening for s,n in Counter(queues.values()).items())
for md in (book/'CURRENT.md',book/'depth/OPEN.md',here/'RESULT.md',here/'R01.md',
           root/'tasks/test-plans/CuePhys-1.0-evidence-20261221.md',
           here/'NEW-SESSION.md', here/'w572/REPORT.md', root/'tasks/i18n-20261213/current/WAVE572-RETEST.md',
           root/'tasks/archive/PROGRESS-20261221-商店与审核访问.md'):
    for link in re.findall(r'\]\(([^)]+)\)',md.read_text()):
        if link.startswith(('https://','http://','#')): continue
        target = md.parent/unquote(link.split('#')[0])
        assert target.exists(),(md,link)
print(d['generation'], len(items),'items',sum(len(x['claims']) for x in rows),'reviewed claims')
print(Counter(x['state'] for x in rows))
print(Counter(queues.values()))
print('PASS edition history, links, pending.tsv, catalog.tsv, visible data and OPEN.md')
