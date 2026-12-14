"""W70 archive-only reanalysis. No device access or dependence on the original reducer."""
import hashlib, json, math, zlib
from pathlib import Path
import numpy as np

here = Path(__file__).resolve().parent
run = Path('output/local-test-runs/34e5d576c81344f6bca19c33c77286c2')
ev = run/'evidence'
read = lambda f: json.loads(f.read_bytes())
sha = lambda b: hashlib.sha256(b).hexdigest()
ms = lambda a,b: (b-a)*1000
median = lambda a: float(np.median(a))
manifest = read(run/'run.json')
assert manifest['exit_code']==0 and manifest['state']=='reclaimed'
for name,h in manifest['evidence_sha256'].items():
    assert sha((ev/name).read_bytes())==h, name
assert read(here/'prepared.json') == read(ev/'prepared.json')
assert read(ev/'inputs22.json') == read(here/'prepared.json')['hashes']
pid=read(ev/'launch.json')['result']['process']['processIdentifier']
def get(key):
    v=read(ev/'Lamps'/(key+'.json'))
    assert v['pid']==pid
    return v
def image(key):
    b=zlib.decompress((ev/'Lamps'/(key+'.deflate')).read_bytes(),-15)
    return np.frombuffer(b,np.uint8).reshape(2360,1640,4)
def marker(before,marked):
    b,g,r,_=marked.astype(np.int16).transpose(2,0,1)
    return ((np.minimum(b,r)-g)>64)&(np.abs(before.astype(np.int16)-marked)[:,:,:3].max(2)>32)
def stats(a):
    return dict(median=median(a),p95=float(sorted(a)[math.ceil(.95*len(a))-1]),
                overBudget=sum(float(v)>1000/60 for v in a),n=len(a))
setup,q,d=get('setup'),get('qualification'),get('result')
fixture=read(ev/'ResponseProbe.bin')
s=fixture['shaders']
r21=read(here.parents[1]/'clear21/integration/verified.json')
assert sha(s['P'].encode())==setup['sha']==r21['N'] and s['P']==s['N']
assert setup['geometry']==r21['geometry'] and sha(setup['fragment'].encode())==r21['fragment']
assert setup['input']==fixture['source'] and fixture['camera']==fixture['frames'][0]['cam']
cameraError=float(np.abs(np.diff(np.asarray([setup['camera'],fixture['camera']],'<u4').view('<f4'),axis=0)).max())
assert cameraError<5e-6 and all(f['cam']==fixture['camera'] for f in fixture['frames'][:43])
slots = [fixture['slots']['full'][fixture['keys'].index(key)] for key in setup['keys']]
assert np.max(np.abs(np.ravel(slots)-np.asarray(setup['slots'])))<5e-6
assert len(set(setup['keys']))==16 and len(setup['slots'])==64 and len(setup['lights'])==2
assert all(not row['hidden'] and not row['shadow'] for row in setup['lights'])
assert min(setup['errors'])<1 and [setup[k] for k in ['w','h','samples','hdr','format']]==[1640,2360,4,True,81]
assert get('done')['status']=='complete' and q['frames']==d['frames'] and len(q['frames'])==134
assert sha(image('unready'))==setup['initial']==q['frames'][0]['ref']
assert setup['firstA'][5]==0 and setup['firstC'][5]==1
assert get('seed')['hash']==setup['seedHash']
states=d['states']
assert all(v['active'] and not v['lowPower'] and v['thermal']==0 for v in states)
assert all(t['ok'] and t['ref']==t['sha'] for t in q['frames'])
refs=[]
for i,f in enumerate(fixture['frames'][:43]):
    assert f['index']==i and f['dt']<0
    group=q['frames'][i*3:i*3+3]
    assert [t['stage'] for t in group]==['N','C','A']
    assert all(t['index']==i and t['sha']==group[0]['ref'] for t in group)
    for row in group:
        diff=np.asarray([f['nodes'][17],row['child']],'<u4').view('<f4')
        assert np.abs(diff[0]-diff[1]).max()<5e-6
    refs.append(group[0]['ref'])
controls = [(v['stage'],v['index']) for v in q['frames'][129:]]
assert controls==[('contact',43),('ball',46),('camera',333),('onlyBalls',46),('onlyCamera',333)]
assert len(set(refs))==get('marks')['distinct']==35
hidden=image('uncovered-A')
observed=[]
for i in [0,29,42]:
    a=image(str(i)+'-A')
    assert sha(a)==refs[i]
    hit=marker(a,image(str(i)+'-M'))
    control=marker(a,image(str(i)+'-U'))
    assert hit.sum()>=0.8*control.sum()>100000
    assert not (hit&~control).any() and hit[832:1920,2:1638].sum()==hit.sum()
    if i==0: first=hit
    changed=(a!=hidden).any(2)
    observed.append(dict(index=i,hit=int(hit.sum()),central=int(control.sum()),ratio=hit.sum()/control.sum(),
        hitMaskChanges=int((first!=hit).sum()),cueDelta=int(changed.sum()),
        hitsInsideCueDelta=int((changed&hit).sum()),maskSHA=sha(np.packbits(hit))))
