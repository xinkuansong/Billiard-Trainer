"""Read-only reductions of existing traces. No scene, renderer, new inputs or benchmark."""
import json,hashlib,statistics as stats,math
from pathlib import Path
here=Path(__file__).resolve().parent
root=here.parents[2]
control=root/'tasks/performance-control/research'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_bytes())
def stat(v):
    return dict(n=len(v),median=stats.median(v),mean=stats.mean(v),p95=sorted(v)[math.ceil(len(v)*.95)-1],max=max(v),overBudget=sum(t>1000/60 for t in v))
def native(wave,tag):
    path=root/f'output/performance-daily-wave{wave}-20261214/device'/tag
    b,s=read(path/'block.json'),read(path/'state.json')
    digest=s['ready69']['shas']
    assert digest==s['final69']['shas'] and s['native'] and s['status']=='done' and len(s['keys65'])==16
    assert s['size']==[1640,2360] and s['msaa']
    if wave==69:
        x=read(control/'native.json')[tag]
        assert sha(path/'block.json')==x['sha']
    else:assert not read(control/'pair76.json')['fullOrderAndNoExtraShot']
    assert [r['action'] for r in b['inputs'][:3]]==['strike','contact','stop']
    start,contact,stop=[v['t'] for v in b['inputs'][:3]]
    w,d,g=[sorted((e for e in b['events'] if e['event']==kind),key=lambda e:e['start']) for kind in ['will','did','get']]
    times={e['id']:e['time'] for e in b['events'] if e['event']=='shown'}
    assert len(g)==len(w)==len(d)
    for i,v in enumerate(w):
        if v['start']>=contact:break
        assert v['thread']==d[i]['thread']==g[i]['thread'] and g[i]['id'] in times
        assert v['start']<=d[i]['start']<=g[i]['start']<=g[i]['end']<w[i+1]['start']
    ts=[times.get(v['id'],0) for v in g]
    idx=[i for i,t in enumerate(ts) if start+.2<=t<contact]
    assert all(w[i]['p']==d[i]['p']==w[idx[0]]['p'] and not w[i]['hidden'] for i in idx)
    for k in range(16):assert len({tuple(w[i]['poses'][k][12:15]) for i in idx})==1
    def pos(i):return w[i]['poses'][17][12:15]
    pairs=[]
    for i,j in zip(idx,idx[1:]):
        assert j==i+1
        pairs.append(dict(will=j,shownGap=1000*(ts[j]-ts[i]),willGap=1000*(w[j]['start']-w[i]['start']),
            getMS=1000*(g[j]['end']-g[j]['start']),willToGetEnd=1000*(g[j]['end']-w[j]['start']),
            getEndToNextWill=1000*(w[j]['start']-g[i]['end']),moved=pos(j)!=pos(i)))
    slower=[r for r in pairs if r['shownGap']>20]
    if wave==69:assert len(slower)==x['steadyStroke']['slow']
    first=next(i for i,t in enumerate(ts) if t>=start)
    return dict(program=digest[0],sha=sha(path/'block.json'),partialOnly=wave==76,
        firstPositiveMS=(ts[first]-start)*1000,firstPositiveOrdinal=first+1,
        initialGetMS=[1000*(t['end']-t['start']) for t in g[:first+1]],
        slow=[v['will'] for v in slower],slowAll=sum(1000*(v-u)>20 for u,v in zip(ts,ts[1:]) if start<=u<v<contact),
        slowMoved=sum(t['moved'] for t in slower),moved=sum(t['moved'] for t in pairs),
        slowAtMostFor95=int(.05*len(pairs)),cameraAndCentresConstant=True,
        steady={key:stat([v[key] for v in pairs]) for key in pairs[0] if key not in ('moved','will')})
def poses():
    job=root/'output/local-test-runs/2590fb1c33ee47baa5bed3896ecdce7d'
    def sealed(name):
        p=job/'evidence'/name
        assert sha(p)==read(job/'run.json')['evidence_sha256'][name]
        return read(p)
    x=sealed('ResponseProbe.bin')
    frames=x['frames'][:4]
    assert [f['id'] for f in frames]==[2,14,29,42]
    assert all(f['camera']==frames[0]['camera'] and f['values']==frames[0]['values'] for f in frames)
    different=[k for k in frames[0]['bits'] if len({tuple(f['bits'][k]) for f in frames})>1]
    rows=sealed('Lamps/result.json')['samples']
    result=dict(changedPoseKeys=different,scope='serial A16 W75, stroke only. A=R21 B=R23, N=same as A')
    for tag in ('A','B','N'):
        for span,selection in [('all',range(8)),('early',range(6)),('late',range(6,8))]:
            packets=[row for row in rows if row['arm']==tag and row['round'] in selection]
            assert all(row['ids'][:4]==[2,14,29,42] for row in packets)
            ms=[[1000*(b-a) for a,b,*_ in row['time'][:4]] for row in packets]
            result[tag+span]=dict(all=stat(sum(ms,[])),notFirst=stat([v for p in ms for v in p[1:]]),
                poseMedian=[stats.median(v) for v in zip(*ms)],decreasing=sum(p[2]<p[1] for p in ms),
                rebounding=sum(p[3]>p[2] for p in ms))
    return result
result=dict(native={str(n)+k:native(n,k) for n in [69,76] for k in (['A1','B1','B2','A2'] if n==69 else ['A1','B1'])},serial=poses())
print(json.dumps(result,indent=2))
