"""W71 native B and W74 direct. Recover camera, callback and solver event timelines."""
from fresh import analyze
from aim import box,digest,read,root
from generation import rows,stats_for
import math,statistics as st,json
if not __debug__:raise RuntimeError("assertions required")
def metric(v):
    v=sorted(v)
    return [round(x,5) for x in [st.median(v),v[math.ceil(len(v)*.95)-1],max(v)]]
def summary(p):
    fresh=analyze(p)
    s=read(p/'state.json');z=s['steps']
    ref=read(box/'B1/state.json')
    assert s['status']=='done' and s['next']['complete'] and s['next']['current']
    assert s['ready69']['shas']==s['final69']['shas']==ref['ready69']['shas']
    assert len(z)==len(ref['steps'])==79
    assert all(a[k]==b[k] for k in ('pose','delta','aim','index') for a,b in zip(z,ref['steps']))
    assert s['next']['direction']==z[-1]['aim']
    assert all(x['board']==ref['samples'][1]['board'] and x['active'] and x['thermal']==0 for x in s['samples'])
    solved=rows(s)
    lookup={tuple(u['pose'][12:15]):u['index'] for u in z}
    events=read(p/'block.json')['events']
    def group(k,t='start'):return sorted((q for q in events if q['event']==k),key=lambda e:e[t])
    w,g,d=map(group,['will','get','did'])
    shown={e['id']:e['time'] for e in group('shown','cb')}
    assert len(w)==len(g)==len(d)==len(shown)==len(set(v['id'] for v in g))
    gpu=group('gpu74','encode')
    if p.name=='direct':
        assert len(gpu)==len(w) and all(e['completed'] for e in gpu)
    vis=[];seen=set();lift=s['lift'];start=z[0]['arrival'];cut=w[0]['start']+.3
    after=[]
    for n,(a,b,c) in enumerate(zip(w,d,g)):
        t=shown[c['id']]
        if not t or t<start:continue
        assert b['end']<=t and t>=c['time'] and a['p']==b['p']
        if gpu:
            r=gpu[n]
            assert r['drawable']==c['drawable'] and c['time']<=r['encode']<=a['start']<=b['end']<=r['beforePresent']<t
        else:assert a['start']<=c['start'] and c['thread']==a['thread']==b['thread']
        i=lookup[tuple(a['p'][12:15])]
        assert t>=z[i-1]['arrival']
        if t>=lift:
            after.append((t,i));continue
        vis.append(dict(will=a['start'],screen=t,id=i,first=i not in seen,
             arrival=(t-z[i-1]['arrival'])*1000,issued=(t-z[i-1]['sent'])*1000))
        seen.add(i)
    assert after and after[-1][1]==79
    def window(axis,lo):
        run=[e for e in vis if e[axis]>=lo]
        moves=[e for e in run if e['first']]
        gaps=[(b['screen']-a['screen'])*1000 for a,b in zip(run,run[1:])]
        return dict(positive=len(run),new=len(moves),hz=round(len(moves)/(lift-lo),4),over20=sum(v>20 for v in gaps),
            gaps=metric(gaps),received=metric(e['arrival']for e in moves),issued=metric(e['issued']for e in moves),
            steps=[e['id']for e in moves])
    diff={}
    for stage in ('solved','next'):
        diff[stage]={k:[key for key,val in read(box/k/'state.json')[stage].items() if s[stage][key]!=val] for k in ('B1','B2')}
    return dict(freshness=fresh,whole=window('screen',start),will=window('will',cut),shown=window('screen',cut),
        callbacksOver20=sum(e['end']-e['begin']>.020 for e in z),
        firstFeedbackMS=round((vis[0]['screen']-start)*1000,4),first79AfterLift=round((next(t for t,i in after if i==79)-lift)*1000,4),
        postCount=len(after),zero=sum(not t for t in shown.values()),solver=stats_for(solved),release=solved[-1],
        comparison=diff,finalEvents=s['next']['events'])
if __name__=='__main__':
    paths=[box/'B1',box/'B2',root/'output/performance-daily-wave74-20261214/device/direct']
    print(json.dumps({p.name:summary(p)for p in paths},indent=1,allow_nan=False))
