"""Check the active window and the exact input intersections independently of trailing collectors."""
from pathlib import Path
import hashlib,sys,json,statistics as st,math
h=Path(__file__).resolve().parent
out=Path(sys.argv[1])
ev=Path((out/'run.txt').read_text().strip())/'evidence'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
pct=lambda w,k:round(sorted(w)[math.ceil(len(w)*k)-1],5)
summary=dict(app=read(ev/'app.json'),manifest=read(ev/'manifest.json'),shader=read(ev/'shaders.json'),inputs=sha(ev/'input.json'))
assert sha(ev/'joint.patch')==summary['manifest']['combined']
assert sha(h/'joint.patch')==sha(ev/'joint.patch')
for k in ('first','third'):
    v=read(h/(k+'.json'));p=out/'device'/k;b=read(p/'state.json')
    assert sha(p/'state.json')==v['source']
    runs=v['runs']; blocks=[]
    for a,r in zip(b['samples'],runs):
        assert a['n']==r['n']
        calls=sorted([z for z in b['frames'] if z['n']==a['n'] and z['event']=='will'],key=lambda z:z['time'])
        active=[i+1 for i,m in enumerate(calls) if a['begin']<=m['time']<=a['release']]
        f=[z for z in r['rows'] if z['i']in active]
        omitted=[round(1000*(calls[ix-1]['time']-a['release']),3) for ix,reason,*_ in r['missing'] if reason!='receipt']
        assert active==[z['i']for z in f] and all(t>0 for t in omitted)
        assert all(z['at']is not None for z in f if z['will']>300)
        assert all(z['stable']for z in f) if k=='third' else True
        assert len(f)>=60
        blocks.append(dict(n=a['n'],frames=len(f),zero=[z['i']for z in f if not z['at']],tailMS=omitted,
            firstFrame=f[0]['gpu'],mean60=st.mean(z['gpu']for z in f[:60]),mean21to60=st.mean(z['gpu'] for z in f[20:60]),
            meanFinal30=st.mean(z['gpu'] for z in f[-30:]),slowFrames=[z['i'] for z in f if z['gpu']>1000/60],
            L=round(sum(z['gpu']for z in f)/r['duration'],5),writeTimes=a['write']))
    trial=[b['samples'][j]for j in range(8)]
    pairs=[]
    for pair in v['pairs']:
        i,j=pair['a']-runs[0]['n'],pair['b']-runs[0]['n']
        aa,bb=trial[i]['inputs'],trial[j]['inputs']
        exact=sum(x['aim']==y['aim'] and x['pose']==y['pose'] for x,y in zip(aa,bb))
        assert exact==(79 if k=='first' else 0)
        agg={key:round(100*(1-blocks[j][key]/blocks[i][key]),5)for key in ('mean60','mean21to60','meanFinal30')}
        pairs.append(dict(A=pair['a'],X=pair['b'],exact=exact,**agg))
    sums={key:round(st.median(q[key] for q in pairs),5)for key in ('mean60','mean21to60','meanFinal30')}
    slow={key:sum(len(z['slowFrames'])for z,r in zip(blocks,runs)if r['arm']==key)for key in v['arms']}
    lags=[]
    if k=='first':
        for pair in v['pairs']:
            def age(index):
                return {z['sample']:z['lag']for z in runs[index-1]['rows']if z['steady']and 'lag'in z}
            a,x=age(pair['a']),age(pair['b'])
            lags.extend(x[z]-a[z]for z in pair['overlap'])
    comp=dict(n=len(lags),p50=round(st.median(lags),5),p95=pct(lags,.95),moreThan8msLater=sum(t>8 for t in lags),moreThan8msEarlier=sum(t< -8 for t in lags)) if lags else None
    sample=dict(source=v['source'],pid=v['pid'],args=sha(p/'args.json'),images={u.name:sha(u)for u in (p/'result').glob('*.png')},
        blocks=blocks,paired=pairs,medians=sums,over16_67=slow,lagDelta=comp,unchangedState=not any(v['motionEnd']),
        uniqueOrders=len(set(tuple(z)for z in b['boards62'])),solveLaunches=len(b['boards62']))
    summary[k]=sample
    print(k,sums,slow,comp)
    print('will/events without command after release', [z['tailMS'] for z in blocks if z['tailMS']])
    print('zero receipts',sum(len(z['zero']) for z in blocks))
(h/'joint.json').write_text(json.dumps(summary,indent=1,ensure_ascii=False)+'\n')
