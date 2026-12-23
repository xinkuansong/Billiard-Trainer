"""Compare the existing 1412 course traces with the exact lesson input, including units."""
from pathlib import Path
import re,json,hashlib
base=Path('output/product-handbook/tech12/plus/edge')
def read(p):return json.loads(p.read_bytes())
rev=base/'review-edge'
frames=read(rev/'frames.json')
trees={a['name'][:-5]:(rev/'all'/a['fn']) for a in frames if a['name'].endswith('-tree')}
keys=sorted(k[:-6] for k in trees if re.fullmatch('c[0-9]+-(free|pro)-pause',k))
def body(key,name):return trees[key+'-'+name].read_text()

hashes=read(base/'remote-edge/evidence/evidence-sha256.json')
manifest=read(base/'remote-edge/evidence/snapshot-manifest.json')
assert manifest==read(base/'manifest-edge.json')
assert manifest['snapshot_id']=='a01b93a066e70a32cc5ae4b68c6893b2a82bc9af5b86668250be63a90ab17baa'
assert len(keys)==11 and set(keys)=={'c'+i+'-'+r for i in ['010','012','026','042','081'] for r in ['free','pro']}|{'c058-pro'}
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
from compression import zstd
verified=set()
for path,digest in hashes.items():
 if not path.startswith('tests.xcresult/Data/data.'): continue
 raw=(base/'remote-edge/evidence'/path).read_bytes()
 assert hashlib.sha256(raw).hexdigest()==digest
 verified.add(digest)
 if raw.startswith(bytes.fromhex('28b52ffd')):
  verified.add(hashlib.sha256(zstd.decompress(raw)).hexdigest())
byname={f['name']:f for f in frames}
assert all(sum(f['name']==k for f in frames)==1 for k in byname if k.startswith('c0'))
def labels(text):
 return re.findall(r"label: '([^'\n]*)'",text)
def group_scores(text):
 values=labels(text)
 return [(int(m[1]),values[i+1]) for i,s in enumerate(values) if (m:=re.fullmatch(r'第 *(\d+) *组',s))]
lines=[]
for key in keys:
 code=key.split('-')[0]
 drill,=Path('CuePhys/Resources/Drills').glob('*/drill_'+code+'.json')
 assert sha(drill)==manifest['files'][str(drill)]['sha256']
 lesson=read(drill); spec=lesson['sets']['perFormation']
 target=[x['ballsPerRound'] for x in spec for _ in range(x['defaultRounds'])]
 formation=[i+1 for i,x in enumerate(spec) for _ in range(x['defaultRounds'])]
 assert len(target)==lesson['sets']['defaultSets']
 stages=['pause','resume','summary','history','detail']
 methods=set()
 for stage in stages:
  for suffix in ['','-tree']:
   r=byname[key+'-'+stage+suffix]
   assert r['sha']==sha(rev/'all'/r['fn']) and r['sha'] in verified,(r['name'],r['sha'])
   methods.add(r['method'])
 assert len(methods)==1 and read(base/'cases.json')[methods.pop()]=='Passed'
 pause,resume,summary,history,detail=[body(key,s) for s in stages]
 assert "activeTraining.switch', label: '切换到单项视图'" in pause
 assert "activeTraining.switch', label: '切换到总览视图'" in resume
 assert "activeTraining.timerToggle', label: '继续计时'" in pause
 assert "activeTraining.timerToggle', label: '暂停计时'" in resume
 assert history.count("identifier: 'history.drill'")==1
 grid=re.findall(r"setInputGrid', label: '(杆|遍)(\d+), 0/(\d+)(球|次)(?:, 球形：球形(\d+))?'",resume)
 assert len(grid)==len(target),(key,len(grid),len(target))
 row_numbers=[str(i+1) for x in spec for i in range(x['defaultRounds'])]
 for i,row in enumerate(grid):
  shape=formation[i]-1
  assert row[0]==('杆' if spec[shape]['mode']=='repetition' else '遍') and row[1]==row_numbers[i],(key,row)
  assert int(row[2])==target[i] and row[4]==(str(shape+1) if len(spec)>1 else ''),(key,row)
 units={v[3] for v in grid}
 assert len(units)==1
 unit=units.pop()
 assert any(f'0/{len(target)} 组' in l and f'0/{sum(target)}{unit}' in l.replace(' ','') for l in labels(pause))
 expect=[(i+1,'0/'+str(n)+('次' if unit=='次' else '')) for i,n in enumerate(target)]
 assert group_scores(summary)==expect,(key,group_scores(summary))
 assert group_scores(detail)==expect,(key,group_scores(detail))
 seq=[(int(i),int(j)) for i,j in re.findall(r"history\.detail\.formation\.(\d+)', label: '[^'\n]*?球形(\d+)'",detail)]
 assert seq==(list(enumerate(formation,1)) if len(spec)>1 else []),(key,seq)
 lines.append([key,lesson['nameZh'],len(target),'+'.join(str(x['defaultRounds'])+'×'+str(x['ballsPerRound']) for x in spec),sum(target),unit,len(seq)])
print('路径\t课名\t组数\t各球形目标\t合计\t计量\t历史球形标识数')
for row in lines:print(*row,sep='\t')
print('校验结果',len(lines),'条路径',sum(r[2] for r in lines),'个组位',sum(r[6] for r in lines),'个历史球形标识。按角色分别计数，提前结束，均未完成整课。')
