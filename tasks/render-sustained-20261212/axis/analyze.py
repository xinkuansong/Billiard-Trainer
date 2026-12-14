"""Verify full motion evidence, image equality, and timing pairs."""
import json, hashlib, sys
from pathlib import Path
from statistics import median
from math import ceil
if not __debug__: raise RuntimeError('assertions required')
run=Path('output/local-test-runs')/sys.argv[1]
manifest=json.loads((run/'run.json').read_bytes())
def checked(name):
    raw=(run/'evidence'/name).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==manifest['evidence_sha256'][name]
    return raw
def read(name): return json.loads(checked(name))
control=read('control.json')['mode'] if 'control.json' in manifest['evidence_sha256'] else ''
early=bool(control) or 'EARLY.md' in manifest['evidence_sha256']
variants='E' if early else 'ABX'
arms='J'+variants
out=dict(run=run.name,control=control,device=read('layout-time.json')['device'],poison=read('poison-time.json'),cases={})
assert out['poison']==read('poison-validate.json') and out['poison']['changedPixels']>0
orders=['JJ','JAXB','ABJX','BXAJ','XJBA','JJ','XJBA','BXAJ','ABJX','JAXB','JJ']
cases=['yaw','roll','spread','moving','fade','edge','high','cluster','lift','empty']
if early:
    import numpy as np
    orders=['JJ','JE','EJ','EJ','JE','JJ','EJ','JE','JE','EJ','JJ']
    cases.insert(4,'rail')
    if control=='corrected': cases=['yaw','roll']
for key in cases:
    d=read(key+'-time.json')
    count=12 if key in ('yaw','roll','spread','moving','rail','fade') else 1
    h=d['hashes']
    assert set(h)==set(arms)
    if not early: assert h['J']==h['A'] and h['B']==h['X']
    assert all(len(v)==count for v in h.values())
    if count>1:assert len(set(h['J']))==12
    rows=d['frames']
    assert len(rows)==len(variants)*count
    if key not in ('moving','rail','cluster','lift'):
        past=read('W30-'+key+'.json')['frames']
        assert [v['a' if control=='analytic' else 'b'] for v in past]==h['J']
        assert all(x['input']==past[x['frame']]['input'] for x in rows)
    if not early: assert all(x['diff']['changedPixels']==0 for x in rows if x['arm']!='B')
    stats=out['cases'][key]=dict(frames=count,peak=max(x['diff']['maximumChannelDifference'] for x in rows),
                                changed=max(x['diff']['changedPixels'] for x in rows))
    stats['image_gate']=stats['peak']<=3 and stats['changed']<2360*1640*.05
    if early:
        prev=np.zeros((2360*1640,4),dtype=np.int16)
        stats.update(temporal_peak=0,over_one=0)
        for i,row in enumerate(rows):
            assert row['frame']==i
            delta=np.frombuffer(checked(f'{key}-{i}-time.delta'),'<u4').reshape(-1,3)
            assert len(delta)==row['diff']['changedPixels']
            assert np.all(delta[1:,0]>delta[:-1,0]) and np.all(delta[:,0]<2360*1640)
            rgb=delta.view('u1').reshape(-1,3,4).astype(np.int16)
            diff=rgb[:,2]-rgb[:,1]
            assert np.abs(diff).max(initial=0)==row['diff']['maximumChannelDifference'] and not np.any(diff[:,3])
            stats['over_one']=max(stats['over_one'],int((np.abs(diff).max(axis=1)>1).sum()))
            cur=np.zeros_like(prev)
            cur[delta[:,0]]=diff
            if i:stats['temporal_peak']=max(stats['temporal_peak'],int(np.abs(cur-prev).max()))
            prev=cur
        if key in ('lift','empty'): assert stats['changed']==0
    else: assert stats['image_gate']
    if control: assert stats['changed']==0, (key,stats)
    if key not in ('yaw','roll','spread','moving','rail'): continue
    timed=read(key+'-timing.json')
    assert len(timed)==sum(map(len,orders))
    for metric in ['gpu','wall','encode','prep']:
        result=stats[metric]={}
        groups=[]
        for i,order in enumerate(orders):
            block=[r for r in timed if r['group']==i]
            assert ''.join(x['arm'] for x in block)==order
            for r in block:
                k=r['arm']
                assert r['first']==h[k][0] and r['tail']==h[k][-1] and r['thermal']<2
                assert len(r[metric])==12 and min(r[metric])>0
                uploads=11 if key!='yaw' and k in 'AXE' else 0
                assert r['uploads']==uploads and r['slots']==uploads*(16 if key=='moving' else 1)
            groups.append([sum(r[metric]) for r in block])
        for k in arms:
            values=sorted(t for r in timed if r['arm']==k and orders[r['group']]!='JJ' for t in r[metric])
            assert len(values)==96
            result[k]=[median(values),values[ceil(.95*len(values))-1]]
        result['noise']=median(abs(100*(1-g[1]/g[0])) for g,o in zip(groups,orders) if o=='JJ')
        for k in variants:
            series=[[],[]]
            for g,o in zip(groups,orders):
                if o=='JJ': continue
                series[int(o.index('J')>o.index(k))].append(100*(1-g[o.index(k)]/g[o.index('J')]))
            assert all(len(v)==4 for v in series)
            pairs=series[0]+series[1]
            result['J'+k]=dict(pairs=pairs,median=median(pairs),direction=list(map(median,series)),
                               positive=sum(v>0 for v in pairs))
    for k in variants:
        v=stats['gpu']['J'+k]
        v['signal']=v['median']>max(5,2*stats['gpu']['noise']) and min(v['direction'])>0 and stats['wall']['J'+k]['median']>=0
    print(key,round(stats['gpu']['noise'],2),*[f"{k} {stats['gpu']['J'+k]['median']:.2f} / {stats['wall']['J'+k]['median']:.2f}" for k in variants])
print([(k,v['changed'],v['peak']) for k,v in out['cases'].items()])
Path(__file__).with_name(control+'.json' if control else 'early.json' if early else 'report.json').write_text(json.dumps(out,indent=2)+'\n')
