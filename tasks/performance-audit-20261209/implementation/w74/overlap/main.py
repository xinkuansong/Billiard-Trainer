"""Optimistic same-jobs analysis, never an emulated or observed GPU result.
Use recorded requests/durations. Account for the non-reentrant portion of input processing.
"""
from pathlib import Path
import json,hashlib,statistics as st
from collections import Counter
assert __debug__
h=Path(__file__).resolve().parent
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
read=lambda p:json.loads(p.read_bytes())
d=read(h/'timing.json')
assert d['script']==sha(h/'timing.py')
state=h.parents[4]/'output/performance-daily-wave74-20261214/device/direct/state.json'
assert d['source']['state.json']==sha(state)
s=read(state)
frames=d['rows']
rows=[z for z in frames if z['selected']]
stages=s['events71']
writes={x['g']:x['t'] for x in stages if x['stage'] in ['applyEnd','routeEnd']}
steps=s['steps']
moves=[(x['begin'],x['end'])for x in steps]
assert all(b<c for (_,b),(c,_) in zip(moves,moves[1:]))
assert not any(l<w<r for w in writes.values()for l,r in moves)
def afterBusy(t):
    return next((r for l,r in moves if l<=t<r),t)
def earlier(start,old):
    return min(old, start)
def evaluate(mode):
    # Except for fixed and dueNow the choice of all future jobs is supplied by an oracle.
    take={}
    cuts={}
    last=-1
    for row in rows:
        g=row['g']
        t=row['safeSnapshotAt']
        if mode=='fixed':
            launch=row['queued']-row['earliestShiftMS']/1000
        elif mode=='dueNow':
            launch=t if row['deadlineProxy']<=t else row['queued']
        elif mode=='advancePeriod':
            # Ignore any bound from the pre-window predecessor, snapshot cost, hand-off and other tasks.
            launch=max(t,last+1/24)
        elif mode=='noPeriod':
            launch=t
        else:raise ValueError(mode)
        assert launch<=row['queued']+1e-9
        if mode!='noPeriod':assert launch-last>=1/24-1e-9
        last=launch
        early=launch<row['queued']-1e-9
        ready=launch+row['solveMS']/1000 if early else row['computed']
        main=afterBusy(ready)
        assert main<=row['returned']+1e-8
        old=writes[g]
        tWrite=earlier(main+row['applyMS']/1000,old)if early else old
        take[g]=tWrite
        nextMove=steps[row['n']] if row['n']<79 else None
        slot=next((v for v in frames if v['g']==g+1),None)
        assert (slot is None)==(nextMove is None)
        cuts[g]=dict(input=row['n'],lead=1000*(row['queued']-launch),
            dueVsNextBeginMS=1000*(ready-nextMove['begin'])if slot else None,
            reductionToNextBegin=100*(1-(nextMove['begin']-launch)/(.001*row['solveMS'])) if slot else None,
            busyMS=1000*(main-ready),advanceWrittenMS=1000*(old-tWrite),
            willSlackAfterBusyMS=1000*(slot['will']-main)if slot else None,
            endSlackAfterBusyMS=1000*(slot['beforePresent']-main)if slot else None,
            observedWriteMS=row['applyMS'],willMarginMS=1000*(slot['will']-tWrite)if slot else None,
            endMarginMS=1000*(slot['beforePresent']-tWrite)if slot else None)
    out={}
    for key in ('will','beforePresent'):
        old=[max(k for k,t in writes.items()if t<=v[key])for v in frames]
        new=[max(k for k,t in (writes|take).items()if t<=v[key])for v in frames]
        assert old==d['availability'][key]['recorded']['latest']
        out[key]=dict(same=sum(v['g']==k for v,k in zip(frames,new)),better=[(v['g'],a,b) for v,a,b in zip(frames,old,new)if b>a],
                      lag=Counter(v['g']-k for v,k in zip(frames,new)))
    shifted=[g for g,c in cuts.items()if c['lead']>1e-6]
    gains=[cuts[g]['advanceWrittenMS']for g in shifted]
    out.update(shifted=shifted,mainConflicts=[g for g in shifted if cuts[g]['busyMS']>0],
            meanAllWrittenGainMS=sum(gains)/len(rows),totalMS=sum(gains),medianMS=st.median(gains),
            beforeNextMove=[g for g,z in cuts.items()if z['dueVsNextBeginMS'] is not None and z['dueVsNextBeginMS']<0],cuts=cuts)
    return out
stats={k:evaluate(k)for k in ['dueNow','fixed','advancePeriod','noPeriod']}
for k,x in stats.items():
 print(k,len(x['shifted']),len(x['mainConflicts']),round(x['meanAllWrittenGainMS'],3),
       x['will'],x['beforePresent'],x['beforeNextMove'])
for g in stats['fixed']['shifted']:
 z=stats['fixed']['cuts'][g];print(g,[round(z[k],4)for k in ['lead','busyMS','advanceWrittenMS','willSlackAfterBusyMS','endSlackAfterBusyMS','observedWriteMS','reductionToNextBegin']])
# A stay-behind read cannot change a committed frame. Show how the track's selection would change
# if the original deadline were blindly moved forward, even assuming no extra worker contention.
for mode in ['fixed','advancePeriod']:
 alerts=[]
 for g,cut in stats[mode]['cuts'].items():
    queue=next(r['queued']for r in rows if r['g']==g)
    new=queue-cut['lead']*.001+1/24
    old=queue+1/24
    j=next(k for k in writes if k>g)
    later=[v['g']for v in frames if v['g']>g and new<v['request']<=old]
    if later:alerts.append(dict(g=g,changedWindow=later,originalNext=j))
 stats[mode]['movedDeadlineAcrossRequests']=alerts
 print(mode,'moved deadlines',alerts)
out=dict(data=sha(h/'timing.json'),script=sha(Path(__file__)),results=stats)
(h/'main.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
