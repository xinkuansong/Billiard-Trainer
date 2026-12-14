"""Read the new native ledger only. Show cadence by phase and the longest consecutive >20 ms intervals."""
import json,itertools,sys
from pathlib import Path
h=Path(__file__).resolve().parent
s=json.loads((Path(sys.argv[1])/'device/shot/block.json').read_bytes())
a,c,b=[q['t'] for q in s['inputs'] if q['action'] in ('strike','contact','stop')]
c,b=(c-a)*1000,(b-a)*1000
rows=json.loads((h/'ledger.json').read_bytes())
times=sorted(set((q['time']-a)*1000 for q in s['events'] if q['event']=='shown' and q['time']>0))
ids={round(t,5):i for i,t in enumerate(times)}
good={ids[f['shown']]:f for f in rows if f['shown'] and f['sameThread'] and f['shown'] in ids}
def phase(start,end):
    pairs=[(i-1,i) for i in range(1,len(times)) if start<=times[i-1] and times[i]<end]
    groups=[list(g) for slow,g in itertools.groupby(pairs,key=lambda p:times[p[1]]-times[p[0]]>20) if slow]
    starts=[dict(start=round(times[run[0][0]],3),stop=round(times[run[-1][1]],3),n=len(run)) for run in groups]
    gaps=[(good[i],good[j])for i,j in pairs if i in good and j in good]
    def of(x,y):return sum(y(g,h)>20 and x(g,h) for g,h in gaps)
    slow=lambda g,h:h['shown']-g['shown']>20
    return dict(longest=sorted(starts,key=lambda r:-r['n'])[:3],matchedPairs=len(gaps),
        slowShown=sum(slow(g,h)for g,h in gaps),
        over20ByStage={k:dict(total=of(lambda g,h:True,lambda g,h:h[k]-g[k]),withSlowShown=of(slow,lambda g,h:h[k]-g[k]))for k in ['will','get','ready','did']},
        slowWithLongAcquire=sum(slow(g,h) and h['ready']-h['get']>20 for g,h in gaps))
d={'stroke':phase(0,c),'roll':phase(c,b)}
(h/'periods.json').write_text(json.dumps(d,indent=1)+'\n')
print(d)
