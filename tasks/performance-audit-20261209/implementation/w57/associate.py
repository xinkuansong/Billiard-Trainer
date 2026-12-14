"""Match each isolated input burst to real GPU commands and built-in swaps, independently of screenshots."""
from pathlib import Path
import sys,json,bisect
h=Path(__file__).resolve().parent
gate=Path(sys.argv[1]).name=='gate'
outDir=h/'gate' if gate else h
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import Trace,read,sha,group,fmt,val
d=Path(sys.argv[1]).resolve()/'timing'
q=Trace(d.parent,d.parent,d.name,trial=True)
meta=read(d/'identity.json')
original=h.parent/'w54/pipeline.py'
assert meta['pipeline.py']==sha(original)
if gate:assert meta['gate.patch']==sha(outDir/'gate.patch')
# CPU exports can be added after the display join. main_cpu.py records their separate identities.
for name in ('state.json','display.json',*[n for n in meta if n.endswith('.xml')]):
    assert sha(d/name)==meta[name]
# Same latest-write, complete-output and built-in swap criteria as W54.
plain=original.read_text()
helpers=plain[plain.index("io=list(q.rows("):plain.index("rows=[]\nfor f in ds:")]
join=plain[plain.index('    res=dict(k=k,'):plain.index('\nok=[a for a in rows')]
exec(helpers)
assert all(meta[Path(k).name]==v for k,v in q.files.items())
allRows=[]
def union(frags):
    last=-1
    total=0
    for a,b in sorted((val(z,'start'),val(z,'start')+val(z,'duration'))for z in frags):
        total+=max(0,b-max(last,a))
        last=max(last,b)
    return round(total/1e6,5)
for sample in q.e['samples']:
    n=sample['n']
    ds=[f for f in q.d['frames']if f['n']==n and f['will']<sample['release']]
    t0=q.stamp(sample['inputs'][0]['arrival'])
    rel=lambda t:round((t-t0)/1e6,5)if t is not None else None
    rows=[]
    for f in ds:
        if not f.get('cmd'):
            rows.append(dict(k=f['idx'],unmatched=True))
            continue
        k=f['idx'];src,cmd=f['surface'],f['cmd']
        ref=q.stamp(f['receipt'])if f.get('receipt')else None
        targetEnd=lastGPU(cmd)
        assert targetEnd and abs(q.stamp(f['gpuEnd'])-targetEnd)<50000
        exec('if True:\n'+join)
        z=rows[-1]
        if z['candidates']!=1:continue
        assert z['appMatch'] is not False
        fs=[a for c in z['commands']for a in fragment(c)]
        z['fragMS']=union(fs)
        z['tableFragMS']=union(fragment(cmd))
        z['preReadMS']=union([a for a in fs if val(a,'start')<min(val(j,'start')for j in fs if 'Read Surface:'in fmt(j,'event-label'))])
        z['preReadCount']=sum(val(a,'start')<min(val(j,'start')for j in fs if 'Read Surface:'in fmt(j,'event-label')) for a in fs)
        z['reads']=[dict(ms=rel(val(a,'start')),label=fmt(a,'event-label').split('   (')[0])for a in fs if 'Read Surface:'in fmt(a,'event-label')]
        z['margin']=round(z['targetRefresh']-z['compComplete'],4)
        z['sourceWidths']=sorted({val(i,'width')for c in z['commands']for i in commands[c]
            if val(i,'access-type')==0 and val(i,'surface-id') not in [src,z['output'],z['plane']]})
        z['firstComposite']=rel(min(val(a,'start')for c in z['commands']for a in gpu[c]))
        z['input']=None
        if f['m']==f['didM'] and f['p']==f['didP'] and f['p'][12:15]==f['m'][12:15]:
            hits=[v for v in sample['inputs']if v['pose']==f['m'] and v['end']<=f['will']]
            if len(hits)==1:
                z['matchedPose']=hits[0]['index']
                if z['appMatch']:z['input']=z['matchedPose']
    assert len({x['swap']for x in rows if 'swap' in x})==sum('swap'in x for x in rows)
    inputs=[round(1000*(a['arrival']-sample['inputs'][0]['arrival']),3)for a in sample['inputs']]
    print('mode',sample['mode'],'arrival',inputs,'matched',sum('swap'in x for x in rows),'/',len(rows))
    for row in rows[:4]:
        print(row['k'],[row.get(x)for x in ['passes','fragMS','end','firstComposite','margin','swap','input','matchedPose','sourceWidths']])
    allRows.append(dict(mode=sample['mode'],origin=t0,arrivals=inputs,rows=rows))
(outDir/'timing.json').write_text(json.dumps(dict(identity=sha(d/'identity.json'),source=meta['state.json'],pid=q.n,runs=allRows),indent=1)+'\n')
