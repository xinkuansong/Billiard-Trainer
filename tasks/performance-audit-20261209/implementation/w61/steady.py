"""Replay no gestures. Attribute the sustained, displayed part of immutable device recordings."""
from pathlib import Path
import hashlib,json,sys,statistics as st,math,collections
root=Path(__file__).resolve().parent
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def ms(t):return round(t*1000,5)
def stat(vals):
    v=sorted(vals)
    return dict(n=len(v),med=round(st.median(v),4),p95=round(v[math.ceil(.95*len(v))-1],4),max=round(v[-1],4))if v else dict(n=0)
def analyze(d):
    direct=(d/'direct.json').is_file()
    raw=d/('direct.json' if direct else 'state.json')
    p=d if direct else d/'timing'
    a,b,r=read(p/'display.json'),read(p/'pipeline.json'),read(raw)
    assert r['pid']==a['pid'] and b['source']==sha(raw)
    assert a['raw']==sha(p/'state.json')
    aux=read(p/'state.json')
    assert all(aux[k]==r[k] for k in ('pid','events','frames','release'))
    fs=a['frames'];rows=b['rows'];ref=fs[0]['will']
    release=ms(r['release']-ref)
    inputs=[e for e in r['events']if e['type']=='aim']
    pans=[e for e in r['events']if e['type']=='pan']
    vals={}; pairs=[]
    for j,v in enumerate(inputs,1):
        u=next(z for z in reversed(pans) if z['t']<=v['t'])
        inside=lambda a,b:max(0,min(b,v['t'])-max(a,u['t']))
        waits=sum(inside(f['get'],f['ready']) for f in fs if 'ready'in f)
        vals[j]=dict(entry=ms(u['t']-ref),end=ms(v['t']-ref),cost=ms(v['t']-u['t']),overlap=ms(waits))
    known={e['k']:e for e in rows if e['candidates']==1}
    seen=set()
    failures=[]
    for j,f in enumerate(fs,1):
        if f['will']>r['release']:continue
        if j not in known:failures.append(j);continue
        v=known[j]
        assert v['table']==f['cmd'] and abs(v['will']-ms(f['will']-ref))<.01
        ids=[i for i,y in enumerate(inputs,1) if y['t']<=f['will'] and y['pose']==f['m']]
        ok=f['m']==f['didM'] and f['p']==f['didP'] and f['m'][12:15]==f['p'][12:15]
        match=ids[0]if len(ids)==1 and ok else None
        eligible=v['will']>=300 and v['swap']<=release and v['appMatch'] is True
        novel=match and match not in seen
        if match and v['appMatch']:seen.add(match)
        if not eligible:continue
        old=[u for i,u in known.items() if i<j and u['swap']>v['will']]
        ready=ms(f['ready']-ref)
        row=dict(k=j,will=v['will'],swap=v['swap'],age=v['age'],planned=v['plannedAge'],slip=v['miss'],passes=v['passes'],prior=len(old),
                 gap=round(v['swap']-known[j-1]['swap'],4) if j-1 in known else None,
                 get=ms(f['ready']-f['get']),postRead=max(0,ms(f['ready']-max(f['will'],f['get']))),
                 toSubmit=ms(f['commit']-f['will']),gpuQueue=ms(f['gpuStart']-f['commit']),gpu=ms(f['gpuEnd']-f['gpuStart']),
                 after=v['swap']-v['end'],comp=v['compEnd']-v['end'],afterComp=v['swap']-v['compEnd'],
                 near2=ready-known[j-2]['swap']if j-2 in known else None,layer=v['buffer'],input=match)
        if novel:
            row.update(fromEnd=v['swap']-vals[match]['end'],fromPan=v['swap']-vals[match]['entry'])
        pairs.append(row)
    active=[x for x in vals.values()if x['entry']>=300 and x['end']<=release]
    long=[x for x in active if x['cost']>5]
    a0=sorted(set(range(1,len(fs)+1)) - set(known))
    summary={k:stat(row[k]for row in pairs if row.get(k)!=None) for k in ('age','get','postRead','toSubmit','gpuQueue','gpu','after','comp','afterComp','planned','gap','fromEnd','fromPan','near2')}
    summary.update(pid=r['pid'],direct=r['direct'],unresolved=failures,unmatchedFull=a0,rate=r['rate'],msaa=r['msaa'],env=r['environment'],prior=dict(collections.Counter(x['prior']for x in pairs)),
                   cost=stat(v['cost'] for v in active),longInputs=len(long),longInside=sum(v['overlap']>.8*v['cost']for v in long),
                   costTotal=sum(v['cost']for v in active),overlap=sum(v['overlap']for v in active),
                   late=sum(row['slip']>0 for row in pairs),long=sum(row['gap']>25 for row in pairs if row['gap']),
                   newInputs=sum('fromPan'in row for row in pairs),extra=sum(x['age']>41.66 for x in pairs),
                   alreadyLate=sum(x['planned']>41.66 for x in pairs),extraRead=sum(x['age']>58.33 for x in pairs),
                   newAfterRelease=ms(r['release']-inputs[-1]['t']),solved=r['current'],rest=r['rest'],last=r['after']['aim']==inputs[-1]['aim'])
    assert all(y['appMatch']!=False for y in known.values())
    print(d.name if not direct else d.parent.name,r['pid'],summary['prior'],*[summary[k].get('med') for k in ['age','postRead','gpu','after','planned','near2','cost','fromPan']], 'age>41/lateGoal/slip/long',summary['extra'],summary['alreadyLate'],summary['late'],summary['long'],'inputs',len(active),len(long),summary['longInside'],summary['newInputs'])
    return dict(sources={str(f):sha(f)for f in [raw,p/'display.json',p/'pipeline.json']},summary=summary,frames=pairs,inputs=vals)
if __name__=='__main__':
    if len(sys.argv)==1:
        base=Path('output/performance-daily-wave54-20261213')
        trials={f'54-{n}':base/n/'gesture'for n in ('system','stills','feedback','core')}
        trials.update({f'{w}-{n}':Path('output')/f'performance-daily-wave{w}-20261214'/n for w in (59,60) for n in ('baseline','cached')})
        out={k:analyze(v)for k,v in trials.items()}
        (root/'existing.json').write_text(json.dumps({k:dict(sources=v['sources'],**v['summary']) for k,v in out.items()},indent=1)+'\n')
        (Path('output/performance-daily-wave61-20261214')/'rows.json').write_text(json.dumps(out))
    else:
        s=analyze(Path(sys.argv[1]))
        Path(sys.argv[2]).write_text(json.dumps(s,indent=1)+'\n')
