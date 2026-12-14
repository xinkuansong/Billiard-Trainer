"""Sensitivity only. W64 does not label protected wakes. Reuse its observed service instants."""
from pathlib import Path
import sys,json,hashlib
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])
game=json.loads((h.parent/'w63/game.json').read_bytes())
data=[]
for key,digest in game['sha256'].items():
    b=(p/key).read_bytes()
    assert hashlib.sha256(b).hexdigest()==digest
    if key=='status.json':origin=json.loads(b)['samples'][0]['t']
    else:data.append(json.loads(b))
cmds=sorted((e for f in data for e in f['events'] if e['event']=='gpu53'),key=lambda e:e['issued'])
issued=[v['issued']-origin for v in cmds]
service=[v['entered']-origin for v in cmds]
assert service==sorted(service)
gap=game['queue']['longestIssueGap']
def replay(fold):
    tail=[]
    seq=-1
    k=0
    depth=[]
    peak=0
    for t in service:
        while k<len(issued) and issued[k]<=t:
            if fold and tail:tail[-1]=k
            else:tail.append(k)
            k+=1
            peak=max(peak,len(tail))
        if not tail:continue
        seq=tail.pop(0)
        depth.append((t,issued[seq]))
    assert seq==len(issued)-1
    return dict(peak=peak,claimed=len(depth),last=seq+1,
        enteredInsideGap=sum(gap['begin']<t<gap['end'] for t,_ in depth),
        pendingAtStop=[sum(i<=s['times'][2]<t for t,i in depth) for s in game['shots']])
orig=replay(False)
assert orig['peak']==game['queue']['peak']
assert orig['pendingAtStop']==[s['pendingAtStop'] for s in game['shots']]
out=dict(pid=game['pid'],source='W64 observed request and entry timestamps',
         limitation='Treating all notices as ordinary gives an optimistic limit, not an app performance prediction.',
         original=orig,allOrdinary=replay(True))
print(out)
(h/'history.json').write_text(json.dumps(out,indent=2)+'\n')
