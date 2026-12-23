"""Check 1413 on top of the queue receipt and verified XCTest export, without starting the app."""
import json,hashlib,re,collections,csv
from pathlib import Path
from compression import zstd
out=Path('output/product-handbook/tech12/focus')
folder=Path(__file__).parent
rev=out/'review-focus'
ev=out/'remote-focus/evidence'
def read(f):return json.loads(f.read_bytes())
def sha(raw):return hashlib.sha256(raw).hexdigest()
a=read(out.parent/'plus/edge/manifest-edge.json')
m=read(out/'manifest-focus.json')
assert read(ev/'snapshot-manifest.json')==m and m['snapshot_id']=='9d886013102795ebb6abaa59b6edbd6001a328fe46f55f9fc688e1c7a2c71e7b'
assert set(a['files'])==set(m['files'])
diff=[k for k,v in m['files'].items() if v!=a['files'][k]]
assert set(diff)=={'CuePhys/App/RootView.swift','CuePhysUITests/CueLanguageUITests.swift'}
assert all(sha((out/'delta'/k).read_bytes())==m['files'][k]['sha256'] for k in diff)
print('inputs',len(m['files']),'delta',*diff)
cases=read(out/'cases.json')
passed={k for path in ['history','after','guest','plus','plus/edge'] for k,v in read(out.parent/path/'cases.json').items() if v=='Passed'}
assert len(passed)==85 and set(cases).isdisjoint(passed)
print('prior methods excluded',len(passed),'current',dict(collections.Counter(cases.values())))
manifest=read(ev/'evidence-sha256.json')
verified=set()
for path,digest in manifest.items():
 raw=(ev/path).read_bytes()
 assert sha(raw)==digest
 if not path.startswith('tests.xcresult/Data/data.'):continue
 verified.add(digest)
 if raw.startswith(bytes.fromhex('28b52ffd')):
  verified.add(sha(zstd.decompress(raw)))
frames=read(rev/'frames.json')
screens={};trees={};methods={}
for f in frames:
 path=rev/'all'/f['fn'];name=f['name']
 if not name.startswith('focus-'): continue
 assert sha(path.read_bytes())==f['sha'] and f['sha'] in verified
 isTree=name.endswith('-tree')
 key=name.removesuffix('-tree')
 target=trees if isTree else screens
 assert key not in target and methods.setdefault(key,f['method'])==f['method'] and f['method'] in cases
 target[key]=path
assert screens.keys()==trees.keys()
print('evidence hashes',len(manifest),'screen/tree pairs',len(screens))
with (folder/'pairs.tsv').open('w') as f:
 print('名称','用例','截图','控件树',sep='\t',file=f)
 for key in sorted(screens):print(key,methods[key].split('/')[-1],screens[key].name,trees[key].name,sep='\t',file=f)
for k in sorted(cases):print(k.split('/')[-1],sum(v==k for v in methods.values()),cases[k])
names={}
for file,meta in m['files'].items():
 if not file.startswith('CuePhys/Resources/Drills/') or not file.endswith('.json'):continue
 p=Path(file)
 if not p.name.startswith('drill_'):continue
 assert sha(p.read_bytes())==meta['sha256']
 o=read(p)
 if o.get('isPremium'):names[o['nameZh']]=o['id']
before=read(folder.parent/'plus/paired-benefits.json')
assert names==before['source'] and len(names)==30
missing=set(names)-set(before['rows']['drills'])
assert len(missing)==7
orders={};seen={}
for role in ['offer','member']:
 key='focus-'+role+'-drills-page-'
 pages=sorted((n for n in trees if n.startswith(key)),key=lambda x:int(x[len(key):]))
 order=[]; seen[role]=collections.defaultdict(list)
 for ix,n in enumerate(pages):
  assert n==key+str(ix)
  text=trees[n].read_text().split("identifier: '进阶动作精讲'")[-1].split('subscription.catalog.done')[-1]
  visible=[]
  for line in text.splitlines():
   if not line.strip().startswith('StaticText,'):continue
   coords=re.search(r'\{\{[-\d.]+, ([-\d.]+)\}, \{[\d.]+, ([\d.]+)\}\}',line)
   match=re.search("label: '([^']+)'",line)
   if not match or not coords:continue
   if 139 < float(coords[1])+float(coords[2])/2 < 852:
    assert match[1] in names
    visible.append(match[1])
    seen[role][match[1]].append(str(ix))
  assert visible and len(visible)==len(set(visible))
  overlap=max(i for i in range(min(len(order),len(visible))+1) if i==0 or order[-i:]==visible[:i])
  print(n,len(visible),visible[0],visible[-1],'overlap',overlap)
  assert overlap or ix==0
  order.extend(visible[overlap:])
 orders[role]=order
 print(role,len(order),'missing',sorted(set(names)-set(order)))
assert orders['offer']==orders['member']
order=orders['offer']
assert len(order)==30 and set(order)==set(names)
with (folder/'catalog.tsv').open('w') as f:
 print('顺序','动作ID','名称','购买页画面','已购页画面','1411未见',sep='\t',file=f)
 for i,k in enumerate(order,1):print(i,names[k],k,','.join(seen['offer'][k]),','.join(seen['member'][k]),'补齐' if k in missing else '',sep='\t',file=f)
print('30 in same order, previously missing',','.join(k for k in order if k in missing))
