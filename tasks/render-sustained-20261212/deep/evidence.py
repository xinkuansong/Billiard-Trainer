"""Audit sealed runs and compute per-sequence paired deltas."""
from pathlib import Path
import hashlib,json
import numpy as np
from statistics import median
if not __debug__:raise RuntimeError('requires assertions')
here=Path(__file__).resolve().parent
reports={}
def audit(run,success=True,validation=True):
    path=Path('output/local-test-runs')/run
    data=json.loads((path/'run.json').read_bytes())
    assert (data['exit_code']==0)==success and data['state']=='reclaimed'
    ev=path/'evidence'
    for name,h in data['evidence_sha256'].items():assert hashlib.sha256((ev/name).read_bytes()).hexdigest()==h
    if success and validation:assert 'validation enabled' in (ev/('validate.log' if (ev/'validate.log').exists() else 'validation.log')).read_text().lower()
    reports[run]=len(data['evidence_sha256'])
    return ev
def read(p):return json.loads(p.read_bytes())
early=audit('9231bccfe6514d518cedc9b91bac1dfb')
audit('6c96392143ca429d80a3f87d19e3e80a',False)
wrong=audit('6fffa6ef9feb4f58a173b2874e7dec57')
right=audit('cabc67ba3a01403392840db635577353')
a=audit('87c55e4f33ad49a3ab2a9ec0acfbfa3e')
for ev,files in [(right,['handoff.swift','host.py']),(a,['light.py'])]:
    for f in files:assert (ev/f).read_bytes()==(here/f).read_bytes()
d=read(right/'audit.json')
assert all(h['reverseZ'] and h['encoder'] and (h['samples'],h['width'],h['color'],h['depth'])==(4,2360,115,252) for h in d['hook'])
for j,row in enumerate(d['frames']):
    assert row['baseline']==row['recovered'] and not row['diag']['hookOnly']['changedPixels']
    assert row['input']==read(early/'audit.json')['frames'][j]['input']==read(wrong/'audit.json')['frames'][j]['input']
    assert len(row['delta'])==row['diff']['changedPixels']*3
    del row['delta']
    row['lessEqual']=read(wrong/'audit.json')['frames'][j]['diag']
    row['withoutCloth']=read(early/'audit.json')['frames'][j]['removed']
d['passes']=len(d.pop('hook'))
(here/'handoff.json').write_text(json.dumps(d,indent=2)+'\n')
out=dict(numeric=read(a/'numeric.json'),runs=reports,timing={},images={})
total=0
for key in 'yaw roll spread moving rail fade edge high cluster lift empty'.split():
    obj=read(a/(key+'-time.json'))
    hashes=obj['hashes']
    rows=obj['frames']
    n=len(hashes['W'])
    assert len(rows)==2*n and set(hashes)==set('WTA')
    total+=n
    if (a/('W30-'+key+'.json')).is_file():
        arc=read(a/('W30-'+key+'.json'))['frames']
        assert [x['a'] for x in arc]==hashes['W']
        for row in rows: assert row['input']==arc[row['frame']]['input']
    for k in 'TA':
        changes=[]
        for row in [r for r in rows if r['arm']==k]:
            raw=(a/(key+'-'+k+'-'+str(row['frame'])+'-time.delta')).read_bytes()
            x=np.frombuffer(raw,'<u4').reshape(-1,3)
            v=x[:,1:].copy().view('u1').reshape(-1,2,4).astype(int)
            delta=np.abs(v[:,0]-v[:,1])
            assert len(x)==row['diff']['changedPixels'] and int(delta.max(initial=0))==row['diff']['maximumChannelDifference']
            assert np.count_nonzero(delta)==row['diff']['changedChannels']
            changes.append([len(x),int(delta.max(initial=0))])
        out['images'].setdefault(key,{})[k]=np.max(changes,axis=0).tolist()
    if not (a/(key+'-timing.json')).exists():continue
    times=read(a/(key+'-timing.json'))
    groups=[[r for r in times if r['group']==i] for i in range(9)]
    assert [''.join(r['arm'] for r in group) for group in groups]==['WW','WTA','TAW','AWT','WW','TWA','WAT','ATW','WW']
    for r in times:
        assert r['first']==hashes[r['arm']][0] and r['tail']==hashes[r['arm']][-1] and len(r['gpu'])==12
        assert min(r['gpu'])>0 and r['thermal']<2
    noise=[abs(100*(1-sum(y['gpu'])/sum(x['gpu']))) for x,y in groups[::4]]
    limit=max(5,2*median(noise))
    result=dict(noise=noise,threshold=limit)
    for k in 'WTA':
        raw=np.concatenate([r['gpu'] for r in times if r['arm']==k and r['group']%4])
        result[k]=np.percentile(raw,[50,95]).tolist()
    for x,y in ['WA','TA','WT']:
        pairs=[];orders=[]
        for g in groups:
            if len(g)==2:continue
            order=[r['arm'] for r in g]
            i,j=order.index(x),order.index(y)
            pairs.append([100*(1-sum(g[j][m])/sum(g[i][m])) for m in ('gpu','wall','encode')])
            orders.append(i<j)
        pairs=np.array(pairs)
        r=np.median(pairs,axis=0)
        sides=[float(np.median(pairs[np.array(orders)==side,0])) for side in (True,False)]
        result[x+y]=dict(gpu=r[0],wall=r[1],encode=r[2],byOrder=sides,paired=pairs[:,0].tolist(),signal=bool(r[0]>limit and r[1]>0 and min(sides)>0))
    out['timing'][key]=result
    print(key,'limit W→A wall T→A W→T medians P95',np.round([limit,*[result[k]['gpu'] for k in ('WA',)],result['WA']['wall'],result['TA']['gpu'],result['WT']['gpu'],*result['W'],*result['A']],3),result['WA']['signal'])
