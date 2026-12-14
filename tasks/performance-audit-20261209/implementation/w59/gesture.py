"""Score actual SCNView poses with W51's unmodified matching criteria and retain every missing or zero receipt."""
from pathlib import Path
import sys,json,statistics,math,hashlib
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w51'))
from events import match
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def ms(t,s):return round((t-s)*1e3,5)
def stats(x):
    z=sorted(x)
    return dict(n=len(z),med=round(statistics.median(z),4),p95=z[math.ceil(.95*len(z))-1],max=z[-1]) if z else None
def gaps(x):return [ms(b,a)for a,b in zip(x,x[1:])]
def evaluate(d):
    p=d/'state.json'
    r=read(p)
    pans,x,receipts,frames,start,seen,on,intervals=match(r)
    assert r['native'] and not r['direct'] and r['status']=='gesture' and r['cached']==(d.name=='cached')
    assert all(t['native'] for t in r['frames'] if t['event']in ('will','did'))
    releases=r['release']
    changed=[dict(input=k,frame=v['frame'],shown=ms(v['at'],start),accepted=ms(x[k-1]['t'],start),
                  lag=ms(v['at'],x[k-1]['t']),aim=x[k-1]['aim']) for k,v in seen.items()]
    will=sorted([e for e in r['frames']if e['event']=='will'],key=lambda a:a['id'])
    for v in changed:v['age']=ms(start+v['shown']/1000,will[v['frame']-1]['time'])
    live=[z for z in changed if z['accepted']>=300 and z['shown']<=ms(releases,start)]
    accepted=[]
    for e in x:
        p0=[z for z in pans if z['t']<=e['t']][-1]
        accepted.append(dict(at=ms(e['t'],start),xy=p0['xy'],delta=e['delta'],aim=e['aim'],panToAccepted=ms(e['t'],p0['t'])))
    hits=[v['at']for v in seen.values()]
    pre=[a['time']for a in r['prep'] if a['event']=='shown' and a['time']>0]
    origin=r['start3D']if r['toggle']else r['entry']
    def counters(a):
        def cost(j):return dict(n=len(j),ms=round(sum(y[1]-y[0]for y in j)*1000,5))
        return dict(all=cost(a),gesture=cost([y for y in a if r['touch']<=y[0]<=releases]),sizes=sorted(set(tuple(y[2:])for y in a)))
    gets=[e for e in r['frames'] if e['event']=='get']
    zero=[e['id']for e in gets if receipts.get(e['id'])==0]
    missing=[e['id']for e in gets if e['id'] not in receipts]
    return dict(sha=sha(p),png=sha(d/'idle.png'),match=sha(h.parent/'w51/events.py'),pid=r['pid'],environment=r['environment'],end=r['end'],
        start=pans[0]['xy'],finish=pans[-1]['xy'],duration=ms(releases,start),touchToRecognition=ms(start,r['touch']),
        touchToFirstChange=ms(hits[0],r['touch']) if hits else None,showFirst=changed[:5],accepted=len(x),delta=sum(a['delta']for a in x),
        panToAccepted=stats(a['panToAccepted']for a in accepted),pans=len(pans),showCount=len(on),uniqueInputs=len(changed),
        changedIntervals=stats(gaps(hits)),changedLong=sum(g>25 for g in gaps(hits)),intervals=stats(intervals),long=sum(v>25 for v in intervals),
        age=stats(v['age'] for v in changed),lag=stats(v['lag']for v in changed),steadyAge=stats(v['age']for v in live),steadyLag=stats(v['lag']for v in live),
        firstKept=1 in seen,secondKept=2 in seen,lastShown=len(x)in seen,lastKept=r['after']['aim']==x[-1]['aim'],solved=r['current'],released=not r['after']['drag'],
        asleep=r['sleeping'],rest=r['rest'],aimFree=r['before']['free'] and r['after']['free'],firstPerson=r['before']['first'] and r['after']['first'],
        config={k:r[k]for k in ['bounds','scale','msaa','rate','closeup','toggle']},memoryMiB={k:round(v/1048576,3)for k,v in r.items()if k.startswith('memory')},
        make=counters(r['created']),update=counters(r['updated']),removed=r['removed'],toggleCost=ms(r['end3D'],r['start3D']),
        first3DReceipt=ms(min(a for a in pre if a>=origin),origin) if any(a>=origin for a in pre)else None,zero=zero,missing=missing,
        totalGets=len(gets),positive=len(frames),inputs=accepted,changes=changed)
if __name__=='__main__':
    t=Path(sys.argv[1])
    out={}
    for mode in ('baseline','cached'):
        d=t/mode
        if not (d/'state.json').exists():continue
        a=out[mode]=evaluate(d)
        print(mode,{k:v for k,v in a.items() if k not in ('sha','png','match','inputs','changes','showFirst')},a['showFirst'][:2])
    if len(out)==2:
        a,b=[out[k]for k in ('baseline','cached')]
        out['sameInputs']=[i['aim']for i in a['inputs']]==[i['aim']for i in b['inputs']]
        out['sameBefore']=read(t/'baseline/state.json')['before']==read(t/'cached/state.json')['before']
        out['sameAfter']=read(t/'baseline/state.json')['after']==read(t/'cached/state.json')['after']
        out['sameDisplayed']=[[x['input'],y['input']]for x in a['changes'] for y in b['changes'] if x['aim']==y['aim']]
        (h/'gesture.json').write_text(json.dumps(out,indent=1)+'\n')
