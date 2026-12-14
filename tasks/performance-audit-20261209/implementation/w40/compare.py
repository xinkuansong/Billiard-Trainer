"""Compare only new six-input candidate with T1, including image-independent model and timing boundaries."""
from pathlib import Path
import json,sys,hashlib,collections
home=Path(__file__).resolve().parent
def read(p):return json.loads(p.read_text())
a,b=map(Path,sys.argv[1:])
base=read(home.parent/'w39/T1.json')
assert a.parent.name==base['run'] and b.parent.name!=base['run']
assert hashlib.sha256((a/'T1/motion.json').read_bytes()).hexdigest()==base['sha256']['T1/motion.json']
src,dst=[read(p/'before.json')for p in (a,b)]
changed=[k for k in src.keys()|dst.keys() if k.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/')) and src.get(k)!=dst.get(k)]
assert not changed,changed
assert all((a/name).read_bytes()==(b/name).read_bytes() for name in ['args.json','run.py','device.py','probe.py','projection.swift'])
assert read(a/'T1/rig.json')==read(b/'T1/rig.json')
info=read(b/'T1/residency40.json')
ev=[read(folder/'T1/motion.json')['events']for folder in (a,b)]
def subset(i,k):return [r for r in ev[i] if r['k']==k]
def one(i,k):
    row,=subset(i,k)
    return row
report=dict(run=b.parent.name,setup=info,sourceChanges=changed,inputs={},states={},settings={},timing={})
for key in ['i','enabled','delta','aim','pose','playing','fps']:
    xs,ys=[[r[key] for r in subset(i,'input')] for i in range(2)]
    assert len(xs)==len(ys)==6
    report['inputs'][key]=sum(x==y for x,y in zip(xs,ys))
for k in ['before','after']:
    x,y=[one(i,k) for i in range(2)]
    diff={f:[x.get(f),y.get(f)] for f in x.keys()|y.keys() if f!='t' and x.get(f)!=y.get(f)}
    report['states'][k]=diff
for j,d in enumerate([a,b]):
    inp=subset(j,'input')
    spans=[v for v in subset(j,'span') if v['name']=='requestLiveTrajectoryPreview' and v['main'] and any(i['start']<=v['t']<=v['end']<=i['end'] for i in inp)]
    assert len(spans)==6 and all(i['enabled'] and i['fps']==60 for i in inp)
    assert one(j,'after')['direction']==[inp[-1]['aim'][k]for k in [0,2]]
    assert one(j,'after')['pose']==inp[-1]['pose']
    report['settings'][d.parent.name]=read(d/'T1/config.json')
    assert len({(v['w'],v['h'],v['format'],v['samples'])for v in subset(j,'get')})==1 and all((v['w'],v['h'],v['format'],v['samples'])==(2360,1640,81,4) for v in subset(j,'get'))
    t0=subset(j,'arrival')[0]['src']
    ms=lambda t:round(1000*(t-t0),6)
    report['timing'][d.parent.name]=dict(inputs=[[ms(z['src']),ms(z['t']),ms(i['end'])]for z,i in zip(subset(j,'arrival'),inp)],
      requests=len(spans),lastCommit=ms(subset(j,'submit')[-1]['end']),after=ms(one(j,'after')['t']),
      lease=[{k:ms(t) if k in ('t','offered','end') else t for k,t in r.items()} for r in ev[j] if r['k'] in ('begin40','end40')])
report['bindingOK']=info['status']=='ready' and len(subset(1,'begin40'))==len(subset(1,'end40'))==1 and one(1,'end40')['reason']=='completed'
(home/'comparison.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
print(info,report['inputs'],report['states'],report['timing'][b.parent.name])
assert all(n==6 for n in report['inputs'].values())
assert all(not set(v).difference({'mem'})for v in report['states'].values())
assert report['bindingOK']
