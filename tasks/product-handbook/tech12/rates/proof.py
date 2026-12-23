"""Read-only evidence checks. Run in repository root with Python 3.14."""
from pathlib import Path
from compression import zstd
from hashlib import sha256
import collections, json, sys
root=Path("output/product-handbook/tech12")
d=root/"rates"
read=lambda p:json.loads(p.read_bytes())
sha=lambda b:sha256(b).hexdigest()
m=read(d/'manifest-rates.json')
base=read(d/'cancelled/manifest-rates.json')
j=read(d/'cancelled/receipt/job.json')
assert j['state']=='cancelled' and 'started_at' not in j and j['sequence']==1416
changes={p for p,v in m['files'].items() if v!=base['files'][p]}
assert changes=={'CuePhysUITests/V54ScheduleUITests.swift','CuePhys/Features/Training/Views/TrainingSummaryView.swift','CuePhys/Core/Components/BTShareCard.swift','CuePhys/Features/Training/Views/TrainingShareView.swift'}
assert all(sha((d/'delta'/p).read_bytes())==m['files'][p]['sha256'] for p in changes)
passed={k for path in ['history','after','guest','plus','plus/edge','focus','focus/rack'] for k,v in read(root/path/'cases.json').items() if v=='Passed'}
selectors=(d/'selectors-rates').read_text().splitlines()
assert len(set(selectors))==len(selectors)==7 and set(selectors).isdisjoint(passed)
print('excluded',len(passed),'passed methods. 1416 cancelled before start. 1417',len(m['files']),'inputs and',len(selectors),'new selectors')
for p in ["CuePhys/Core/Components/BTShareCard.swift","CuePhys/Core/Components/BTSetInputGrid.swift","CuePhys/Features/Training/Views/TrainingSummaryView.swift","CuePhys/Features/Training/Views/TrainingShareView.swift","CuePhys/Features/Training/Views/DrillRecordView.swift","CuePhys/Features/History/Views/TrainingDetailView.swift","CuePhys/Features/History/Views/StatisticsDetails.swift","CuePhys/Data/Services/StatisticsInsights.swift","CuePhysTests/ShareCardImageRendererTests.swift","CuePhysTests/HistoryViewModelTests.swift","CuePhysTests/ActiveTrainingViewModelTests.swift","CuePhysTests/V54ScheduleDomainTests.swift","CuePhysUITests/CueLanguageUITests.swift","CuePhysUITests/V54ScheduleUITests.swift"]:
 assert sha(Path(p).read_bytes())==m['files'][p]['sha256'],p
print('8 production and 6 test files match frozen inputs')
def verify_pairs(folder,key,prefix):
 ev=folder/('remote-'+key)/'evidence'
 rev=folder/('review-'+key)
 cases=read(folder/'cases.json')
 manifest=read(ev/'evidence-sha256.json')
 rows=[r for r in read(rev/'frames.json') if r['name'].startswith(prefix)]
 need={r['sha'] for r in rows}
 for path,digest in manifest.items():
  raw=(ev/path).read_bytes()
  assert sha(raw)==digest,path
  if not path.startswith('tests.xcresult/Data/data.'):continue
  need.discard(digest)
  if need and raw.startswith(bytes.fromhex('28b52ffd')):need.discard(sha(zstd.decompress(raw)))
 assert not need,need
 screens={};trees={};methods={}
 for row in rows:
  p=rev/'all'/row['fn'];s=row['name'];method=row['method']
  assert sha(p.read_bytes())==row['sha']
  n=s.removesuffix('-tree').removesuffix('-accessibility')
  dst=screens if p.suffix=='.png' else trees
  assert n not in dst and methods.setdefault(n,method)==method and method in cases
  dst[n]=p
 assert screens.keys()==trees.keys()
 print(key,'hashes',len(manifest),'named pairs',len(trees),sorted(trees))
 return {k:p.read_text() for k,p in trees.items()}
if 'old' in sys.argv:
 folder=root/'plus'
 data=verify_pairs(folder,'plus','rest-')
 log=(folder/'remote-plus/evidence/tests.log').read_text().splitlines()
 assert 'testBookRestAfterPermissionAndForeground' in log[4713] and '不允许' in log[4736] and 'passed (' in log[4786]
 for k,t in [('rest-without-prompt','0:55'),('rest-after-foreground','0:49')]:
  assert all(x in data[k] for x in ('最小化组间休息','增加 30 秒休息时间','完成休息',t))
  print(k,t)

if 'new' in sys.argv:
 job=read(d/'remote-rates/job.json')
 assert job['sequence']==1417 and job['spec']['snapshot_id']==m['snapshot_id']
 assert job['spec']['tests']==selectors
 cases=read(d/'cases.json')
 assert set(cases)==set(selectors)
 print('1417',collections.Counter(cases.values()))
 data=verify_pairs(d,'rates','')
 if cases[selectors[5]]=='Passed':
  for name,values in {
     'rates-summary':['整体成功率','4/15','7 组 · 4/105','5 组 · 0/50',"label: '3'","label: '%'","label: '4%'"],
     'rates-history':['4/105','0/50','3%','4%','成功率'],
     'rates-statistics':['基础、12 组、4/155 球、3%','定杆停点、4%、1 天 · 7 组 · 4/105球','半台直线球、0%、1 天 · 5 组 · 0/50球']
  }.items():
   for term in values: assert term in data[name],(name,term)
   print(name,'OK',*values)
 if cases[selectors[6]]=='Passed':
  for k in ['rates-guide-before','rates-guide-return']:
   for term in ['定杆停点, 0/7 组, 2/105 球','第 1/7 杆','继续计时','杆1进球','杆1总球']:
    assert term in data[k],(k,term)
  print("training tutorial draft and paused timer preserved")
