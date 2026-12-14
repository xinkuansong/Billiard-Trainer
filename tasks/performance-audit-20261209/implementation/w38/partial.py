"""Diagnostics for rejected E2 only. Keep all records, no inferred presentations, no W36 match score."""
from pathlib import Path
from statistics import median
import sys,hashlib,json,collections
home=Path(__file__).resolve().parent
sys.path.insert(0,str(home.parent/'w36'))
from history import nums
def read(f):return json.loads(f.read_text())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
root=Path(sys.argv[1])
src=root/'E2'
e=read(src/'motion.json')['events']
def rows(k):return [v for v in e if v['k']==k]
def index(k):
 z=rows(k)
 v={p.get('seq',p.get('j')):p for p in z}
 assert len(v)==len(z)
 return v
iss,get,sub,gpu,hand,on=map(index,('issued','get','submit','gpu','handoff','on'))
assert list(iss)==list(get)==list(sub)==list(hand) and set(gpu)==set(iss) and set(on)<=set(iss)
assert all(gpu[i]['status']==4 and not gpu[i]['error'] for i in iss)
raw=read(home/'E1.json')
ref=read(home.parent/'w36/summary.json')['results']['B2']
old=read(Path(raw['result']['raw']).parent/'before.json')
new=read(root/'before.json')
o={'strict':'FAILED','sha':{f.name:sha(f) for f in [*root.glob('*.swift'),*root.glob('*.py'),*root.glob('*.json'),*src.glob('*.json'),root/'uuid.txt']},
   'result':{'raw':str(src),'modes':[]},'events':dict(collections.Counter(p['k'] for p in e)),
   'missingOn':sorted(set(iss)-set(on)),'zeroOn':[i for i in on if on[i]['t']==0],
   'changedManifestInputs':sorted(k for k in old.keys()|new.keys() if old.get(k)!=new.get(k)),
   'handoffBeforeGpuEnd':[i for i in hand if hand[i]['t']<gpu[i]['end']],
   'missingWill':[],'before':rows('before'),'after':rows('after'),'checks':rows('check')}
for n in (0,1):
 def pick(k):return [v for v in rows(k) if v['n']==n]
 arrival=pick('arrival');xs=pick('input')
 assert len(xs)==72 and len(arrival)==73 and [p['i'] for p in xs]==list(range(72*n,72*n+72))
 assert all(p['enabled'] for p in xs)
 a=arrival[0]['src'];end=pick('release')[0]['t'];after=pick('after')[0]['t'];base=raw['result']['modes'][n]
 assert a<end<after
 ms=lambda t:(t-a)*1000
 frames=[]
 for i,r in iss.items():
    if not a<=r['t']<after:continue
    d=sub[i];g=get[i];p=gpu[i];t=hand[i]
    assert r['t']<=g['t']<=g['end']<=d['start']<=d['encoded']<=d['end']
    w=[v for v in rows('will') if d['start']<=v['t']<=d['encoded']]
    assert len(w)<=1
    if not w:o['missingWill'].append(i)
    moment=on[i]['t'] if i in on else None
    frames.append(dict(j=i,issued=ms(r['t']),get=ms(g['t']),ready=ms(g['end']),will=ms(w[0]['t']) if w else None,
      start=ms(d['start']),encoded=ms(d['encoded']),commit=ms(d['end']),gpuStart=ms(p['t']),gpuEnd=ms(p['end']),
      present=ms(t['t']),on=ms(moment) if moment else None,
      receipt='missing' if moment is None else ('zero' if moment==0 else 'positive'),
      queued=1000*(g['t']-r['t']),fetch=1000*(g['end']-g['t']),encode=1000*(d['encoded']-d['start']),
      gpu=1000*(p['end']-p['t']),handoff=1000*(t['t']-p['end']),
      pending=sum(z['seq']<i and z['end']>r['t'] for z in sub.values())))
 window=[v for v in frames if v['issued']<ms(end)]
 pos=sorted([v['on'] for v in frames if v['on'] is not None])
 valid=[v for v in pos if 0<=v<ms(end)]
 s=dict(kick=[ms(r['t']) for r in rows('kick') if a<=r['t']<end],aims=sum(p['aim']==q for p,q in zip(xs,base['aims'])),
        poses=sum(p['pose']==q for p,q in zip(xs,base['poses'])),finalAim=xs[-1]['aim'][::2]==pick('after')[0]['direction'],
        finalPose=xs[-1]['pose']==pick('after')[0]['pose'],activeIssued=len(window),
        zero=[p['j'] for p in window if p['receipt']=='zero'],missing=[p['j'] for p in window if p['receipt']=='missing'],
        firstOn=min(valid,default=None),firstRequest=frames[0]['issued'],frames1200=sum(0<=p<1200 for p in pos),
        frames200to1200=sum(200<=p<1200 for p in pos),gaps25=sum(v-u>25 for u,v in zip(valid,valid[1:])),
        queue=nums([1000*(v['t']-v['src']) for v in arrival[:-1]]),lastOn=max(pos,default=None),after=ms(after),release=ms(end),
        mainEnd=nums([1000*(v['end']-z['src']) for v,z in zip(xs,arrival)]),
        snapshotWhilePending=[v['j'] for v in frames if v['commit']>ms(after)],
        active={k:nums([v[k] for v in window]) for k in ('pending','queued','fetch','gpu','handoff')},
        maxQueueAll=max(v['queued'] for v in frames),lastCommit=frames[-1]['commit'])
 print('mode',n,{k:v for k,v in s.items() if k not in ('active','mainEnd','queue')})
 print('mainQueue',s['queue']['p50'],s['queue']['p95'],'end',s['mainEnd']['p50'],s['mainEnd']['p95'])
 for k,z in s['active'].items():print(k,*[round(z[v],3) for v in ('p50','p95','maximum')])
 for v in frames[:5]+[frames[-1]]:print(v['j'],*[round(v[k],2) if v[k]!=None else '-' for k in ('issued','get','gpuStart','gpuEnd','present','on')])
 o['result']['modes'].append(dict(summary=s,frames38=frames,inputs=xs))
assert sum(len(v['frames38']) for v in o['result']['modes'])==len(iss)
print('gaps',o['missingOn'],o['zeroOn'],o['missingWill'],o['handoffBeforeGpuEnd'],o['changedManifestInputs'])
print('state',[{k:z[k] for k in ['gestures','thermal','pending','finalMatch','complete','balls','paths','lines','paused','mem']} for z in rows('after')])
(home/'E2-partial.json').write_text(json.dumps(o,ensure_ascii=False,indent=1,allow_nan=False))