assert total==77
print(out['images'],reports)
(here/'light.json').write_text(json.dumps(out,indent=2,allow_nan=False)+'\n')
def verify_files(e,names):
    for f in names:assert (here/f).read_bytes()==(e/f).read_bytes()
precision=audit('c424b569c2bb430f907922625861c7e6')
verify_files(precision,['forward.py','inputs.py'])
c=read(precision/'precision.json')
assert c['samples']==516599 and all(c[k]['fullControl'] and c[k]['near']==47488 for k in ['safe','fast'])
(here/'precision.json').write_bytes((precision/'precision.json').read_bytes())
sweep=audit('fc81e797b9bd4d80baba643762a06d09')
verify_files(sweep,['host.py','depth.py','handoff.swift'])
proof=read(sweep/'audit.json')
assert proof['sha']==d['frames'][0]['baseline'] and proof['input']==d['frames'][0]['input']
assert all(x['color']['changedPixels']==2 and x['pixels']==proof['frames'][1]['pixels'] for x in proof['frames'][1:])
(here/'depth.json').write_bytes((sweep/'audit.json').read_bytes())
bench={}
for label,run in [('rate','0ae27dde1652410ebe47c03127a68b98'),('screen','dc2b101b32fa49f3b44b2b135f406898')]:
    base=audit(run)
    verify_files(base,['inputs.py','block.py',label+'.py','rate.swift'])
    assert (base/'rate.metal').read_bytes()==(here/(label+'.metal')).read_bytes()
    times=read(base/'timing.json')
    result=read(base/'result.json')
    deltas=[];control=[];earlier=[]
    for grp in range(1,16):
        group=[v for v in times if v['i']==grp]
        assert len(group)==3 and all(v['thermal']<2 for v in group)
        order=[v['method'] for v in group]
        if order==[0,0,0]:
            control.append(100*(1-group[-1]['ms']/group[0]['ms']))
        else:
            assert sorted(order)==[0,1,2]
            earlier.append(order.index(0)<order.index(2))
            deltas.append(100*(1-group[order.index(2)]['ms']/group[order.index(0)]['ms']))
    assert len(deltas)==12 and abs(median(deltas)-result['percentSaved'][2])<1e-8
    result.update(controls=control,byOrder=[median(np.array(deltas)[np.array(earlier)==b]) for b in [True,False]],pairs=deltas)
    bench[label]=result
    print(label,'controls',control,'byOrder',result['byOrder'])
(here/'rate.json').write_text(json.dumps(bench,indent=2)+'\n')
initial=audit('7be02ea5c5244ab28198073fb6db63c6',False)
batch=audit('2ebf38e20b9d4345b780583770830650',validation=False)
verify_files(batch,['batch.py','block.py','inputs.py','rate.swift'])
assert (initial/'rate/timing.json').read_bytes()==(batch/'rate/timing.json').read_bytes()
result=read(batch/'result.json')
for key in ('rate','screen'):
    assert (batch/key/'rate.metal').read_bytes()==(here/(key+'.metal')).read_bytes()
    data=read(batch/key/'timing.json')
    assert len(data)==93 and min(r['ms'] for r in data)>0
    gains=[];drifts=[]
    for j in range(1,32):
        arm=[r for r in data if r['i']==j]
        if j==16: continue
        if all(v['method']==0 for v in arm):
            drifts.append(abs(arm[2]['ms']/arm[0]['ms']-1)*100)
        else:
            byId={v['method']:v['ms'] for v in arm}
            assert sorted(byId)==[0,1,2]
            gains.append((1-byId[2]/byId[0])*100)
    assert len(gains)==24 and len(drifts)==6
    assert abs(median(gains)-result[key]['saved'][2])<1e-6 and abs(result[key]['limit']-max(5,2*median(drifts)))<1e-6
(here/'batch.json').write_bytes((batch/'result.json').read_bytes())
(here/'receipts.json').write_text(json.dumps(reports,indent=2)+'\n')
print('including batch',len(reports),sum(reports.values()))
