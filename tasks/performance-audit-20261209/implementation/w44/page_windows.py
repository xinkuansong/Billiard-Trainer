"""Which page evaluations have just one observed class of preceding VM publications?
These windows test co-occurrence only. Other publishers or UI state may also invalidate the page."""
from pathlib import Path
from collections import Counter
import sys,json,hashlib
home=Path(__file__).resolve().parent
base=Path(sys.argv[1]);result={}
for role,ev in [('control',base),('isolated',base/'isolated/evidence')]:
    f=ev/'T1/motion.json'
    m=json.loads((home/role/'metrics.json').read_bytes())
    assert m['motion']==hashlib.sha256(f.read_bytes()).hexdigest()
    d=json.loads(f.read_bytes())['events']
    z=next(r['t']for r in d if r['k']=='pan41')
    end=next(r['t']for r in d if r['k']=='release')
    ms=lambda v:round((v-z)*1000,6)
    spans=[s for s in d if s['k']=='span' and s['main'] and z<=s['t']<end]
    ui=sorted([r for r in d if r['k']=='ui44' and z<=r['t']<end],key=lambda r:r['t'])
    busy=m['before']['pending']
    pending=[];states=[];pages=[]
    for r in ui:
        if r['name']=='publish':
            innermost=min((s for s in spans if s['t']<=r['t']<s['end']),key=lambda s:s['end']-s['t'],default={'name':'other'})
            pending.append(innermost['name'])
        if r['name']in ('busy','ready'):
            states.append([busy,r['name']=='busy'])
            busy=r['name']=='busy'
        if r['name']=='page':
            pages.append(dict(t=ms(r['t']),causesObserved=dict(Counter(pending)),busyStates=states))
            pending=[];states=[]
    assert len(pages)==m['ui']['page']
    roots=json.loads((home/role/'intervals.json').read_bytes())['partitions']
    last=0
    for i,r in enumerate(roots):
        hits=[p for p in pages if last<=p['t']<r['start']]
        for p in hits:p.update(nextCommand=i+1,pagesBeforeCommand=len(hits))
        last=r['end']
    focus={}
    for k in ['launchSolveIfIdle','refreshFreeAimPrediction']:
        x=[p for p in pages if set(p['causesObserved'])=={k}]
        focus[k]=dict(pages=len(x),onlyPage=sum(p.get('pagesBeforeCommand')==1 for p in x),onlyOneTrueToTrue=sum(p['busyStates']==[[True,True]] for p in x),first=[p['t']for p in x[:3]])
    print(role,focus)
    result[role]=dict(motion=m['motion'],focus=focus,pages=pages,afterLastPage=pending)
(home/'page_windows.json').write_text(json.dumps(result,indent=1)+'\n')
