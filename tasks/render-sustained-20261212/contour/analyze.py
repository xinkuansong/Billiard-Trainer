"""Inspect sealed motion endpoints, input hashes, sparse pixel deltas and timings."""
from pathlib import Path
from statistics import median
import sys, json
import numpy as np
from reference import checked, compare, sha

if not __debug__:raise RuntimeError('assertions required')
run=sys.argv[1]
here=Path(__file__).resolve().parent
def get(k):return json.loads(checked(run,k+'.json'))
def past(k):return json.loads(checked('b1f5d3089bfc4d63b45f891785206473',k+'-time.json'))
field='FIELD.md' in json.loads((Path('output/local-test-runs')/run/'run.json').read_bytes())['evidence_sha256']
compact='B3-M.surface' in json.loads((Path('output/local-test-runs')/run/'run.json').read_bytes())['evidence_sha256']
arms=('WM' if compact else 'WT') if field else 'WMTP'
numeric={} if field else get('numeric')
ref=compare()
out=dict(run=run,route="B3" if field else "W30",device=get('layout-time')['device'],reference=ref,numeric=numeric,other=[],reconstructed=[],cases={})
assert 'error:' not in checked(run,'validate.log').decode().lower()
orders=['WW','WMPT','MTWP','TPMW','PWTM','WW','PWTM','TPMW','MTWP','WMPT','WW']
if field:orders=['WW','WT','TW','TW','WT','WW','TW','WT','WT','TW','WW']
if compact:orders=[o.replace('T','M') for o in orders]
motions=['yaw','roll','spread','moving','rail']
for key in motions+['fade','edge','high','cluster','lift','empty']:
    current=get(key+'-time')
    h=current['hashes']
    old=past(key)
    n=len(old['hashes']['J'])
    assert n==(12 if key in motions+['fade'] else 1)
    assert set(h)==set(arms) and all(len(v)==n and len(set(v))==n for v in h.values())
    case=out['cases'][key]=dict(count=n,images={})
    assert len(current['frames'])==len(arms[1:])*n
    archived=old['hashes']['J']
    if field:
        archived=[] if key in ('rail','moving','lift','cluster') else [x['a'] for x in get('B3-'+key)['frames']]
        if archived:assert len(archived)==n
    for i,digest in enumerate(h['W']):
        if not archived or digest==archived[i]:continue
        name=f'{key}-{i}-mismatch.bgra'
        assert sha(checked(run,name))==digest
        if digest==ref['reconstructed'] and old['hashes']['J'][i]==ref['archived']:
            out['reconstructed'].append(name)
        else:out['other'].append(name)
    for k in arms[1:]:
        lines=[x for x in current['frames'] if x['arm']==k]
        assert len(lines)==n
        pixels=[];peak=temporal=0
        prev={}
        for i,row in enumerate(lines):
            assert row['frame']==i and row['input']==old['frames'][i]['input']
            d=np.frombuffer(checked(run,f'{key}-{k}-{i}-time.delta'),'<u4').reshape(-1,3)
            assert np.all(d[1:,0]>d[:-1,0]) and np.all(d[:,0]<2360*1640) and np.all(d[:,1]!=d[:,2])
            color=d.view('u1').reshape(-1,3,4).astype(int)
            diff=color[:,2]-color[:,1]
            top=int(np.abs(diff).max(initial=0))
            assert (len(d)==0)==(h[k][i]==h['W'][i])
            assert top==row['diff']['maximumChannelDifference'] and len(d)==row['diff']['changedPixels']
            assert not diff[:,3].any()
            now=dict(zip(d[:,0].tolist(),diff))
            if i:
                temporal=max(temporal,max((int(np.abs(now.get(j,0)-prev.get(j,0)).max()) for j in now.keys()|prev.keys()),default=0))
            prev=now
            pixels.append(len(d));peak=max(top,peak)
        case['images'][k]=dict(counts=pixels,peak=peak,temporal=temporal)
    if key not in motions:continue
    rows=get(key+'-timing')
    assert len(rows)==sum(map(len,orders))
    for metric in ('gpu','wall','encode'):
        m=case[metric]={}
        totals=[]
        for i,order in enumerate(orders):
            block=[r for r in rows if r['group']==i]
            assert ''.join(r['arm'] for r in block)==order
            for r in block:
                k=r['arm']
                assert r['first']==h[k][0] and r['tail']==h[k][-1] and r['thermal']<2
                assert len(r[metric])==12 and min(r[metric])>0 and r['uploads']==0
            totals.append([sum(r[metric]) for r in block])
        for k in arms:
            ts=sorted(t for r in rows if r['arm']==k and orders[r['group']]!='WW' for t in r[metric])
            assert len(ts)==96
            m[k]=dict(ms=median(ts),p95=ts[91])
        m['noise']=median(abs(100*(1-g[1]/g[0])) for g,o in zip(totals,orders) if o=='WW')
        for pair in ([arms] if field else ['WM','WT','WP','MT','TP','MP']):
            a,b=pair
            series=[[],[]]
            for g,o in zip(totals,orders):
                if o=='WW':continue
                series[int(o.index(a)>o.index(b))].append(100*(1-g[o.index(b)]/g[o.index(a)]))
            assert all(len(v)==4 for v in series)
            pairs=series[0]+series[1]
            m[pair]=dict(median=median(pairs),positive=sum(t>0 for t in pairs),order=list(map(median,series)),pairs=pairs)
    for k in arms[1:]:
        g=case['gpu']['W'+k]
        g['signal']=g['median']>max(5,2*case['gpu']['noise']) and min(g['order'])>0 and case['wall']['W'+k]['median']>=0
    print(key,round(case['gpu']['noise'],2),*[f"{k} {case['gpu']['W'+k]['median']:.2f} / {case['wall']['W'+k]['median']:.2f}" for k in arms[1:]])
print('reconstructed',out['reconstructed'],'unresolved',out['other'])
out['summary']={}
for k in arms[1:]:
    imgs=[v['images'][k] for v in out['cases'].values()]
    img=max(max(v['counts']) for v in imgs)
    peak=max(v['peak'] for v in imgs)
    temporal=max(v['temporal'] for v in imgs)
    numeric_peak=None if field else max(a['peak'] for mode in ('fast','safe') for a in numeric[mode][k].values())
    out['summary'][k]=dict(frames=sum(len(v['counts']) for v in imgs),max_pixels=img,peak=peak,temporal=temporal,
              numeric_peak=numeric_peak,quality=peak<=3 and img<2360*1640*.05 and (field or numeric_peak<=1e-4),
              time_signals=[key for key in motions if out['cases'][key]['gpu']['W'+k]['signal']])
print(out['summary'])
(here/('compact.json' if compact else 'field.json' if field else 'report.json')).write_text(json.dumps(out,indent=2,allow_nan=False)+'\n')
assert not out['other'],'unresolved baseline'
