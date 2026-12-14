"""Aggregate by total time within the phase. Never join adjacent intervals across phase boundaries."""
from pathlib import Path
import json,sys,math
def phase(folder):
    def read(name):return json.loads((folder/name).read_bytes())
    original=read('summary.json')
    samples=read('readings.json')
    windows=original['windows']
    head=original['head']
    chunks=next((folder/'chunks').rglob('000000.json')).parent
    ts=sorted({e['t']for i in range(head['seq']+1)for e in json.loads((chunks/('%06d.json'%i)).read_bytes())['events']
               if e['kind']=='shown' and e['t']>0})
    out={}
    for kind in sorted(set(w['phase']for w in windows)):
        group=[w for w in windows if w['phase']==kind]
        gaps=[]
        for w in group:
            t=[x for x in ts if w['start']<=x<w['end']]
            assert len(t)==w['frames']
            gaps.extend(1000*(b-a)for a,b in zip(t,t[1:]))
        n=sum(w['frames'] for w in group)
        dt=sum(w['seconds']for w in group)
        assert len(gaps)==sum(w['intervals']for w in group)
        out[kind]=dict(count=len(group),time=dt,n=n,fps=n/dt if kind not in ('tail','postStopWithCamera')else None,
                     intervals=len(gaps),slow20=sum(g>20 for g in gaps),p95ms=sorted(gaps)[math.ceil(.95*len(gaps))-1]if gaps else None,
                     worstMs=max(gaps,default=None),short=sum(w['seconds']<0.1 for w in group))
    changes=[]
    for s in samples:
        energy=[s[k]for k in ('level','power','thermal','lowPower','brightness','active','attached','mode3D')]
        if not changes or energy!=changes[-1][1]:changes.append([s['wall'],energy,s['cause']])
    result=dict(phases=out,changes=changes,changeFields='level power thermal lowPower brightness active attached mode3D'.split())
    (folder/'phases.json').write_text(json.dumps(result,indent=1)+'\n')
    for k,d in out.items():print(k,d)
    return result
if __name__=='__main__':phase(Path(sys.argv[1]))
