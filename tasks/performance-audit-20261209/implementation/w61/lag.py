"""Are slow input handlers spanning more than one request? Does the pose match at readout?"""
from pathlib import Path
from collections import Counter
from steady import ms,read,sha,stat
import json
h=Path(__file__).resolve().parent
result={}
for k in ('page','surface'):
    q=read(h/(k+'.json'))
    raw,display,pipeline=map(Path,q['sources'])
    for f in (raw,display,pipeline):assert q['sources'][str(f)]==sha(f)
    d=read(raw)
    fs=read(display)['frames']
    t=lambda v:ms(v-fs[0]['will'])
    inputs=[x for x in d['events']if x['type']=='aim']
    vis=[z for z in q['frames']if 'fromPan'in z]
    assert all(a['input']<b['input'] for a,b in zip(vis,vis[1:]))
    n=[x for x in q['inputs'].values()if x['entry']>=300 and x['end']<=t(d['release'])]
    overlap=[]
    for x in n:
        intervals=[]
        for f in fs:
            if 'get' not in f:continue
            amount=min(x['end'],t(f['ready']))-max(x['entry'],t(f['get']))
            if amount>0:intervals.append([f['idx'],round(amount,5)])
        assert abs(sum(j for _,j in intervals)-x['overlap'])<.0001
        overlap.append(dict(**x,requests=intervals))
    counts=Counter((z['cost']>5,len(z['requests']))for z in overlap)
    summary=dict(display=sha(display),raw=sha(raw),counts=[dict(over5=slow,requests=m,inputs=freq)for (slow,m),freq in counts.items()],
                 frameCount=len(q['frames']),unresolvedPose=sum(not z['input']for z in q['frames']),
                 repeats=sum('fromPan'not in z and bool(z['input'])for z in q['frames']),new=len(vis),
                 shownIntervals=stat(b['swap']-a['swap'] for a,b in zip(vis,vis[1:])),
                 newerAtRead=sum(sum(x['t']<=fs[z['k']-1]['will']for x in inputs)>z['input']for z in vis),
                 newerAtCommit=sum(sum(x['t']<=fs[z['k']-1]['commit']for x in inputs)>z['input']for z in vis))
    print(k,summary['counts'],summary['shownIntervals'],summary['newerAtRead'],summary['newerAtCommit'])
    result[k]=dict(summary=summary,inputs=overlap)
(h/'lag.json').write_text(json.dumps(result,indent=1)+'\n')
