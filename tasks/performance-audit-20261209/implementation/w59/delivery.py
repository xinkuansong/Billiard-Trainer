"""Resolve scanout using W54. Keep system-only and dual-confirmed directions distinct."""
from pathlib import Path
from collections import Counter
import sys,json,statistics
h=Path(__file__).resolve().parent
from gesture import read,sha,ms,stats,gaps
t=Path(sys.argv[1])
out={}
for mode in ('baseline','cached'):
    d=t/mode
    f=d/'timing/pipeline.json'
    if not f.exists():continue
    p=read(f)
    raw=read(d/'state.json')
    assert p['source']==sha(d/'state.json')
    a=read(d/'timing/display.json')
    fs=a['frames']
    assert a['pid']==raw['pid']
    origin=fs[0]['will']
    x=[e for e in raw['events'] if e['type']=='aim']
    pan=[e for e in raw['events'] if e['type']=='pan']
    start=pan[0]['t']
    dt=ms(origin,start)
    def rel(t):return round(t+dt,4)
    done=ms(raw['release'],start)
    eligible=[f for f in fs if f['will']<=raw['release']]
    seen={}
    both={}
    rows=[]
    for y in p['rows']:
        z=fs[y['k']-1]
        if y['candidates']!=1:continue
        assert y['table']==z['cmd'] and y['k']==z['idx']
        ids=[k+1 for k,e in enumerate(x)if e['pose']==z['m'] and e['t']<=z['will']]
        stable=z['m']==z['didM'] and z['p']==z['didP'] and z['p'][12:15]==z['m'][12:15]
        k=ids[0]if len(ids)==1 and stable else None
        row=dict(k=z['idx'],input=k,will=rel(y['will']),gpuEnd=rel(y['end']),compEnd=rel(y['compEnd']),target=rel(y['targetRefresh']),
            shown=rel(y['swap']),matched=y['appMatch'],late=y['miss'],passes=y['passes'],age=y['age'],table=round(y['end']-y['will'],4),
            afterGPU=round(y['swap']-y['end'],4),afterComposition=round(y['swap']-y['compEnd'],4))
        if k:
            row['lag']=round(row['shown']-ms(x[k-1]['t'],start),4)
            row['xy']=next(e['xy']for e in reversed(pan)if e['t']<=x[k-1]['t'])
            if row['shown']<=done:
                seen.setdefault(k,row)
                if y['appMatch']:both.setdefault(k,row)
        rows.append(row)
    active=[r for r in rows if 0<=r['shown']<=done]
    steady=[r for r in active if r['will']>=300 and r['matched']]
    span=[round(b['shown']-a['shown'],5)for a,b in zip(active,active[1:])]
    final=[r for r in fs if r.get('receipt') and r['m']==r.get('didM')==x[-1]['pose'] and r['p']==r.get('didP') and r['p'][12:15]==r['m'][12:15] and r['will']>=x[-1]['t']]
    def gist(r):return [[z['k'],z['input'],z['shown'],z['lag']]for z in list(r.values())[:4]]
    detail=out[mode]=dict(source=sha(f),pid=a['pid'],release=done,willBeforeRelease=len(eligible),joined=len(rows),
        preRelease=len(active),noApp=[r['k']for r in rows if r['matched']==None],conflicts=[r['k']for r in rows if r['matched']==False],
        late=[r['k']for r in rows if r['late']],over25=[(j+1,g)for j,g in enumerate(span) if g>25],
        swaps=stats(span),systemFirst=gist(seen),dualFirst=gist(both),directions=len(seen),dualDirections=len(both),
        releaseToFinal=ms(final[0]['receipt'],raw['release'])if final else None,
        steady={k:stats(r[k]for r in steady)for k in ['table','afterGPU','afterComposition','age','passes']},
        steadyLag=stats(z['lag']for z in both.values() if z['will']>=300),first4Passes=sum(z['passes']for z in rows[:4]))
    print(mode,detail)
    (d/'timing/delivery.json').write_text(json.dumps(rows,indent=1)+'\n')
if len(out)==2:(h/'delivery.json').write_text(json.dumps(out,indent=1)+'\n')
