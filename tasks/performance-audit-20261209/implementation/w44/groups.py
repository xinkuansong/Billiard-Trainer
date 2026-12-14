"""Keep each wait stack distinct. Group root submissions by observed preceding events."""
from pathlib import Path
from collections import defaultdict,Counter
import json,itertools
h=Path(__file__).resolve().parent
output={}
for role in ['control','isolated']:
    load=lambda key:json.loads((h/role/(key+'.json')).read_bytes())
    b=load('blocked');a=load('alignment');ticks=load('intervals')
    waits=defaultdict(list)
    for s in b['blocked']:
        if s['imageQueue']:waits[s['stack']].append(s)
    stacks=[b['stacks'][n] for n in waits]
    shared=list(itertools.takewhile(lambda row:len(set(row))==1,zip(*stacks)))
    distinct={}
    for n,ss in waits.items():
        assert all(s['switch'] and s['resume'] and sum(v['a']<=s['start']<s['end']<=v['inner']for v in b['roots'])==1 for s in ss)
        distinct[n]=dict(sleeps=len(ss),ms=round(sum(s['end']-s['start']for s in ss),6),
                         differingTail=b['stacks'][n][len(shared):])
    assert abs(sum(x['ms']for x in distinct.values())-b['all']['queueMs'])<.00001
    parts=ticks['partitions']
    counts=Counter((r['preceding'].get('page',0),r['preceding'].get('aim',0))for r in parts)
    index=defaultdict(list)
    for r in parts:index[r['preceding'].get('page',0)].append(r['queue'])
    perPage={n:dict(roots=len(v),queueMs=round(sum(v),6))for n,v in index.items()}
    output[role]=dict(pid=a['pid'],motionSha=a['motionSha'],sameFullStack=len(stacks)==1,stackPrefix=[r[0]for r in shared],
        stackDetails=distinct,groups=[dict(page=p,aim=i,roots=n)for (p,i),n in sorted(counts.items())],
        perPage=perPage,firstSurfaces=[v['write']for v in b['roots'][:6]],
        surfaces=dict(Counter(r['write']['surface']for r in b['roots'])))
    print(role,len(shared),counts,perPage,output[role]['surfaces'],[r['surface']for r in output[role]['firstSurfaces']])
(h/'groups.json').write_text(json.dumps(output,indent=2)+'\n')
