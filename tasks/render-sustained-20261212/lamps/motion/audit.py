"""Read archived paired timings and every sparse BGRA delta. Does not launch SceneKit."""
from pathlib import Path
from statistics import median
import hashlib,json,math,struct
if not __debug__: raise RuntimeError("assertions required")
base=Path("output/local-test-runs")
primary=base/"d1515bac02c140489d3cce2d26cabe9b"/"evidence"
adjacent=base/"964850ccaa3d40269185fdda51175470"/"evidence"
def read(p):return json.loads(p.read_bytes())
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
for ev in (primary,adjacent):
    run=read(ev.parent/"run.json")
    assert run['exit_code']==0 and run['state']=='reclaimed'
    for name,h in run['evidence_sha256'].items():assert sha(ev/name)==h,name
    for name,h in read(ev/"inputs.json").items():assert sha(name)==h,name
    assert 'error:' not in (ev/'build.log').read_text()
def stats(rows,k):
    groups={'aa':[],'ab':[],'ba':[]}
    samples=[[],[]]
    for j in range(9):
        pair=rows[2*j:2*j+2]
        assert [r['arm'] for r in pair]==([1,0] if j in [2,4,5,7] else [0,1])
        aa=j in (0,4,8)
        a,b=sorted(pair,key=lambda r:r['arm'])
        for r in pair:
            assert r['pair']==j and r['aa']==aa and len(r[k])==12 and len(r['warm'])==4
            assert all(math.isfinite(v) and v>0 for v in r[k]+r['warm'])
            if not aa:samples[r['arm']].extend(r[k])
        groups['aa' if aa else ('ab' if a is pair[0] else 'ba')].append(100*(1-sum(b[k])/sum(a[k])))
    savings=groups['ab']+groups['ba']
    cutoff=max(5,2*median(map(abs,groups['aa'])))
    ab,ba=median(groups['ab']),median(groups['ba'])
    assert all(len(x)==72 for x in samples)
    return dict(ms=list(map(median,samples)),p95=[sorted(s)[math.ceil(.95*len(s))-1] for s in samples],
        saving=median(savings),ab=ab,ba=ba,positive=sum(x>0 for x in savings),threshold=cutoff,
        cleared=median(savings)>cutoff and min(ab,ba)>0,groups=groups)
def diffs(ev,prefix,rows):
    previous=None
    summary=[]
    for i,row in enumerate(rows):
        assert i==row['i'] and row['back']==row['a']
        p=ev/(prefix+'-'+str(i)+'.delta')
        raw=p.read_bytes()
        assert sha(p)==row['delta'] and len(raw)==row['bytes']
        changes={}
        for index,a,b in struct.iter_unpack('<I4s4s',raw):
            assert index not in changes and 0<=index<2360*1640 and a!=b
            changes[index]=[y-x for x,y in zip(a,b)]
        assert (not changes)==(row['a']==row['b'])
        values=[abs(x) for dif in changes.values() for x in dif if x]
        assert row['diff']==dict(changedPixels=len(changes),changedChannels=len(values),maximumChannelDifference=max(values,default=0))
        step=None
        if previous is not None and not (prefix=='B3-drift' and i==12):
            zero=[0]*4
            step=max((abs(x-y) for pos in previous.keys()|changes.keys()
                      for x,y in zip(previous.get(pos,zero),changes.get(pos,zero))),default=0)
        previous=changes
        summary.append(dict(px=len(changes),max=max(values,default=0),temporal=step,
                            worstXY=[[pos%2360,pos//2360] for pos,dif in changes.items() if max(map(abs,dif))==max(values)]))
    return summary
out=dict(runs=[p.parent.name for p in (primary,adjacent)],timings={},visual={})
inputs={}
for route in ('W30','B3'):
    for key,n in [('yaw',12),('roll',12),('spread',12),('fade',12),('edge',1),('high',1),('empty',1),('drift',24)]:
        if key=='drift' and route!='B3':continue
        ev=adjacent if key=='drift' else primary
        prefix=route+'-'+key
        meta=read(ev/(prefix+'.json'))
        assert meta['gpu']=='Apple M5 Pro'
        rows=meta['frames']
        assert len(rows)==n and len(set(r['input'] for r in rows))==n
        assert inputs.setdefault(key,[r['input'] for r in rows])==[r['input'] for r in rows]
        assert len(set(r['a'] for r in rows))==n and len(set(r['b'] for r in rows))==n
        assert (meta['ballPixels']==0)==(key=='empty')
        assert [r['visible'] for r in rows]==([5]*11+[4] if key=='fade' else [dict(empty=0,spread=16).get(key,5)]*n)
        seq=diffs(ev,prefix,rows)
        i=max(range(n),key=lambda j:(seq[j]['max'],seq[j]['px']))
        assert i==meta['selected']
        files=[ev/(prefix+'-'+k+'.bgra8') for k in ('a','b')]
        assert list(map(sha,files))==[rows[i][k] for k in ('a','b')]
        a,b=[memoryview(p.read_bytes()).cast('I') for p in files]
        assert len(a)==len(b)==2360*1640
        assert b''.join(struct.pack('<III',j,x,y) for j,(x,y) in enumerate(zip(a,b)) if x!=y)==(ev/(prefix+'-'+str(i)+'.delta')).read_bytes()
        out['visual'][prefix]=dict(exact=sum(z['px']==0 for z in seq),count=n,maxCount=max(z['px'] for z in seq),
          peak=seq[i]['max'],peakFrame=i,step=max((z['temporal'] or 0 for z in seq)),ballPixels=meta['ballPixels'],frames=seq)
        if key not in ('yaw','roll','spread'):continue
        t=read(ev/(prefix+'-time.json'))
        assert len(t)==18
        for r in t:
            field='a' if r['aa'] or not r['arm'] else 'b'
            assert r['first']==rows[0][field] and r['tail']==rows[-1][field]
        out['timings'][prefix]={k:stats(t,k) for k in ['gpu','wall','encode']}
        out['timings'][prefix]['thermal']=sorted(set(r['thermal'] for r in t))
assert not set(inputs['high'])&set(inputs['drift'])
print(json.dumps(out,indent=2))
