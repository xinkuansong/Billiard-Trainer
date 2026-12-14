"""Independent pose and callback reconstruction. Read W71 only. Positive presentations only."""
from pathlib import Path
import collections,json,hashlib,statistics as st,struct
if not __debug__:raise RuntimeError("Assertions required")
root=Path(__file__).resolve().parents[3]
box=root/'output/performance-daily-wave71-20261214/device'
refs=root/'tasks/performance-audit-20261209/implementation/w71'
def read(p):
    return json.loads(p.read_bytes())
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
fixed=read(refs/'frozen.json')
report=read(refs/'result.json')['runs']
ms=lambda x:round(1000*x,5)
def record(tag):
    path=box/tag
    r=report[tag]
    for name,sha in r['sources'].items(): assert digest(path/name)==sha
    b=read(path/'block.json')
    s=read(path/'state.json')
    assert s['status']=='done' and s['pid']==r['pid']
    steps=s['steps']
    assert [v['index'] for v in steps]==list(range(1,80))
    assert [v['delta'] for v in steps]==fixed['inputBits']
    assert s['ready69']['shas']==s['final69']['shas']==[fixed['N' if tag[0]=='A' else 'B']]
    t0=steps[0]['arrival']
    up=s['lift']
    def cursor(x):
        return tuple(x[12:15])
    loc={cursor(e['pose']):e['index'] for e in steps}
    assert len(loc)==len(steps)
    def group(stage):
        return sorted([e for e in b['events'] if e['event']==stage],key=lambda e:e.get('start',0))
    w,d,g,prs=map(group,['will','did','get','shown'])
    stamps={e['id']:e['time']for e in prs}
    assert len(w)==len(d)==len(g)==len(prs)==len(stamps)
    assert len({x['id']for x in g})==len(g)
    for a,z,get,end in zip(w,d,g,w[1:]+[dict(start=s['tick'])]):
        assert a['thread']==z['thread']==get['thread']
        assert a['start']<=z['start']<end['start'] and a['start']<=get['start']<=get['time']<end['start']
    ts=[stamps[e['id']] for e in g if stamps[e['id']]>0]
    assert ts==sorted(set(ts))
    matches=[]
    strict=set()
    poses={}
    for a,z,get in zip(w,d,g):
        v=stamps[get['id']]
        if not (t0<=v<up):continue
        assert v>=max(z['start'],get['time'])
        assert a['p']==z['p'] and a['m']==z['m']
        pi,mi=[loc[cursor(a[key])] for key in ['p','m']]
        assert mi-pi in [0,1] and a['m']==steps[mi-1]['pose']
        assert poses.setdefault(pi,a['p'])==a['p']
        u=steps[pi-1]
        idx=lambda t:max((e['index']for e in steps if e['end']<=t),default=0)
        if pi==mi and u['end']<=a['start']:strict.add(pi)
        matches.append(dict(p=pi,m=mi,completed=idx(a['start']),completedByEnd=idx(a['end']),
            relativeTime=ms(v-t0),endToWill=ms(a['start']-u['end']),arrivalToDisplay=ms(v-u['arrival']),
            will=ms(a['start']-t0),drawable=ms(get['time']-get['start'])))
    assert len(strict)==r['gesture']['count']
    assert len({tuple(p[8:11]) for p in poses.values()})==len(poses)
    assert len(matches)==r['gesture']['shown']
    def gaps(k):return [ms(v[k]-u[k]) for u,v in zip(steps,steps[1:])]
    intervals={k:dict(slow=sum(t>20 for t in gaps(k)),max=max(gaps(k)))for k in ['planned','sent','arrival','end']}
    calls=[ms(e['end']-e['begin'])for e in steps]
    overlap=[]
    for i,e in enumerate(steps):
        linked=[j for j,get in enumerate(g)if get['start']<e['end'] and get['time']>e['begin']]
        occupied=sum(max(0,min(e['end'],g[j]['time'])-max(e['begin'],g[j]['start'])) for j in linked)
        overlap.append(ms(occupied))
    long=[i for i,x in enumerate(calls) if x>20]
    indices=[a['p']for a in matches]
    assert sorted(indices)==indices
    changes=[v for j,v in enumerate(matches) if j==0 or indices[j-1]!=indices[j]]
    first=[e for e in s['events71'] if e['stage']=='return']
    assert len(s['results71'])==len(first)
    bygen={q['g']:q for q in s['events71'] if q['stage']=='request'}
    stale=[x for x in first if x['g']!=x['currentGeneration']]
    routed={x['g'] for x in s['events71'] if x['stage']=='route'}
    latest=[x for x in s['events71'] if x['stage']=='apply'][-1]
    assert latest['aim']==steps[-1]['aim']==s['next']['direction']
    return dict(pid=s['pid'],signature=r['sources']['state.json'],zero=len(g)-len(ts),
        positive=len(matches),strict=len(strict),uniquePresentationPositions=len(poses),
        differentModelPositions=len({q['m'] for q in matches}),
        repeated=sum(x==y for x,y in zip(indices,indices[1:])),
        modelAhead=sum(x['m']!=x['p'] for x in matches),
        byStart=sum(x['completed']==x['p'] for x in matches),
        byEnd=sum(x['completedByEnd']==x['p'] for x in matches),
        first=matches[0]['relativeTime'],lastMatched=indices[-1],
        medianArrivalToFirstAppearance=st.median(x['arrivalToDisplay']for x in changes),
        gaps=intervals,firstCalls=calls[:4],medianAfter8=st.median(calls[8:]),
        callsOver20=len(long),over20WithGetOver5=sum(overlap[i]>5 for i in long),
        totalMsForLong=round(sum(calls[i] for i in long),4),
        overlapMsOnLong=round(sum(overlap[i]for i in long),4),
        solves=len(first),older=len(stale),olderRouted=sum(x['g']in routed for x in stale),
        generationBehind=dict(collections.Counter(x['currentGeneration']-x['g']for x in first)),
        previewAgeOnReturn=st.median(ms(x['t']-bygen[x['g']]['t']) for x in first),
        finalGeneration=latest['g'],finalDirectionCorrect=True,matched=matches)
if __name__=='__main__':
    print(json.dumps({k:record(k)for k in ['A1','B1','B2','A2']},indent=2))
