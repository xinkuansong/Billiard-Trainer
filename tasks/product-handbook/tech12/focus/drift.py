"""Compare frozen application inputs without treating them as a current build."""
from pathlib import Path
import hashlib,csv,json
b=Path(__file__).parent
d=Path('output/product-handbook/tech12/focus')
def digest(p):
 if not p.is_file():return '-'
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def snapshot(p):
 return json.loads(p.read_bytes())['files']
first=snapshot(d.parent/'plus/edge/manifest-edge.json')
second=snapshot(d/'manifest-focus.json')
assert len(first)==len(second)==5282
hosts=[x['view'] for x in csv.DictReader((b.parent/'qa/hosts.tsv').open(),delimiter='\t')]
assert len(hosts)==len(set(hosts))==13
selected={h:next(p for p in first if p.startswith('CuePhys/') and p.endswith('/'+h+'.swift')) for h in hosts}
rows={p:digest(Path(p)) for p in second}
with (b/'source-delta.tsv').open('w') as f:
 print('冻结输入','1412','1413','核查时',sep='\t',file=f)
 for p in sorted(rows):
  if first[p]['sha256']!=rows[p] or second[p]['sha256']!=rows[p]:
   print(p,first[p]['sha256'],second[p]['sha256'],rows[p],sep='\t',file=f)
for k,files in [('1412',first),('1413',second)]:
 outside=[p for p in files if files[p]['sha256']!=rows[p]]
 print(k,len(outside),'different or missing',*[h for h,p in selected.items() if p in outside],'host differences')
 print('Swift:',', '.join(Path(p).stem for p in outside if p.startswith('CuePhys/') and p.endswith('.swift')))
 print('13 navigation hosts',sum(p not in outside for p in selected.values()),'matching')
if (d/'rack/manifest-rack.json').is_file():
 other=snapshot(d/'rack/manifest-rack.json')
 assert other.keys()==second.keys()
 assert [p for p in other if other[p]!=second[p]]==['CuePhysUITests/CueLanguageUITests.swift']
 print('1414 vs 1413: same except one UI script')
