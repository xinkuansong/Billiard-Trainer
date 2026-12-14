"""Supplement only. Retain original reducer, both definitions of sustained timing and both pose tests."""
import json,sys
from pathlib import Path
from reduce import read,ms,vec,diff,stats,sha
h=Path(__file__).resolve().parent
repo=h.parents[3]
root=repo/'output/performance-daily-wave71-20261214/device'
control=repo/'tasks/performance-control/research/aim.json'
ctrl=read(control)
fixed=read(h/'frozen.json')
q=read(h/'result.json')
states={k:read(root/k/'state.json')for k in fixed['order']}
ref=states['A1']['ready69']
def one(k,s):
    x=q['runs'][k];ledger=read(root/k/'ledger71.json')
    z=s['steps'];a=z[0]['arrival'];up=s['lift']
    c=ctrl[k];assert c['signature']==x['sources']['state.json']==sha(root/k/'state.json')
    ids=[]
    for stage in ['start69','ready69','final69']:
        check=s[stage]
        assert check['shas']==[fixed['N' if k[0]=='A' else 'B']]
        assert check['geometry']==fixed['geometry'] and check['fragment']==fixed['fragment']
        assert check['capacity']==16 and check['lights']==2 and check['slotBits']==ref['slotBits']
        ids.append(check['shas'][0])
    assert s['ready69']['byBall']==ref['byBall'] and len(ref['byBall'])==16
    cut=x['firstWill']+300
    span=(up-a)-cut/1000
    hits=[r for r in ledger['rows']if r['receipt']and cut<=r['receipt']['at']<ms(up-a)]
    pos=[v for v in c['matched']if v['relativeTime']>=cut]
    unique={}
    for v in c['matched']:unique.setdefault(v['p'],v)
    fresh=[v for v in unique.values() if v['relativeTime']>=cut]
    ev=s['events71']
    last=[e for e in ev if e['g']==ev[-1]['g']]
    assert last[0]['up']and last[-1]['stage']=='apply'
    final=s['results71'][-1]
    assert final['g']==last[0]['g']
    miss=[key for key in final.keys() & s['next'].keys() - {'free'}if final[key]!=s['next'][key]]
    return dict(surface=ids,slots=ref['byBall'],screen=s['maxRate'],samples=[[u['phase'],u['rate']]for u in s['samples']],
        firstWillPlus300=dict(cut=cut,span=span,n=len(pos),fps=len(pos)/span,
        strict=[v['n']for v in hits],fresh=[v['p']for v in fresh],visiblePositions=len(set(v['p']for v in pos))),
        firstP=c['matched'][0],lastP=c['matched'][-1],firstStrict=next((u['receipt'] for u in ledger['rows']if u['receipt']),None),
        unqueued=sum(1 for r in ledger['rows'] for g in r['requests'] if 'queue' not in g['stages']),
        cancelled=sum(u['cancel']for u in ev if u['stage']=='return'),
        queueMismatch=[r['n']for r in ledger['rows']for g in r['requests']if not g['queueAimSame']],
        generation=last[-1]['g'],lastDiff=miss,upToStage={e['stage']:ms(e['t']-up)for e in last},
        lastCameraDiff={i:y-x for i,(x,y)in enumerate(zip(vec(s['samples'][-1]['pose']),vec(s['lastPose'])))if x!=y},
        liftCall=ms(s['released']-up))
def pair(k,p):
    i,j=p['ids'];x,y=states[i],states[j]
    def prediction(a,b):
        return dict(fields=diff(a,b),eventCount=[len(v['events'])for v in [a,b]],
            eventKindMatch=[e[1] for e in a['events']]==[e[1] for e in b['events']],
            timeDelta=vec([b['time']])[0]-vec([a['time']])[0],
            finalChanged={key:[b-a for a,b in zip(vec(a['final'][key]),vec(b['final'][key]))]for key in diff(a['final'],b['final'])})
    ra,rb=[read(root/t/'ledger71.json')['rows']for t in [i,j]]
    common=sorted(set(runs[i]['firstWillPlus300']['strict']) & set(runs[j]['firstWillPlus300']['strict']))
    def gap(field):return stats(round(rb[u-1]['receipt'][field]-ra[u-1]['receipt'][field],6)for u in common)
    nodes=[]
    for a,b in zip(x['samples'],y['samples']):
        changes={t:[l for l,(v,w) in enumerate(zip(a['nodes'][t],b['nodes'][t])) if v!=w]for t in diff(a['nodes'],b['nodes'])}
        nodes.append(dict(phase=a['phase'],changed=changes))
    return dict(common=common,beginDelta=gap('lag'),plannedDelta=gap('fromPlan'),nodes=nodes,
        initial=prediction(x['solved'],y['solved']),end=prediction(x['next'],y['next']),
        sameLastPresentation=x['lastPose']==y['lastPose'],sameModel=x['readyPose']==y['readyPose'])
runs={k:one(k,s) for k,s in states.items()}
pairs={k:pair(k,v)for k,v in q['pairs'].items()}
(h/'detail.json').write_text(json.dumps(dict(control=sha(control),results=sha(h/'result.json'),runs=runs,pairs=pairs),indent=1)+'\n')
for k,r in runs.items():
    d=r['firstWillPlus300'];print(k,d['n'],round(d['fps'],3),len(d['strict']),len(d['fresh']),d['visiblePositions'],r['firstP']['p'],r['firstStrict']['at'],r['lastP']['p'],r['unqueued'],r['cancelled'],r['queueMismatch'],r['lastDiff'],r['upToStage'])
for k,v in pairs.items():print(k,v['beginDelta'],v['plannedDelta'].get('p50'),v['nodes'][0],v['end'])
