"""Check the pilot input contracts and route candidate strings to owners for review."""
import csv,hashlib,json,collections
from pathlib import Path
root=Path(__file__).resolve().parents[3]
plan=root/'tasks/i18n-20261213/plan-v1'
out=root/'output/i18n-20261213/current'
def read(path):
    with path.open(encoding='utf-8-sig') as f:return list(csv.reader(f))[1:]
owners=read(plan/'swift-owners.csv')
owner={r[1]:r[0] for r in owners}
assert len(owner)==len(owners) and len(set(owner.values()))==53
packages=read(plan/'content-queue.csv')
assert len({r[2] for r in packages})==len(packages)==86
for row in packages:
    data=(root/row[-2]).read_bytes()
    assert hashlib.sha256(data).hexdigest()==row[-1] and json.loads(data)['id']==row[2],row[2]
p=json.loads((root/'CuePhys/Resources/Plans/plan_beginner.json').read_text())
lesson=next(l for s in p['stages'] for l in s['lessons'] if l['id']=='plan_beginner.stage03.lesson01')
assert [(d['drillId'],d['dose']['formations'][0]['rounds']) for ph in lesson['phases'] for d in ph.get('drills',[])]==[('drill_c001',5),('drill_c010',7)]
locations=[json.loads(line) for line in (out/'scan.jsonl').read_text().splitlines()]
counts=collections.Counter()
entry=collections.Counter()
def review_entry(file, kind, value):
    # Pre-integration scan. Keep storage values separate even if also rendered.
    name=Path(file).name
    if name=='SettingsView.swift' and kind=='raw':
        return '稳定值兼展示'
    if name=='RootView.swift' and value!='正在准备…':
        return '测试入口或诊断'
    if name=='CuePhysApp.swift' or (name=='ProfileView.swift' and value=='台球小王子'):
        return '测试入口或诊断'
    if name in {'AppRouter.swift','MainTabView.swift','SettingsView.swift','ProfileView.swift','UserPreferences.swift','RootView.swift'}:
        return '展示'
    raise ValueError(file)

with (out/'review.csv').open('w',encoding='utf-8-sig') as f:
    w=csv.writer(f);w.writerow(['主批','文件','位置','分类','调用','候选'])
    for file,line,kind,call,value in locations:
        group=owner.get(file, 'L1' if 'Localization/' in file else 'P1')
        category={'ui':'展示','raw':'稳定值','diagnostic?':'诊断候选'}.get(kind,'需核实')
        if group=='L2':
            category=review_entry(file,kind,value)
            entry[category]+=1
        w.writerow([group,file,line,category,call,value]);counts[category]+=1
    for file,key,value in read(out.parent/'resource-locations.csv'):
        group=next((r[0] for r in packages if r[-2]==file),None)
        if not group:group=next((g for part,g in [('Products.storekit','E2'),('Info.plist','L1'),('Theory/','Y1'),('DrillBoards/','D1')] if part in file),'P1')
        w.writerow([group,file,key,'资源待核','',value]);counts['资源待核']+=1
print(len(owner),'assigned Swift files;',len(packages),'verified content IDs and hashes; stage03.lesson01 ok')
print(dict(counts))
print('L2 pre-integration',dict(entry))
print('New files for P1:',sorted({row[0] for row in locations}-set(owner)))
