"""Independent readback of W28 or W29 image experiments, not the sync probe."""
from pathlib import Path
from statistics import median
from hashlib import sha256
import json,sys

if not __debug__:
    raise RuntimeError("requires assertions")
root=Path('output/local-test-runs/bf958646a27a4707838f98107f5c1760/evidence')
assert sys.argv[1:] in ([],['W29'])
wave='W29' if sys.argv[1:] else 'W28'
if wave=='W29':
    root=Path('output/local-test-runs/f566ea69528e40d6bd0fd440454778f3/evidence')
files={}
def read(path):
    b=path.read_bytes()
    files[str(path)]=sha256(b).hexdigest()
    return json.loads(b)
summary={}
for view in ['third','first']:
    start=read(root/wave/(view+'-start.json'))
    assert start['source']==['8576121e91a43a17cc4268ff5af826eda4721fa38aa513507b88cc126e7b1b49']
    assert start['filter']==False and start['profile']=='R' and view+'Person' in start['view']
    raw=read(root/wave/(view+'.json'))
    assert (raw['w'],raw['h'],raw['aa'])==(2360,1640,4)
    b=raw['batches']
    assert [v['arm'] for v in b]==[0,0,0,1,1,0,0,1,1,0,0,1,1,0,0,0,2 if wave=="W28" else 0,0]
    assert all(len(v['gpu'])==4 and min(v['gpu'])>0 and v['sameCamera'] and v['thermal']==0 for v in b)
    digs={v['digest'] for v in b if v['arm']!=2}
    if wave=='W28':assert len(digs)==1 and b[16]['digest'] not in digs
    t=[median(r['gpu']) for r in b]
    def pct(i,j):
        return 100*(1-t[j]/t[i])
    paired=[pct(i,i+1) if b[i]['arm']==0 else pct(i+1,i) for i in range(2,14,2)]
    noise=max(abs(pct(0,1)),abs(pct(14,15)))
    summary[view]=dict(baselineMs=median(t[i] for i in range(2,14) if b[i]['arm']==0),
        candidateMs=median(t[i] for i in range(2,14) if b[i]['arm']==1),
        ABpct=median(paired[::2]),BApct=median(paired[1::2]),filter=start['filter'],sampledSpeed=start['speed'],selected=start['selected'],
        recordedDigests=sorted(digs),sameAB=len(digs)==1,pairs=paired,pairedMedianPct=median(paired),sameVersionMaxAbsPct=noise,
        faster=sum(v>0 for v in paired),controlReductionPct=pct(17,16) if wave=='W28' else None,meetsImprovement=len(digs)==1 and median(paired)>max(5,noise))
sync=[]
if wave=='W29':
    done=read(root/'W29/done.json')
    assert done['status']=='ended' and len(done['values'])==10
    for v in done['values']:
        sync.append({k:v[k] for k in ['requested','target','same','cpu','elapsed','hits']})
    base=Path('output/local-test-runs/8a51b7e76e294236a7cdaafc5fcc48f6/evidence/W27/TaiNi-0.surface')
    alt=root/'stream.surface'
    for p in (base,alt):
        files[str(p)]=sha256(p.read_bytes()).hexdigest()
    def non_rect(p):
        s=p.read_text()
        return (s[:s.index('float v62RectIrradiance(')],s[s.index('float3 v62PanelDiffuse('):])
    assert non_rect(base)==non_rect(alt)
print(json.dumps(dict(source=files,views=summary,sync=sync,syncDone=(root/wave/'done.json').exists()),indent=2))
