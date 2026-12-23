"""Audit the independent rack-only test and compare with the archived failed probe."""
from pathlib import Path
import hashlib,json,re
from compression import zstd
d=Path('output/product-handbook/tech12/focus/rack')
b=Path(__file__).parent
def read(p):return json.loads(p.read_bytes())
def digest(data):return hashlib.sha256(data).hexdigest()
ev=d/'remote-rack/evidence'
review=d/'review-rack'
frozen=read(d.parent/'manifest-focus.json')
m=read(d/'manifest-rack.json')
assert m==read(ev/'snapshot-manifest.json') and m['snapshot_id']=='fac8469024161f93015548d863e0a200da86aab5b7c8d5c845420253570fead6'
assert set(m['files'])==set(frozen['files']) and [k for k in m['files'] if m['files'][k]!=frozen['files'][k]]==['CuePhysUITests/CueLanguageUITests.swift']
only,=read(d/'cases.json').items()
name,result=only
assert name.endswith('/testFocusMultiRack') and read(d.parent/'cases.json')[name]=='Failed'
print('1414',name,result,'only, UI script only changed')
verified=set()
manifest=read(ev/'evidence-sha256.json')
for path,h in manifest.items():
 raw=(ev/path).read_bytes()
 assert digest(raw)==h
 if path.startswith('tests.xcresult/Data/data.'):
  verified.add(h)
  if raw.startswith(bytes.fromhex('28b52ffd')):verified.add(digest(zstd.decompress(raw)))
frames=read(review/'frames.json')
pairs={}
for f in frames:
 if f['name'].startswith('focus-rack-'):
  key=f['name'][11:]
  file=review/'all'/f['fn']
  assert f['method']==name and digest(file.read_bytes())==f['sha'] and f['sha'] in verified
  assert key not in pairs
  pairs[key]=file
keys={k for k,p in pairs.items() if p.suffix=='.png'}
assert set(k+'-tree' for k in keys)==pairs.keys()-keys
print(len(manifest),'digests',len(keys),'pairs',sorted(keys))
def tree(k):return pairs[k+'-tree'].read_text()
def probe(k):
 # Contained in the runner log, since the AX debug rendering may abbreviate long values.
 return next(a for a in tree(k).splitlines() if "identifier: 'multiBall.mergeState'" in a)
for k in ['switch','visible','limit','kept','next-launch','gate','return']:
 if k in keys:
  print(k,[l.split('0x')[-1].split(', ',1)[-1][:105] for l in tree(k).splitlines() if any(t in l for t in ['dailyClearance.menuScroll','multiBall.next','继续当前局','今日免费次数已用完','剩余 0 局','subscription.close'])][:4])
if result=='Passed':
 assert set(['initial','switch','visible','limit','kept','next-launch','gate','return'])<=keys
 text=(ev/'tests.log').read_text()
 assert 'FOCUS-RACK-KEPT' in text
 def values(key):
  return re.findall(r'^\s+'+key+r' = ([^;]+);',text,re.M)
 for key in ['view','question','session','number','used','scoreCount']:
  parts=values(key)
  assert len(parts)==3,(key,len(parts))
  if key=='view':assert parts==['2D','3D','3D']
  else:assert len(set(parts))==1
  if key in ['number','used']:assert parts[0]=='1'
  if key=='scoreCount':assert parts[0]=='0'
  print(key,parts if key not in ('session','question') else 'same')
 assert '继续当前局' in tree('limit') and '今日免费次数已用完' in tree('limit')
 assert all('剩余 0 局' in tree(k) for k in ['next-launch','return'])
 assert 'subscription.close' in tree('gate')
 print('same rack retained and zero allowance after repeated launch, offer dismissed')
