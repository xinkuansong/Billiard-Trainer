"""W72. Mark each native presentation with what had actually happened by will.
All cross-thread overlap is wall time, never attributed as exclusive/blocked CPU.
No replay. Source W71 raw + control's existing verified presentation IDs.
"""
from pathlib import Path
from collections import Counter
import statistics,math,hashlib,json
here=Path(__file__).resolve().parent
root=here.parents[3]
data=root/'output/performance-daily-wave71-20261214/device'
ctrl=root/'tasks/performance-control/research/aim.json'
original=here.parent/'w71/result.json'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
ms=lambda x:round(1000*x,6)
def stats(xs):
    v=sorted(xs)
    if not v:return dict(n=0)
    return dict(n=len(v),p50=round(statistics.median(v),5),p95=v[math.ceil(len(v)*.95)-1],max=v[-1],total=round(sum(v),5))
def count(rows,k):return dict(Counter(r[k] for r in rows))
def run(tag,review,prior):
    src=data/tag
    for fn in ('state.json','block.json'):
        assert sha(src/fn)==prior['sources'][fn]
    assert sha(src/'state.json')==review['signature']
    assert sha(src/'ledger71.json')==prior['ledger']
    s=read(src/'state.json')
    z=s['steps'];a=z[0]['arrival'];stop=s['lift']
    ev=read(src/'block.json')['events']
    def seq(k):return sorted((e for e in ev if e['event']==k),key=lambda e:e['start'])
    w,g,d=map(seq,('will','get','did'))
    pos={e['id']:e['time']for e in ev if e['event']=='shown'}
    cut=w[0]['start']+.300
    by={e['g']:{}for e in s['events71']}
    for e in s['events71']:by[e['g']][e['stage']]=e
    req=[r['request']['t'] for r in by.values() if not r['request']['up']]
    assert len(req)==79 and all(u['begin']<=t<=u['end'] for u,t in zip(z,req))
    waits=[(j,b['start'],b['time']) for j,b in enumerate(g)]
    def span(l,r):
        overlaps=[(j,ms(min(r,y)-max(l,x))) for j,x,y in waits if l<y and r>x]
        return dict(start=ms(l-a),end=ms(r-a),length=ms(r-l),
            get=round(sum(v for j,v in overlaps),6),over5=[j for j,x in overlaps if x>5])
    moves=[];previews=[]
    for i,(u,rq) in enumerate(zip(z,req),1):
        end=u['end'];begin=u['begin']
        moves.append(dict(i=i,planned=ms(u['planned']-a),sent=ms(u['sent']-a),arrival=ms(u['arrival']-a),
            queued=ms(u['arrival']-u['sent']),request=ms(rq-a),preRequest=ms(rq-begin),steady=cut<=begin<stop,
            beforeBegin=ms(begin-u['arrival']),**span(begin,end)))
    for gen,r in by.items():
        if 'return'not in r:continue
        v=r['return'];l=r['preview']['t'];action='route'if 'route'in r else 'apply'
        end=r[action]['t']
        previews.append(dict(g=gen,n=r['request']['n'],up=r['request']['up'],action=action,steady=cut<=l<stop,
          solve=ms(v['end']-v['start']),waiting=ms(v['delivery']-v['end']),lag=v['currentGeneration']-gen,**span(l,end)))
    def active(t):return next((entry for entry in previews if entry['start']<=ms(t-a)<entry['end']),None)
    frames=[];seen=set();rh=set()
    ledger=read(src/'ledger71.json')['frames']
    related=iter(review['matched'])
    for i,(w0,g0,log) in enumerate(zip(w,g,ledger)):
        t=w0['start'];display=pos[g0['id']]
        if not a<=display<stop:continue
        ck=next(related)
        assert abs(ms(t-a)-ck['will'])<.00001 and log['unique'] and log['i']==i
        j=ck['p'];idx=ck['m']
        new=j not in seen;seen.add(j)
        strict=log['match'];strictNew=bool(strict and strict not in rh)
        if strict:rh.add(strict)
        assert strict is None or j==strict
        u=z[j] if j<len(z)else None
        stage='done';wait=None;now=active(t)
        if u is not None:
            if t<u['sent']:stage='notSent'
            elif t<u['arrival']:stage='queue:'+now['action'] if now else 'queue:other'
            elif t<req[j]:stage='enteredBeforeRequest'
            elif t<u['end']:stage='modelAhead'if idx!=j else 'sameModel'
            else:stage='completed'
            wait=span(u['begin'],t) if u['begin']<t else None
        inflight=[j0 for j0 in range(i) if pos[g[j0]['id']]>=t]
        prev=g[i-1] if i else None
        frames.append(dict(i=i,will=ms(t-a),getStart=ms(g0['start']-a),getEnd=ms(g0['time']-a),
            get=ms(g0['time']-g0['start']),display=ms(display-a),fromWill=ms(display-t),afterGet=ms(display-g0['time']),
            steady=t>=cut,displayWindow=display>=cut,p=j,m=idx,new=new,strictNew=strictNew,
            nextStage=stage,previousGet=ms(prev['time']-prev['start'])if prev else None,
            nextEnd=ms(u['end']-t) if u else None,startedBeforeWill=u is not None and u['begin']<=t,
            nextSent=ms(u['sent']-t)if u else None,
            getInMoveBeforeWill=wait['get']if wait else 0,
            getInRouteBeforeWill=span(a+now['start']/1000,t)['get'] if now else 0,
            currentPreview=now['g'] if now else None,earlierPositiveNotShown=len(inflight),
            willEnd=ms(w0['end']-a),cameraNewLag=ms(display-z[j-1]['arrival']) if new else None))
    assert len(frames)==review['positive'] and len(seen)==review['uniquePresentationPositions']
    def summarize(steady):
        sel=lambda v:[x for x in v if not steady or x['steady']]
        f=sel(frames);m=sel(moves);p=sel(previews)
        late=[u for u in m if u['length']>20]
        repeated=[u for u in f if not u['new']]
        changed=[u for u in f if u['new']]
        old=[u for u in p if u['action']=='route']
        changedGaps=[round(y['display']-x['display'],5) for x,y in zip(changed,changed[1:])]
        def segment(items):
            return dict(length=stats(x['length']for x in items),get=stats(x['get']for x in items),
            over5=sum(x['get']>5 for x in items),multiple=sum(len(x['over5'])>=2 for x in items),
            outside=stats(round(x['length']-x['get'],6) for x in items))
        def measure(items):
            return dict(n=len(items),when=count(items,'nextStage'),priorOver5=sum(x['previousGet']>5 for x in items),
              earlierMoveGet=sum(x['getInMoveBeforeWill']>5 for x in items),
              earlierPreviewGet=sum(x['getInRouteBeforeWill']>5 for x in items),
              nearEnd=sum(0<x['nextEnd']<=1 for x in items if x['nextEnd'] is not None),
              alreadySent=sum(x['nextSent']<=0 for x in items if x['nextSent'] is not None))
        return dict(moves=segment(m),long=segment(late),longIdsWithoutGet=[u['i']for u in late if u['get']<=5],
            pre=stats(u['preRequest']for u in m),queued=stats(u['queued']for u in m),
            routes=segment(old),apply=segment([u for u in p if u['action']=='apply']),
            solve=stats(u['solve']for u in p),delivery=stats(u['waiting'] for u in p),frames=len(f),
            strict=sum(u['strictNew']for u in f),repeat=measure(repeated),new=measure(changed),
            freshGap=stats(changedGaps),freshSlow=sum(i>20 for i in changedGaps),
            firstFreshLag=stats(x['cameraNewLag']for x in changed),
            depth=count(f,'earlierPositiveNotShown'),age=stats(x['fromWill']for x in f),
            get=stats(x['get']for x in f),after=stats(x['afterGet']for x in f))
    return dict(pid=s['pid'],cut=ms(cut-a),up=ms(stop-a),first3=moves[:3],all=summarize(False),steady=summarize(True),
        frames=frames,moves=moves,previews=previews)
if __name__=='__main__':
    ref=read(ctrl);results=read(original)['runs']
    runs={k:run(k,ref[k],results[k])for k in results}
    (here/'phase.json').write_text(json.dumps(dict(source=sha(original),independent=sha(ctrl),runs=runs),indent=1)+'\n')
    for k,v in runs.items():
        r=v['steady']
        print(k,r['frames'],r['strict'],r['repeat'],r['new'],r['depth'])
        print('long',r['long'],v['all']['longIdsWithoutGet'],'pre',r['pre'])
        print('route',r['routes'],'age',r['age']['p50'],r['after']['p50'])
