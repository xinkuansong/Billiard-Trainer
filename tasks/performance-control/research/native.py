"""Check present intervals from raw outcomes only. No imputation for zero times."""
import statistics as st,json,hashlib,math
from pathlib import Path
if not __debug__:
    raise RuntimeError('Assertions required')
root=Path(__file__).resolve().parents[3]
box=root/'output/performance-daily-wave69-20261214/device'
defs=json.loads((root/'tasks/performance-audit-20261209/implementation/w69/frozen.json').read_bytes())
summary={}
assert defs['order']==['A1','B1','B2','A2']
for tag in defs['order']:
    p=box/tag
    d,s=[json.loads((p/(n+'.json')).read_bytes()) for n in ['block','state']]
    assert s['status']=='done'
    for stage in ['ready69','final69']:
        assert s[stage]['shas']==[defs['B' if tag.startswith('B')else 'N']]
    at={o['action']:o['t'] for o in d['inputs']}
    a,c,t=map(at.get,['strike','contact','stop'])
    gets=sorted((e for e in d['events']if e['event']=='get'),key=lambda q:q['start'])
    wills=sorted((e for e in d['events']if e['event']=='will'),key=lambda q:q['start'])
    replies=[e for e in d['events'] if e['event']=='shown']
    stamps={e['id']:e['time']for e in replies}
    ts=[stamps.get(g['id'],0)for g in gets]
    assert len(gets)==len(wills)==len(replies)==len(stamps)
    assert {g['id'] for g in gets}==set(stamps)
    assert all(w['start']<=g['start'] for w,g in zip(wills,gets))
    assert all(g['start']<w['start'] for g,w in zip(gets,wills[1:]))
    positive=[x for x in ts if x>0]
    assert sorted(set(positive))==positive
    def phase(lo,hi):
        idx=[i for i,x in enumerate(ts)if lo<=x<hi]
        times=[ts[i] for i in idx]
        d=[1000*(y-x)for x,y in zip(times,times[1:])]
        p95=sorted(d)[math.ceil(.95*len(d))-1]
        return dict(count=len(idx),fps=len(idx)/(hi-lo),share=100*sum(x<=20 for x in d)/len(d),slow=sum(x>20 for x in d),
            p95=p95,largest=max(d),willInterval=(wills[idx[-1]]['start']-wills[idx[0]]['start'])*1000/(len(idx)-1),
            readDisplay=st.median(1000*(ts[i]-wills[i]['start'])for i in idx))
    firstMoved=next((ts[i] for i,x in enumerate(wills) if ts[i]>0 and x['poses'][17][12:15]!=wills[0]['poses'][17][12:15]),None)
    summary[tag]=dict(pid=s['pid'],sha=hashlib.sha256((p/'block.json').read_bytes()).hexdigest(),
        zero=len(ts)-len(positive),first=(positive[0]-a)*1000,
        firstCue=(firstMoved-a)*1000 if firstMoved else None,last=(positive[-1]-t)*1000,
        shot=phase(a,t),stroke=phase(a,c),roll=phase(c,t),steadyStroke=phase(a+.2,c),
        early=phase(c+.2,c+2.2),late=phase(c+2.2,t),
        idle1to7=sum(t+1<=x<t+7 for x in positive))
if __name__=='__main__':
    print(json.dumps(summary,indent=2))
