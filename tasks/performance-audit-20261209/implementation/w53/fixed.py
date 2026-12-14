"""Use the exact W52 inter-swap windows and system confirmations. Count where frames accumulate."""
from pathlib import Path
import json,hashlib,statistics as st,collections
K=Path(__file__).resolve().parent
N=K.parent/'w52'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
med=lambda x:round(st.median(x),3) if x else None
V=Path('output/performance-daily-wave51-20261213')
W=Path('output/performance-daily-wave52-20261213')
ledger=read(Path('tasks/render-sustained-20261212/review/ledger.json'))
out={}
for name,path in [('native',V/'native'),('direct',V/'direct')]+[(v,W/v/'direct')for v in ('trial','handoff','equal')]:
    for k in ('display.json','state.json'):assert sha(path/k)==ledger[name]['hashes'][k]
    fs=[r for r in read(path/'display.json')['frames']if r.get('confirmed')]
    samples=read(path/'state.json')['samples']
    ary=read(N/(name+'.json'))['rows']
    rows=[]
    for z in ary:
        if z['kind'] not in ('regular','long'):continue
        n=z['n']
        match=[f for f in fs if f['n']==n and f['idx']==z['idx']]
        assert len(match)==1
        f=match[0]
        s=f['swapTime']
        pre=[v for v in fs if v['n']==n and v['swapTime']<s]
        assert abs((s-f['gpuEnd'])*1000-(z['actual']-z['tableEnd']))<.05
        row=dict(n=n,idx=z['idx'],kind=z['kind'],getMs=1000*(f['ready']-f['get']),
           before=1000*(f['commit']-f['will']),front=1000*(f['gpuStart']-f['commit']),
           gpu=1000*(f['gpuEnd']-f['gpuStart']),after=1000*(s-f['gpuEnd']),overall=1000*(s-f['will']),
           previousPending=sum(a['swapTime']>f['will'] for a in pre),
           previousGPUBusy=sum(a['gpuEnd']>f['will'] for a in pre),
           previousFinished=sum(a['gpuEnd']<=f['will']<a['swapTime'] for a in pre),
           prevSwapLead=1000*(pre[-1]['swapTime']-f['gpuEnd']),
           newTarget=z['target']>0,vsync=z['tableEnd'],system=z.get('completeAll'))
        assert abs(row['overall']-sum(row[k] for k in ['before','front','gpu','after']))<.001
        rows.append(row)
    xs=[x for s in samples for x in s['inputs'][2:]]
    assert len(xs)==84
    hits=[(x,v)for x in xs for v in fs if v['get']<=x['begin']<v['ready'] and v['ready']-x['begin']>.001]
    stats={}
    for kind in ('regular','long'):
        r=[x for x in rows if x['kind']==kind]
        if not r:continue
        stats[kind]=dict(count=len(r),med={k:med([a[k] for a in r])for k in ('getMs','before','front','gpu','after','overall','prevSwapLead')},
           olderAtWill=collections.Counter((str(a['previousFinished'])+' done '+str(a['previousGPUBusy'])+' busy') for a in r),
           readyByPriorSwap=sum(a['prevSwapLead']>0 for a in r),readyByNextSlot=sum(a['vsync']<=0 for a in r))
    stats['input']=dict(hit=len(hits),beforeEnd=sum(x['end']<v['ready']for x,v in hits),
        medMs=med([(x['end']-x['begin'])*1000 for x in xs]))
    out[name]=dict(path=str(path),hashes={k:sha(path/k)for k in ('display.json','state.json')},summary=stats,rows=rows)
    print(name,stats['input'],stats['regular'])
(K/'fixed.json').write_text(json.dumps(out,separators=(',',':'))+'\n')
