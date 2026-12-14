"""Match one direct-render draw to a command, captured model/presentation and positive receipt.
This checks application CAMetalDrawable.presentedTime, not the Instruments compositor trace."""
from pathlib import Path
import sys,hashlib,json,statistics as st,collections,math
h=Path(__file__).resolve().parent
out=Path(sys.argv[1])
e=Path((out/'run.txt').read_text().strip())/'evidence'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
ms=lambda v:round(1000*v,5)
def metrics(v):
    a=sorted(v)
    return dict(n=len(a),mean=round(st.mean(a),5),p50=round(st.median(a),5),p95=round(a[math.ceil(.95*len(a))-1],5),max=round(max(a),5)) if a else dict(n=0)
sums=read(e/'shaders.json')
inputs=read(e/'input.json')
def analyze(s,raw,key):
    moving=key=='first'
    events=sorted([z for z in raw['frames'] if z['n']==s['n']],key=lambda z:z['id'])
    pick=lambda name:[a for a in events if a['event']==name]
    will,did,gets,receipts,gpu=map(pick,['will','did','get','shown','gpu53'])
    pos={z['id']:z['time']for z in receipts}
    assert len(pos)==len(receipts)
    assert s['source']==sums[s['arm']]
    ref=s['begin'];stop=s['release'];steps=s['inputs']
    rows=[];missing=[];seen=set();end=s['last']
    for i,w in enumerate(will):
        t=w['time'];prev=will[i-1]['time'] if i else s['wall']-.2
        post=will[i+1]['start']if i+1<len(will)else stop+.5
        done=[q for q in did if t<=q['start']<post]
        avail=[q for q in gets if prev<=q['start']<=q['time']<=w['start']]
        if len(done)!=1 or len(avail)!=1:
            missing.append([i+1,'pose/get',len(done),len(avail)])
            continue
        d=done[0];a=avail[0]
        commands=[q for q in gpu if q['drawable']==a['drawable'] and a['time']<=q['encode']<=w['start'] and d['start']<=q['submit']<=post]
        if len(commands)!=1:
            missing.append([i+1,'command',len(commands)])
            continue
        b=commands[0]
        assert b['ok'] and b['gpuEnd']>=b['gpuStart']>0 and not w['native'] and not d['native']
        r=pos.get(a['id'])
        if not r:missing.append([i+1,'receipt',r])
        stable=w['m']==d['m'] and w['p']==d['p'] and w['m'][12:15]==w['p'][12:15]
        ids=[j for j,u in enumerate(steps,1)if u['end']<=t and u['pose']==w['m']]
        match=ids[0] if stable and len(ids)==1 else None
        row=dict(i=i+1,command=b['id'],draw=a['id'],will=ms(t-ref),end=ms(b['gpuEnd']-ref),
                 get=ms(a['time']-a['start']),gpu=ms(b['gpuEnd']-b['gpuStart']),submit=ms(b['submit']-t),
                 at=ms(r-ref) if r else None,age=ms(r-t) if r else None,after=ms(r-b['gpuEnd'])if r else None,
                 steady=t>=will[0]['time']+.300 and bool(r and r<=stop),sample=match,stable=stable)
        if r and match and match not in seen:
            seen.add(match);u=steps[match-1]
            row.update(lag=ms(r-u['begin']),scheduled=ms(r-u['planned']))
        rows.append(row)
    assert len(set(z['command'] for z in rows))==len(rows)
    steady=[z for z in rows if z['steady']]
    cut=will[0]['time']+.30 if will else stop
    during=[z for z in rows if 0<=z['will']<=ms(stop-ref)]
    frames=[z for z in rows if z['at'] and z['at']<=ms(stop-ref)]
    pairs=[z for z in steady if z.get('lag')!=None]
    each=lambda items,name:metrics(z[name]for z in items if z.get(name)!=None)
    gaps=[round(b['at']-a['at'],5)for a,b in zip(frames,frames[1:])if b['steady']]
    newgap=[round(b['at']-a['at'],5)for a,b in zip(pairs,pairs[1:])]
    actual=[u for u in steps if cut<=u['begin']<=stop]
    ok=dict(valid=not s['invalid'] and s['active'] and s['rest'] and not end['table'] and not end['busy'],
        geometry=all((q['width'],q['height'])==tuple(raw['recipe62']['size'])for q in gets),
        stableCamera=moving or (s['same'] and all(w['m']==raw['camera62']for w in will+did)),
        input=(not moving and not steps)or(moving and [u['aim']for u in steps]==inputs['aim'] and all(u['first']and u['drag']and u['free'] for u in steps)),
        final=(not moving or bool(end.get('current') and end.get('complete') and end['direction']==inputs['aim'][-1])),
        firstWrite=s['arm']!='D' or bool(s['write'] and gpu and gpu[0]['encode']<=s['write'][0]<=s['write'][1]<=gpu[0]['submit']),
        gpuCoverage=len(rows)==len(will)==len(gpu) and len(steady)>0,
        steadyReceipts=all(i[0]<=len(will) and not(cut<=will[i[0]-1]['time']<stop-.12) for i in missing))
    return dict(n=s['n'],arm=s['arm'],checks=ok,failures=[k for k,v in ok.items()if not v],counts=dict(collections.Counter(a['event']for a in events)),
          begin=ref,duration=ms(stop-ref),thermal=[s['env']['thermal'],s['end']['thermal']],brightness=s['env']['brightness'],
          body=s['pages'],select=ms(ref-s['wall']),missing=missing,early=each(during[:20],'gpu'),later=each(during[20:],'gpu'),
          active=each(during,'gpu'),steadyGPU=each(steady,'gpu'),steadyAge=each(steady,'age'),gap=metrics(gaps),long=sum(z>25 for z in gaps),
          new=len(pairs),newGap=metrics(newgap),lag=each(pairs,'lag'),scheduled=each(pairs,'scheduled'),poses=[x['sample']for x in pairs],
          solverEntry=metrics(ms(u['end']-u['begin'])for u in actual),lastVisible=next((round(z['at']-ms(stop-ref),4) for z in rows if z.get('sample')==79 and z['at']),None),
          rows=rows)
