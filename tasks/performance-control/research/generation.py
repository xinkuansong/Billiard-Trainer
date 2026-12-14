"""Split solved preview age by when a later request has actually reached the model."""
import statistics as stats,json,collections
from aim import read,box,digest,report
if not __debug__: raise RuntimeError('assertions required')
def rows(s):
    seq=s['events71']
    def select(k):
        values=[e for e in seq if e['stage']==k]
        assert len(set(e['g']for e in values))==len(values)
        return {e['g']:e for e in values}
    requests,queued,returned,routed,applied=map(select,['request','queue','return','route','apply'])
    assert list(requests)==list(range(6,86)) and list(queued)==list(returned)
    assert list(applied)==[g for g,e in returned.items() if g==e['currentGeneration']]
    assert [g for g,e in applied.items() if e['up']]==[85]
    assert all(requests[v['index']+5]['aim']==v['aim'] for v in s['steps'])
    output=[]
    for g,e in returned.items():
        q,r=queued[g],requests[g]
        elapsed=lambda a,b:round((a-b)*1000,5)
        time=[r['t'],q['queued'],e['start'],e['end'],e['delivery'],e['t']]
        assert time==sorted(time)
        behind=[max(i for i,v in requests.items() if v['t']<=u)-g for u in time[1:]]
        assert behind[-1]==e['currentGeneration']-g and min(behind)>=0
        output.append(dict(g=g,n=r['n'],lift=r['up'],lag=behind,routed=g in routed,
            requestToQueue=elapsed(q['queued'],r['t']),dispatch=elapsed(e['start'],q['queued']),
            solve=elapsed(e['end'],e['start']),delivery=elapsed(e['delivery'],e['end']),
            requestToReturn=elapsed(e['t'],r['t']),requestToApply=elapsed(applied[g]['t'],r['t']) if g in applied else None))
    return output
def stats_for(items):
    moving=[e for e in items if not e['lift']]
    def med(key): return round(stats.median(e[key] for e in moving),4)
    return dict(inDrag=len(moving),alreadyOlder=[sum(e['lag'][i]>0 for e in moving) for i in range(5)],
        routedOlder=sum(e['lag'][-1]>0 and e['routed'] for e in moving),
        longerThanFrame=sum(e['solve']>1000/60 for e in moving),
        lagOnReturn=dict(sorted(collections.Counter(e['lag'][-1] for e in moving).items())),
        mediansMS={k:med(k) for k in ('requestToQueue','dispatch','solve','delivery','requestToReturn')})
if __name__=='__main__':
    groups={}
    for tag in ('A1','B1','B2','A2'):
        p=box/tag/'state.json'
        assert digest(p)==report[tag]['sources']['state.json']
        unique=rows(read(p))
        groups[tag]=dict(sha=digest(p),summary=stats_for(unique),rows=unique)
    groups['pooled']=stats_for([e for v in groups.values() for e in v['rows']])
    print(json.dumps(groups,indent=1,allow_nan=False))
