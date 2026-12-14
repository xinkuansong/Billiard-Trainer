"""Run scan.sh at repository root. Inputs are read only. Detailed output stays local."""
from pathlib import Path
import json, csv, re, gzip, plistlib, hashlib
from collections import defaultdict,Counter

T=Path(__file__).resolve().parent
O=Path("output/i18n-20261213")
R=Path("CuePhys/Resources")
han=re.compile('[一-鿿]')
def count(s): return len(han.findall(s))
def group(p):
    parts=Path(p).parts
    return '/'.join(parts[:3]) if parts[0]=='CuePhys' and parts[1] in ('Features','Core','Data') else '/'.join(parts[:2]) if parts[0]=='CuePhys' else parts[0]
def load(p): return json.loads(p.read_text())
def table(name,head,rows):
    with name.open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.writer(f,lineterminator='\n'); w.writerow(head); w.writerows(rows)
def walk(x,k=''):
    if isinstance(x,str):
        if han.search(x): yield k,x
    elif isinstance(x,list):
        for i,v in enumerate(x):yield from walk(v,k+'['+str(i)+']')
    elif isinstance(x,dict):
        for i,v in x.items():yield from walk(v,k+'.'+i if k else i)
def totals(values):
    return [len(values),len(set(values)),sum(map(count,values)),sum(map(count,set(values)))]
rows=sorted(map(json.loads,(O/'swift.jsonl').read_text().splitlines()))
swifts=[p for root in ['CuePhys','CuePhysLiveActivity','Packages'] for p in Path(root).rglob('*.swift') if '.build' not in p.parts]
groups=defaultdict(list)
for p in swifts:groups[group(p)]
for r in rows: groups[group(r[0])].append(r)
def sw(d):
    c=Counter(r[2] for r in d)
    return [len({r[0] for r in d}),*totals([r[-1] for r in d]),c['ui'],c['raw'],c['diagnostic?'],sum('{…}' in r[-1] for r in d)]
table(T/'swift.csv',['目录','有汉字文件','出现','去重','汉字','去重汉字','常见UI调用','枚举原值','疑似诊断','插值'],[[k,*sw(d)] for k,d in sorted(groups.items(),key=lambda x:-len(x[1]))]+[['全部',*sw(rows)]])
table(O/'swift-locations.csv',['path','line','type','call','template'],rows)
resources=defaultdict(list); units=[]; locations=[]; checked=Counter()
for p in sorted(R.rglob('*')):
    if not p.is_file(): continue
    part=p.relative_to(R).parts
    if p.suffix not in ('.json','.storekit','.plist','.strings','.xcstrings') and not p.name.endswith('.json.gz'): continue
    if p.suffix=='.gz': obj=json.loads(gzip.decompress(p.read_bytes()))
    elif p.suffix=='.plist': obj=plistlib.loads(p.read_bytes())
    else: obj=load(p)
    key=part[0] if len(part)>1 else p.name
    if p.name=='index.json' and key in ['Drills','Plans']:key+='/index'
    checked[key]+=1
    for path,s in walk(obj):
        resources[key].append(s)
        if key in ['Drills','Plans']:
            units.append((obj['id'],path,s))
        locations.append((str(p),path,s))
table(O/'resource-locations.csv',['path','key','source'],locations)
table(T/'resources.csv',['对象','文件','出现','去重','汉字','去重汉字'],[[k,n,*totals(resources[k])] for k,n in checked.items()])
drills=[d for cat in load(R/'Drills/index.json')['categories'] for d in cat['drills']]
plans=[d['id'] for d in load(R/'Plans/index.json')['plans']]
stats=[]
for folder,ids in [('Drills',drills),('Plans',plans)]:
    assert len(ids)==len(set(ids))
    paths={p.stem:p for p in (R/folder).rglob('*.json') if p.name!='index.json'}
    assert set(ids)==paths.keys()
    for i in ids:
        obj=load(paths[i]); assert obj['id']==i
        words=[s for item,k,s in units if item==i]
        stats.append([i,obj['nameZh'],obj['nameEn'],*totals(words),sum(count(s) for item,k,s in units if item==i and k.startswith('tutorial.')),hashlib.sha256(paths[i].read_bytes()).hexdigest()])
table(T/'content.csv',['ID','简中','现有英文名','出现','去重','汉字','去重汉字','精讲汉字','源SHA256'],stats)
patterns={'固定区域':'zh_CN|zh-CN|zh_Hans|zh-Hans','中文名':r'\.nameZh\b|drillNameZh|phaseZh','日期格式':r'\.dateFormat\s*=','通知与活动':'UNMutableNotificationContent|ActivityAttributes|ActivityConfiguration','可访问性':'accessibility(Label|Hint|Value)','方向语义':'DrillCopyDisplay|PocketDisplay','持久化原值':r'unitLabel\s*==|\.rawValue\s*==\s*"[^"]*[一-鿿]'}
hits=[]
for p in sorted(swifts):
    for n,line in enumerate(p.read_text().splitlines(),1):
        if line.strip().startswith('//'): continue
        for kind,pat in patterns.items():
            if re.search(pat,line):hits.append([kind,str(p),n])
for p in sorted([Path('backend/server.js'),*Path('backend/src').rglob('*.js')]):
    for n,line in enumerate(p.read_text().splitlines(),1):
        if han.search(line) and re.search('message\\s*:|error\\s*:|new Error\\(',line):hits.append(['后台中文候选',str(p),n])
table(T/'risks.csv',['线索','文件','行'],hits)
print('swift',len(swifts),sw(rows),'assets',sum(checked.values()),'locations',len(locations),'drills/plans',len(drills),len(plans))
print(Counter(k for k,_,_ in hits))
print('drills/plans',totals([s for i,k,s in units]),'tutorial',totals([s for i,k,s in units if k.startswith('tutorial.')]))
