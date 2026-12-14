"""Check the specific timing conflicts; speed factors are break-even arithmetic only."""
from pathlib import Path
import json,statistics as st,hashlib
assert __debug__
h=Path(__file__).resolve().parent
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
read=lambda p:json.loads(p.read_bytes())
d,m=map(lambda k:read(h/k),['timing.json','main.json'])
assert sha(h/'timing.json')==m['data'] and sha(h/'main.py')==m['script']
p=h.parents[4]/'output/performance-daily-wave74-20261214/device/direct/state.json'
assert d['source']['state.json']==sha(p)
s=read(p)
r={z['g']:z for z in d['rows']}
f=m['results']['fixed']
cases=[]
for c in m['results']['advancePeriod']['movedDeadlineAcrossRequests']:
    g,j=c['g'],c['originalNext']
    assert c['changedWindow']==[j]
    launch=r[g]['queued']-m['results']['advancePeriod']['cuts'][str(g)]['lead']/1000
    fired=launch+1/24
    old=r[g]['queued']+1/24
    step=s['steps'][r[j]['n']-1]
    assert r[j-1]['callbackEnd']<fired<step['sent']<=step['arrival']<=r[j]['request']<=old
    assert launch+.001*r[g]['solveMS']<fired and r[g]['written']<fired
    assert r[j+1]['request']<fired+1/24
    cases.append(dict(previous=g,observedNext=j,latestIfDueNow=j-1,
        previousMoveFinishedBeforeTickMS=1000*(fired-r[j-1]['callbackEnd']),
        advanceBeforeActualSendMS=1000*(step['sent']-fired),
        nextPeriodWouldMissByMS=1000*(fired+1/24-r[j+1]['request'])))
# First-frame threshold for current input. No prior launch constraint, return or main cost.
same=[100*(1-z['remainingMS']/z['solveMS'])for z in r.values()if z['selected']]
# End early enough for any handoff before the following input and separately to fit measured writes.
budget=[]
for g in f['shifted']:
    v=r[g]; step=s['steps'][v['n']]
    earliest=max(v['safeSnapshotAt'],v['deadlineProxy'])
    free=1000*(step['begin']-earliest)
    threshold=free-v['applyMS']
    cut=f['cuts'][str(g)]
    assert threshold>0 and cut['willMarginMS']<cut['endMarginMS']<0
    budget.append(dict(g=g,solveMS=v['solveMS'],toMoveMS=free,withWriteMS=threshold,
         reductionAtMovePct=100*(1-free/v['solveMS']),
         reductionIncludingWritePct=100*(1-threshold/v['solveMS'])))
def dist(xs):return [min(xs),st.median(xs),max(xs)]
# Generation g84 is a complete current delivery before g85; a matching direction alone cannot drop either.
stages=[(z['g'],z['stage'],z['t']-s['lift'])for z in s['events71'] if z['g']>=84]
assert [(g,tag)for g,tag,t in stages if tag in ('applyEnd','request')]==[(84,'request'),(84,'applyEnd'),(85,'request'),(85,'applyEnd')]
assert next(t for g,tag,t in stages if g==84 and tag=='applyEnd')<0
assert all(z['aim']==s['steps'][-1]['aim'] for z in s['events71']if z['g']in (84,85)and z['stage']=='request')
out=dict(source=sha(h/'main.json'),code=sha(Path(__file__)),case=cases,thresholds=budget,
          sameFramePct=dist(same),sixBeforeNextPct=dist([a['reductionAtMovePct']for a in budget]),
          sixWithOriginalWritePct=dist([a['reductionIncludingWritePct']for a in budget]),lastTwo=stages)
(h/'limits.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
print(cases)
for k,v in out.items():
 if k.endswith('Pct'):print(k,v)
print([r for r in stages if r[1] in ('request','applyEnd','queue')])