assert [v['hit'] for v in observed]==get('marks')['counts']
assert [v['central'] for v in observed]==get('marks')['central']
assert d['cold']==setup['cold'] and len(d['hot'])==8
def build(v):
    g,h,b,e,s,f=v
    assert b<=e<=s<=g<h<=f
    return dict(gpu=ms(g,h),wall=ms(b,f),encodeToSubmit=ms(e,s),submitToGPU=ms(s,g))
def render(v):
    g,h,s,e,b,_,f=v
    assert b<=s<=g<h<=e<=f
    return dict(gpu=ms(g,h),wall=ms(b,f),renderEntryToGPU=ms(s,g),beforeRender=ms(b,s))
cold=build(d['cold'])
warm=list(map(build,d['hot']))
firstC=render(setup['firstC'])
firstA=render(setup['firstA'])
pairs={k:{a:[[] for _ in range(43)] for a in ['A',k]} for k in ['C','N']}
rounds={'C':[], 'N':[]}
rows=d['samples']
assert len(rows)==64
last=setup['firstC'][1]
for i in range(8):
    assert last<d['hot'][i][2]
    last=d['hot'][i][-1]
    for j,k in enumerate('CN' if i%4<2 else 'NC'):
        group=rows[i*8+j*4:i*8+j*4+4]
        order=''.join(row['arm'] for row in group)
        assert order==('AxxA' if i in (0,2,5,7) else 'xAAx').replace('x',k)
        sums={'A':0,k:0}
        for j,row in enumerate(group):
            assert [row[key] for key in ('round','tag','side','lo','hi')]==[i,k,j,i*43//8,(i+1)*43//8]
            arm=row['arm']
            for pos,v in zip(range(row['lo'],row['hi']),row['times'],strict=True):
                assert v[4]>=last and v[5]==int(arm!='A')
                last=v[-1]
                t=render(v)
                sums[arm]+=t['gpu']
                pairs[k][arm][pos].append(t)
        rounds[k].append(100*(1-sums[k]/sums['A']))
def times(key,arm,metric='gpu'):
    assert all(len(p)==2 for p in pairs[key][arm])
    return np.array([[t[metric] for t in p] for p in pairs[key][arm]])
def segment(metric):
    a,b=[times('C',v,metric).mean(1) for v in ('A','C')]
    out={'allA':a.sum(),'allC':b.sum()}
    for name,seed in [('warm',median([w[metric] for w in warm])),('cold',cold[metric])]:
        # First render follows A. Include the single cold consumer in the cold scenario.
        mixed=b.copy()
        mixed[0]=a[0]
        if name=='cold': mixed[1]=firstC[metric]
        wins=np.flatnonzero(np.cumsum(a-mixed)>seed)
        out[name]=dict(sum=seed+mixed.sum(),savePct=100*(1-(seed+mixed.sum())/a.sum()),
                       firstAhead=int(wins[0])+1 if len(wins) else None)
    return out
res=get('resources')['rows']
alloc=get('allocation')
assert len(res)==9 and all(r['strip']==alloc['persistent']==setup['sheetBytes'] and
                            r['msaa']==r['depth']==0 for r in res)
assert 0<alloc['persistent']<=16*1024**2
coldSynthetic = cold['gpu'] + firstC['gpu'] + times('C','C')[1:].mean(1).sum()
report=dict(pid=pid,cameraReplayMaxAbs=cameraError,synthetic43ColdFirstReadGPU=coldSynthetic,manifestEntries=len(manifest['evidence_sha256']),originalSHA=setup['sha'],
    firstA=firstA,firstC=firstC,seedCold=cold,seedHot={k:stats([v[k] for v in warm]) for k in warm[0]},
    serialFirstBuildAndFirstRead=cold['wall']+firstC['wall'],willWindowMS=-1000*fixture['frames'][0]['dt'],
    images=len(refs),distinct=len(set(refs)),controls=controls,coverage=observed,checks=len(states),
    pairedPct=rounds,pairedMedian=median(rounds['C']),driftAbs=median(np.abs(rounds['N'])),
    orderMedians=[median(np.asarray(rounds['C'])[ix]) for ix in [[0,2,5,7],[1,3,4,6]]],
    gpu={k:stats(times('C',k).flatten()) for k in ['A','C']},
    gpu43=segment('gpu'),serialWall43=segment('wall'),
    allocation=dict(strip=alloc['persistent'],resolve=res[0]['resolve'],
        pair=max(r['strip']+r['resolve'] for r in res),deviceBefore=alloc['before'],
        deviceLast=res[-1]['drained'],deviceSampleMax=max(max(r.values()) for r in res)))
# Cross-check only after the independent calculation.
old=read(ev/'summary22.json')
assert abs(coldSynthetic-old['cost']['coldSeedPlusFirstReadMS'])<1e-8
assert old['passIncludingCoverage'] and abs(old['cost']['cost43']['hotOriginalFirst']['pct']-report['gpu43']['warm']['savePct'])<1e-8
assert all(abs(x-y)<1e-8 for x,y in zip(old['cost']['C']['roundPct'],rounds['C'],strict=True))
(here/'review70.json').write_text(json.dumps(report,indent=2)+'\n')
print('verified',len(rows),'blocks',sum(len(v['times']) for v in rows),'commands')
