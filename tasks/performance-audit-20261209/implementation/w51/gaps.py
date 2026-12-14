"""Analyze the already recorded swaps. A previous drawable exchange may free a future render."""
from pathlib import Path
import sys,json,statistics,hashlib,collections,math
base=Path(__file__).parent
home=Path(sys.argv[1])
def read(p):return json.loads(p.read_bytes())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def median(xs):return round(statistics.median(xs),3)
def summarize(rows):
    fields=['getWait','readyAfterPriorSwap','commitGap','gpuSpan','gpuBeforeNext','queueBeforeNext','targetAfterNext','swapDelay']
    return dict(n=len(rows),medians={k:median([r[k] for r in rows if r[k]!=None]) for k in fields if any(r[k]!=None for r in rows)},
          readyAfterCount=sum(0<r['readyAfterPriorSwap']<.003*1000 for r in rows),
          targetLater=sum((r['targetAfterNext'] or 0)>1 for r in rows),
          gpuFinishedBefore=sum(r['gpuBeforeNext']>0 for r in rows),
          queuedBefore=sum(r['queueBeforeNext']>0 for r in rows),
          getWaitOver25=sum(r['getWait']>25 for r in rows),priorOver25=sum(r['priorGap']>25 for r in rows))
def analyze(dst):
    scope={'sys':sys}
    code=(base/'link.py').read_text().split('marks=')[0].replace('Path(sys.argv[1])','Path('+repr(str(dst))+')')
    exec(code,scope)
    rows,val=scope['rows'],scope['val']
    d=read(dst/'display.json')
    ev=read(dst/'state.json')
    queue={val(r,'swap-id'):val(r,'timestamp')for r in rows('display-surface-queue')}
    swaps={(val(r,'timestamp'),val(r,'surface-id')):r for r in rows('display-surface-swap')}
    tick=sorted(val(r,'timestamp') for r in rows('display-vsyncs-interval'))
    stamp=lambda x:round((x+d['offset'])*1e9)
    result=[]
    for s in ev['samples']:
        start=s['inputs'][2]['planned']
        fs=[r for r in d['frames']if r['n']==s['n'] and r.get('confirmed')]
        for j,r in enumerate(fs):
            if j<3 or not start<=fs[j-1]['swapTime']<r['swapTime']<start+.45:continue
            p=fs[j-1]
            b=stamp(p['swapTime'])
            t=stamp(r['swapTime'])
            v=next(q for q in tick if q>b)
            z=swaps[(t,r['surface'])]
            u=queue[val(z,'swap-id')]
            assert abs(t-u-val(z,'delay'))<1000
            desired=val(z,'desired-presentation-time')
            out=dict(n=s['n'],idx=r['idx'],gap=(t-b)/1e6,priorGap=1000*(fs[j-2]['swapTime']-fs[j-3]['swapTime']),
                readyAfterPriorSwap=1000*(r['ready']-fs[j-2]['swapTime']),getWait=1000*(r['ready']-r['get']),
                commitGap=1000*(r['commit']-p['commit']),gpuSpan=1000*(r['gpuEnd']-r['gpuStart']),
                gpuBeforeNext=(v-stamp(r['gpuEnd']))/1e6,queueBeforeNext=(v-u)/1e6,
                targetAfterNext=(desired-v)/1e6 if desired else None,swapDelay=(t-u)/1e6)
            result.append({k:round(x,4) if isinstance(x,float) else x for k,x in out.items()})
    groups={k:summarize(g) for k,g in [('regular',[r for r in result if r['gap']<=25]),('long',[r for r in result if r['gap']>25])]if g}
    groups['rows']=result
    groups['queueSHA']=sha(dst/'display-surface-queue.xml')
    return groups
print(json.dumps({k:analyze(home/k)for k in ('native','direct')},indent=1))
