"""Audit the original frame sequence, raw deltas and balanced time series."""
from pathlib import Path
from statistics import median
import sys, json
import numpy as np

if not __debug__:raise RuntimeError('checks disabled')
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'contour'))
from reference import checked, compare, sha
run=sys.argv[1]
def get(k):return json.loads(checked(run,k+'.json'))
indexed='INDEX.md' in json.loads((Path('output/local-test-runs')/run/'run.json').read_bytes())['evidence_sha256']
def arm(s):return s.replace('L','B').replace('F','S') if indexed else s
ref=compare()
out=dict(run=run,device=get('layout-time')['device'],grid=get('grid')['audit'],cases={},unknown=[],reconstructed=[])
assert 'error:' not in checked(run,'validate.log').decode().lower()
orders=['WW','WLFT','LTWF','TFLW','FWTL','WW','FWTL','TFLW','LTWF','WLFT','WW']
orders=list(map(arm,orders))
comparisons=list(map(arm,['WT','WL','WF','TL','TF']+([] if indexed else ['LF'])))
motions=['yaw','roll','spread','moving','rail']
for key in motions+['fade','edge','high','cluster','lift','empty']:
    data=get(key+'-time')
    h=data['hashes']
    prev=json.loads(checked('245706cf640e49adb31cd0e3018c0934',key+'-time.json'))
    n=12 if key in motions+['fade'] else 1
    assert set(h)==set(arm('WLTF')) and all(len(a)==len(set(a))==n for a in h.values())
    case=out['cases'][key]=dict(images={},count=n)
    for i,digest in enumerate(h['W']):
        if digest==prev['hashes']['W'][i]:continue
        name=f'{key}-{i}-mismatch.bgra'
        assert sha(checked(run,name))==digest
        out['reconstructed' if digest==ref['reconstructed'] and prev['hashes']['W'][i]==ref['archived'] else 'unknown'].append(name)
    assert len(data['frames'])==3*n
    for k in arm('TLF'):
        lines=[r for r in data['frames'] if r['arm']==k]
        assert len(lines)==n
        counts=[];peak=temporal=0;last={}
        for i,r in enumerate(lines):
            assert r['frame']==i and r['input']==prev['frames'][i]['input']
            a=np.frombuffer(checked(run,f'{key}-{k}-{i}-time.delta'),'<u4').reshape(-1,3)
            assert np.all(a[1:,0]>a[:-1,0]) and np.all(a[:,0]<2360*1640) and np.all(a[:,1]!=a[:,2])
            colors=a.view('u1').reshape(-1,3,4).astype(int)
            diff=colors[:,2]-colors[:,1]
            top=int(abs(diff).max(initial=0))
            assert not diff[:,3].any() and (len(a)==0)==(h[k][i]==h['W'][i])
            assert top==r['diff']['maximumChannelDifference'] and len(a)==r['diff']['changedPixels']
            now=dict(zip(a[:,0].tolist(),diff))
            temporal=max(temporal,max((int(abs(now.get(j,0)-last.get(j,0)).max()) for j in now.keys()|last.keys()),default=0)) if i else 0
            last=now
            counts.append(len(a));peak=max(peak,top)
        case['images'][k]=dict(counts=counts,peak=peak,temporal=temporal)
    if key not in motions:continue
    rows=get(key+'-timing')
    assert len(rows)==sum(map(len,orders))
    for metric in ('gpu','wall','encode'):
        m=case[metric]={}
        groups=[]
        for i,order in enumerate(orders):
            block=[r for r in rows if r['group']==i]
            assert ''.join(r['arm'] for r in block)==order
            for r in block:
                k=r['arm']
                assert r['first']==h[k][0] and r['tail']==h[k][-1] and r['thermal']<2
                assert len(r[metric])==12 and min(r[metric])>0 and r['uploads']==0
            groups.append([sum(r[metric]) for r in block])
        for k in arm('WLTF'):
            ts=sorted(t for r in rows if r['arm']==k and orders[r['group']]!='WW' for t in r[metric])
            assert len(ts)==96
            m[k]=dict(ms=median(ts),p95=ts[91])
        m['noise']=median(abs(100*(1-g[1]/g[0])) for g,o in zip(groups,orders) if o=='WW')
        for pair in comparisons:
            a,b=pair
            series=[[],[]]
            for g,o in zip(groups,orders):
                if o=='WW':continue
                series[int(o.index(a)>o.index(b))].append(100*(1-g[o.index(b)]/g[o.index(a)]))
            assert all(len(v)==4 for v in series)
            pairs=series[0]+series[1]
            m[pair]=dict(median=median(pairs),positive=sum(t>0 for t in pairs),order=list(map(median,series)),pairs=pairs)
    print(key,'noise',round(case['gpu']['noise'],2))
    for pair in comparisons:
        g=case['gpu'][pair]
        wall=case['wall'][pair]['median']
        g['signal']=g['median']>max(5,2*case['gpu']['noise']) and min(g['order'])>0 and wall>=0
        print(pair,round(g['median'],2),g['positive'],round(wall,2),g['signal'])
for k in arm('TLF'):
    imgs=[v['images'][k] for v in out['cases'].values()]
    print(k,sum(len(v['counts']) for v in imgs),max(max(v['counts']) for v in imgs),max(v['peak'] for v in imgs),max(v['temporal'] for v in imgs))
print(out['reconstructed'],out['unknown'])
(here/('index.json' if indexed else 'report.json')).write_text(json.dumps(out,indent=2,allow_nan=False)+'\n')
assert not out['unknown']
