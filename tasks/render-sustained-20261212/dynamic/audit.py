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


for f,sha in json.loads(read('sha.json')).items():
    assert hashlib.sha256(Path(f).read_bytes()).hexdigest()==sha,f
camera=struct.unpack('<32f',read('camera.bin'))
m=camera[:16]
eye=m[12:15]
sx,sy=camera[16],camera[21]
bounds=[]
for x,z,h,w in struct.iter_unpack('<4f',read('balls.bin')):
    if w>0:
        top=h+.028575
        support=.028575+top/(2.2-top)*(math.hypot(x,z)+3.0931346330254206)
        bounds.append((x,z,support*support))
assert len(bounds)==5
W,H=2360,1640


def zone(u,v):
    # Project the nominal horizontal bed, never infer geometry from color.
    x=(2*u/W-1)/sx
    y=(1-2*v/H)/sy
    dy=m[1]*x+m[5]*y-m[9]
    if dy>=0:
        return 'other'
    t=(.80-eye[1])/dy
    a=eye[0]+t*(m[0]*x+m[4]*y-m[8])
    b=eye[2]+t*(m[2]*x+m[6]*y-m[10])
    if abs(a)>1.27 or abs(b)>.635:
        return 'other'
    for px,pz,r2 in bounds:
        if (a-px)**2+(b-pz)**2<=r2:
            return 'near'
    return 'far'


def frame(name):
    raw=read(name+'.bgra8')
    assert len(raw)==4*W*H
    return memoryview(raw).cast('I')


def pixels(left,right,expected,locate=False):
    groups={k:dict(count=0,absRGB=0,peak=0) for k in ['near','far','other']}
    positions=[]
    channels=0
    for idx,(a,b) in enumerate(zip(left,right)):
        if a==b:
            continue
        assert a>>24==b>>24
        y,x=divmod(idx,W)
        group=zone(x+.5,y+.5)
        item=groups[group]
        delta=[abs(((a>>i)&255)-((b>>i)&255)) for i in (0,8,16)]
        channels+=sum(c>0 for c in delta)
        item['count']+=1
        item['absRGB']+=sum(delta)
        item['peak']=max(item['peak'],*delta)
        if locate:
            positions.append([x,y,group,delta])
    assert sum(it['count'] for it in groups.values())==expected['changedPixels']
    assert max(it['peak'] for it in groups.values())==expected['maximumChannelDifference']
    assert channels==expected['changedChannels']
    return dict(groups=groups,positions=positions)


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
result=dict(path=str(root),digests=digests,candidates={},sensitivity={})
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
    original=frame(tag+'-original')
    assert digests[tag+'-original.bgra8']==checks[0]['a']
    row=dict(exact=info['exact'],changed=[c['delta']['changedPixels'] for c in checks],
             peak=max(c['delta']['maximumChannelDifference'] for c in checks))
    if not info['exact']:
        failure=next(c for c in checks if c['a']!=c['b'])
        names=[tag+'-failed-'+str(failure['k'])+'-'+k for k in 'ab']
        frames=[frame(n) for n in names]
        assert [digests[n+'.bgra8'] for n in names]==[failure['a'],failure['b']]
        row['firstDelta']=pixels(*frames,failure['delta'],True)
    result['candidates'][tag]=row
    labels=['noSpec','noBlock','neither'] if tag=='W30' else []
    assert [r['label'] for r in run['rows']]==labels+(['fixed'] if info['exact'] else [])
    for v in run['rows']:
        assert v['restored']==checks[0]['a']
        label=v['label']
        d=stats(v['timing'],label!='fixed')
        if label!='fixed':
            d['pixels']=pixels(original,frame(tag+'-'+label),v['delta'])['groups']
        result['sensitivity'][tag+'-'+label]=d
print(json.dumps(result,indent=2))
