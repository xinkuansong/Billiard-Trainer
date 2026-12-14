"""Bound possible queue sleep time from total main-thread blocking inside each RBLayer command.
This count is independent of the presence of any named wait. No CPU states without evidence."""
from pathlib import Path
import json,sys,statistics
h=Path(__file__).resolve().parent
role=sys.argv[1]
d=h/role
def read(name):return json.loads((d/(name+'.json')).read_bytes())
b=read('blocked')
a=read('alignment')
assert a['run']==b['run'] and a['pid']==b['pid']
def span(s,a,b):return max(0,min(s['end'],b)-max(s['start'],a))
unresolved=[s for s in b['blocked']if not b['stacks'][s['stack']]]
def inside(s):return sum(span(s,r['a'],r['b'])for r in b['roots'])
allBlocked=sum(inside(s) for s in b['blocked'])
noStack=sum(inside(s)for s in unresolved)
assert abs(allBlocked-sum(r['states'].get('Blocked',0)for r in b['roots']))<.0001
assert sum(inside(s)for s in b['blocked']if s['imageQueue'])<=allBlocked+.0001
values=dict(run=a['run'],pid=a['pid'],observedMs=b['all']['queueMs'],blockedInsideMs=round(allBlocked,6),
     unresolved=len(unresolved),unresolvedInsideMs=round(noStack,6),
     unresolvedActiveMs=round(sum(span(s,0,a['release'])for s in unresolved),6))
times=read('intervals')
delays=[]
for row in times['partitions']:
 if row['preceding'].get('marks',0)==1:
    t=max(s['t']for s in times['labels']if s['label']=='marks'and s['t']<row['start'])
    delays.append(row['start']-t)
values['rootsWithOneScale']=len(delays)
values['startToRootMs']=[round(f(delays),6)for f in (min,statistics.median,max)]if delays else None
values['firstSolveOverlap']=b['solveWait'][0]['queueMs']
print(values)
(d/'bounds.json').write_text(json.dumps(values,indent=2)+'\n')
