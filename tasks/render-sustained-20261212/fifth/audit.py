"""Audit saved frames and paired command intervals only. No Metal dispatch."""
import hashlib, json, math, struct, sys
from pathlib import Path
from statistics import median

if not __debug__:
    raise RuntimeError("Assertions required")
root=Path(sys.argv[1])
digests={}


def read(name):
    blob=(root/name).read_bytes()
    digests[name]=hashlib.sha256(blob).hexdigest()
    return blob


for f,sha in json.loads(read('inputs.json')).items():
    assert hashlib.sha256(Path(f).read_bytes()).hexdigest()==sha,f
for f in ['balls.bin','camera.bin']:
    read(f)
W,H=2360,1640
def p95(values):
    return sorted(values)[math.ceil(len(values)*.95)-1]


def stats(rows,diagnostic):
    assert len(rows)==18
    groups={'aa':[],'ab':[],'ba':[]}
    samples=[[],[]]
    tail=set()
    thermals=set()
    for j in range(9):
        pair=rows[2*j:2*j+2]
        noise=j in [0,4,8]
        assert all(r['noise']==noise and r['pair']==j for r in pair)
        assert [r['arm'] for r in pair]==([1,0] if j in (2,4,5,7) else [0,1])
        a,b=sorted(pair,key=lambda r:r['arm'])
        tail.add(a['tail'])
        assert (a['tail']==b['tail'])==(noise or not diagnostic)
        for r in pair:
            thermals.add(r['thermal'])
            assert len(r['ms'])==12 and len(r['warm'])==4
            assert all(x>0 and math.isfinite(x) for x in r['ms']+r['warm'])
            if not noise:
                samples[r['arm']].extend(r['ms'])
        key='aa' if noise else 'ab' if pair[0]['arm']==0 else 'ba'
        groups[key].append(100*(1-sum(b['ms'])/sum(a['ms'])))
    assert len(tail)==1
    values=groups['ab']+groups['ba']
    limit=max(5,2*median(map(abs,groups['aa'])))
    ok=median(values)>limit and sum(x>0 for x in values)>=5 and min(median(groups[k]) for k in ('ab','ba'))>0
    return dict(pairs=groups,medianSaving=median(values),threshold=limit,positive=sum(x>0 for x in values),
                aboveNoise=ok,diagnostic=diagnostic,thermalStates=sorted(thermals),
                gpuMedianMs=list(map(median,samples)),gpuP95Ms=list(map(p95,samples)))


scene=json.loads(read('scene.json'))
assert [i['summary']['route'] for i in scene]==['W30','B3']
result=dict(path=str(root),digests=digests,candidates={})
for run in scene:
    info=run['summary']
    tag=info['route']
    assert info==json.loads(read(tag+'-checks.json'))
    assert [info['width'],info['height'],info['samples']]==[W,H,4]
    assert info['marker']['changedPixels']>1000 and not info['colors']['magenta']
    assert len(set(info['inputs']))==9 and info['inputs'][0]==digests['balls.bin']
    assert info['inputs']==scene[0]['summary']['inputs']
    checks=info['checks']
    assert [c['k'] for c in checks]==[0,4,6,7,8]
    assert all(c['a']==c['aa']==c['restored'] for c in checks)
    assert len(set(c['a'] for c in checks))==5
    assert info['exact']==all(c['a']==c['b'] for c in checks)
    assert hashlib.sha256(read(tag+'-original.bgra8')).hexdigest()==checks[0]['a']
    assert all((c['delta']['changedPixels']==0)==(c['a']==c['b']) for c in checks)
    row=dict(gpu=info['gpu'],exact=info['exact'],changes=[c['delta']['changedPixels'] for c in checks],
             marker=info['marker']['changedPixels'])
    assert len(run['rows'])==int(info['exact'])
    for v in run['rows']:
        assert v['label']=='fifth' and v['restored']==checks[0]['a']
        row['timing']=stats(v['timing'],False)
    result['candidates'][tag]=row
print(json.dumps(result,indent=2))
