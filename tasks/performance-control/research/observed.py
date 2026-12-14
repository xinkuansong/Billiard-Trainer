"""Audit W76-03/04 from original touches, actions, poses and display callbacks. No mixing runs."""
from pair76 import run,read,root,sha
import json,sys,statistics as st,math
if not __debug__:raise RuntimeError("assertions required")
folder=root/'output/performance-daily-wave76-observed-20261214/device'
def evidence(tag):
    f=folder/tag
    s,b=read(f/'state.json'),read(f/'block.json')
    trace=s['origin76']
    assert trace['phase']=='restored' and not any(trace[k]for k in ['dropped','open','received'])
    rows=trace['events']
    assert [q['name']for q in rows]==['scriptScheduled','run','attached','scriptPlay','playCalled','playAccepted','scriptReturned','detach']
    assert trace['counts']=={q['name']:1 for q in rows}
    stamps=[q['t']for q in rows]
    assert stamps==sorted(stamps) and all(map(math.isfinite,stamps))
    assert [q['action']for q in b['inputs']]==['strike','contact','stop','toThird']
    start,contact,stop=[q['t'] for q in b['inputs'][:3]]
    assert stamps[4]<=start<=stamps[5] and stamps[-1]>=s['samples'][-1]['t']>=stop+7
    assert read(f/'launch.json')['result']['process']['processIdentifier']==s['pid']==s['arm']
    assert read(f/'args.json')[-2:]==['-w76Origin','-w69Arm='+tag[0]]
    positive=sorted(q['time'] for q in b['events']if q['event']=='shown' and q['time']>0)
    def cross(t):
        before=[u for u in positive if u<t]
        after=[u for u in positive if u>=t]
        return (after[0]-before[-1])*1e3 if after and before else None
    assert len(s['samples'])==9
    return s,dict(pid=s['pid'],strike=start,battery=s['samples'][0]['level'],tail=s['samples'][-1]['t']-stop,
        actionMs=(stamps[5]-stamps[4])*1000,contactGap=cross(contact),stopGap=cross(stop),
        idle1to7=sum(stop+1<=p<stop+7 for p in positive),args=sha(f/'args.json'))
def complete():
    order=['A1','B1','B2','A2']
    states={}; checks={}
    for name in ['B0']+order:states[name],checks[name]=evidence(name)
    assert len(set(q['pid']for q in checks.values()))==5
    times=[r['strike']for r in checks.values()]
    assert times==sorted(set(times))
    assert all(abs(checks[name]['battery']-checks['A1']['battery'])<=0.03 for name in order)
    assert all(states[k]['samples'][0]['board']==states['B0']['samples'][0]['board'] for k in order)
    stats=run(folder,order)
    assert stats['fullOrderAndNoExtraShot']
    result=stats['results']
    out={}
    for phase,metric in [('shot','fps'),('stroke','clubHz'),('early','ballsHz'),('after','ballsHz'),('steady','clubHz'),('roll','ballsHz')]:
        def pair(left,right):
            a,b=result[left][phase], result[right][phase]
            good=(a['share']<b['share'] if phase=='shot' else a['slow']>b['slow']) and a[metric]<b[metric]
            return dict(passDirection=good,slowDelta=b['slow']-a['slow'],metric=metric,
                        rateDelta=b[metric]-a[metric],p95Delta=b['p95']-a['p95'])
        pairs=[pair('A'+n,'B'+n)for n in '12']
        out[phase]=dict(pairs=pairs,both=all(row['passDirection']for row in pairs),
                 same=[pair(arm+'1',arm+'2')for arm in 'AB'])
    diffs={}
    for left,right in [('A1','B1'),('A2','B2'),('A1','A2'),('B1','B2')]:
        diffs[left+'-'+right]={}
        for k in ['solved','next']:
            a,b=states[left][k],states[right][k]
            diffs[left+'-'+right][k]=sorted(set(a)^set(b)|{z for z in a.keys() & b.keys() if a[z]!=b[z]})
    return dict(origin=checks,phases=out,controlDeltas=diffs,**stats)
if __name__=='__main__':
    print(json.dumps(evidence('B0')[1]if sys.argv[1:]==['check'] else complete(),indent=1,allow_nan=False))
