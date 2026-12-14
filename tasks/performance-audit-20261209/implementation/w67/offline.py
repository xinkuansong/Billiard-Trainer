"""No W67 device-performance sample. Compare W65 completed-command throughput with W66 pose-read spacing."""
from pathlib import Path
import sys,json,hashlib,statistics as stat,math
h=Path(__file__).resolve().parent
o=Path('output')
read=lambda f: json.loads(f.read_bytes())
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
roots={'A':o/'performance-daily-wave65-20261214/rack/device/A','B':o/'performance-daily-wave65-20261214/rack/device/B','native':o/'performance-daily-wave66-20261214/device/shot'}
ref=read(h.parent/'w66/result.json')
old=read(h.parent/'w65/result.json')
new=read(o/'performance-daily-wave67-20261214/device/shot/ready.json')
expected=read(roots['native']/'state.json')
assert all(new['samples'][0][k]==expected['samples'][0][k] for k in ('board','pose','aim','velocity','first','target'))
def sample(seq):
    xs=sorted(seq)
    return dict(n=len(xs),mean=stat.mean(xs),p50=stat.median(xs),p95=xs[math.ceil(.95*len(xs))-1],over20=sum(x>20 for x in xs))
def column(rows,k):return sample((q[k]-p[k])*1000 for p,q in zip(rows,rows[1:]))
def ms(x):return round(x*1e3,6)
def intervals(rows):
    spans=[(r['gpuStart'],r['gpuEnd'])for r in rows]
    assert all(x<y for x,y in spans)
    merged=[]
    for x,y in sorted(spans):
        if merged and merged[-1][1]>=x:merged[-1][1]=max(merged[-1][1],y)
        else:merged.append([x,y])
    return dict(spans=len(merged),unionMs=ms(sum(y-x for x,y in merged)),
        uncoveredMs=ms(sum(v-y for (x,y),(v,w) in zip(merged,merged[1:]))),
        overlap=sum(y>v for (x,y),(v,w) in zip(spans,spans[1:])))
out={'scope':'W65 direct and W66 native only. W67 stopped before recording.',
     'readyPID':new['pid'],'data':{}}
for arm,root in roots.items():
    f=root/'block.json'
    assert sha(f)==(ref['sha256']['block.json'] if arm=='native' else old['sha256'][arm+'/block.json'])
    b=read(f)
    a,c,t=[r['t']for r in b['inputs'][:3]]
    events=sorted(b['events'],key=lambda e:e.get('start',0))
    y={r['id']:r['time']for r in events if r['event']=='shown'}
    g={r['drawable']:r for r in events if r['event']=='gpu53'}
    w=[r for r in events if r['event']=='will']
    req=[r for r in events if r['event']=='get']
    assert len(req)==len(w)==len(y)
    rows=[]
    for i,(k,v) in enumerate(zip(req,w)):
        x={'will':v['start'],'ready':k['time'],'display':y[k['id']]}
        if g:
            cmd=g[k['drawable']]
            assert cmd['ok'] and k['time']<=cmd['encode']<=v['start']<=cmd['submit']
            for name in ('issued','submit','gpuStart','gpuEnd'):x[name]=cmd[name]
        else:
            assert v['start']<=k['start']<=k['time']
        rows.append(x)
    record={'pid':read(root/'state.json')['pid'],'block':sha(f),
            'initial':[{k:(ms(v-a) if v else None) for k,v in r.items()} for r in rows[:4]]}
    for phase,l,r in [('stroke',a+.2,c),('roll',c+.2,t)]:
        part=[x for x in rows if l<=x['display']<r]
        assert rows[rows.index(part[0]):rows.index(part[-1])+1]==part
        stats={k:column(part,k) for k in part[0]}
        if g:
            stats['gpuCoverage']=intervals(part)
            stats['endToDisplayMs']=sample(ms(row['display']-row['gpuEnd']) for row in part)
            stats['gpuReadyForNextTick']=sum(y['gpuEnd']<=x['display']+1/60 for x,y in zip(part,part[1:]) if y['display']-x['display']>.020)
        else:
            stats['gapAfterAcquireMs']=sample(ms(y['will']-x['ready']) for x,y in zip(part,part[1:]))
        record[phase]=stats
    out['data'][arm]=record
for phase in ['stroke','roll']:
    for arm,z in out['data'].items():
        u=z[phase]
        print(arm,phase,{k:round(v['mean'],4)for k,v in u.items()if isinstance(v,dict)and 'mean'in v},u.get('gpuCoverage'),u.get('gpuReadyForNextTick'),u['display']['over20'])
(h/'offline.json').write_text(json.dumps(out,indent=1)+'\n')