def compare(key):
    path=out/'device'/key/'state.json';raw=read(path)
    assert raw['status']=='complete' and raw['pid']==read(path.parent/'launch.json')['result']['process']['processIdentifier']
    assert raw['hash62']=={k:v for k,v in sums.items()if k!='W'} and raw['direct'] and not raw['native'] and raw['rate']==60 and raw['msaa'] and not raw['closeup']
    assert len(raw['samples'])==8
    runs=[analyze(s,raw,key)for s in raw['samples']]
    x='Q'if key=='first'else 'D'
    assert ''.join(s['arm']for s in runs)=='A'+x+x+'AA'+x+x+'A'
    def gain(a,b):return round(100*(1-b/a),4)
    def delta(a,b,name='active'):return gain(a[name]['mean'],b[name]['mean'])
    pairs=[]
    for i in range(0,8,2):
        a,b=runs[i:i+2]
        if a['arm']!='A':a,b=b,a
        live=lambda r:{z['sample']:z['lag']for z in r['rows'] if z['steady']and 'lag'in z}
        l,m=live(a),live(b)
        ids=sorted(l.keys()&m.keys())
        pairs.append(dict(a=a['n'],b=b['n'],gain=delta(a,b),steady=delta(a,b,'steadyGPU'),early=delta(a,b,'early'),later=delta(a,b,'later'),
                          overlap=ids,lagDelta=metrics(m[i]-l[i]for i in ids),longChange=b['long']-a['long'],newChange=b['new']-a['new']))
    drift=[abs(delta(runs[i],runs[i+3]))for i in [0,4]]
    noise=max(5,2*st.median(drift))
    arms={}
    for name in ['A',x]:
        group=[a for a in runs if a['arm']==name]
        pool=lambda k:metrics(z[k]for a in group for z in a['rows']if z['steady'] and z.get(k)!=None)
        active=metrics(z['gpu']for a in group for z in a['rows']if 0<=z['will']<=a['duration'])
        arms[name]=dict(gpu=active,steadyGPU=pool('gpu'),lag=pool('lag'),age=pool('age'),scheduled=pool('scheduled'),
                         new=sum(a['new'] for a in group),long=sum(a['long'] for a in group),intervals=sum(a['gap']['n'] for a in group),
                         last=[a['lastVisible'] for a in group],pages=[a['body'] for a in group],bodyEnd=[a['thermal'] for a in group])
    med={k:round(st.median(z[k] for z in pairs),4)for k in ['gain','early','later','steady']}
    checks=dict(timestamp=all(not r['failures'] for r in runs),gain=med['gain']>noise,orders=all(st.median(z['gain']for z in pairs[i::2])>0 for i in (0,1)),
        p95=arms[x]['gpu']['p95']<=arms['A']['gpu']['p95'],long=arms[x]['long']<=arms['A']['long'],new=arms[x]['new']>=arms['A']['new'])
    if key=='first':
        checks.update(lag=arms[x]['lag']['p50']<=arms['A']['lag']['p50'] and arms[x]['lag']['p95']<=arms['A']['lag']['p95'],
                      matched=all(z['lagDelta'].get('p50',1)<=0 for z in pairs),last=all(v is not None for v in arms[x]['last']))
    fields=raw['samples'][0]['last']
    changes=[[k for k in fields.keys()|s['last'].keys() if fields.get(k)!=s['last'].get(k)] for s in raw['samples']]
    data=dict(source=sha(path),pid=raw['pid'],recipe=raw['recipe62'],env=raw['start62'],end=raw['end62'],motionEnd=changes,arms=arms,
              medians=med,pairs=pairs,drift=drift,noise=noise,checks=checks,runs=runs)
    (h/(key+'.json')).write_text(json.dumps(data,indent=1,ensure_ascii=False)+'\n')
    print(key,med,noise,checks)
    for r in runs:print(r['n'],r['arm'],r['failures'],r['active']['n'],r['active']['mean'],r['long'],r['new'],r['lag'].get('p50'),r['lastVisible'],r['thermal'])
for key in sys.argv[2:]: compare(key)
