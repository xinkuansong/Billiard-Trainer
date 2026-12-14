"""Read receipt times for the two isolated camera segments, without extrapolating hardware utilization."""
import json, statistics as st, math, sys
from pathlib import Path
root=Path(sys.argv[1])
def get(f):return json.loads(f.read_text())
def pct(data,p):return sorted(data)[math.ceil(len(data)*p)-1]
def stats(data):
    if not data:return None
    return dict(n=len(data),mean=st.mean(data),median=st.median(data),p95=pct(data,.95),maximum=max(data))
def info(events,mode):
    def hits(kind):return [v for v in events if v['k']==kind and v.get('n')==mode]
    before,after=hits('before')[0],hits('after')[0]
    inputs=hits('input')
    assert len(inputs)==72 and [v['i'] for v in inputs]==list(range(mode*72,mode*72+72))
    start=inputs[0]['wake'];end=hits('release')[0]['t']
    inside=lambda t:start<=t<end
    gets={v['j']:v for v in events if v['k']=='get' and inside(v['t'])}
    on=[v for v in events if v['k']=='on' and v['t']>0]
    stamps=sorted(v['t'] for v in on if inside(v['t']))
    intervals=[1000*(b-a) for a,b in zip(stamps,stamps[1:])]
    assert len(intervals)>0
    lag=[(v['t']-gets[v['j']]['t'])*1000 for v in on if v['j'] in gets]
    ids=set(v['j'] for v in on)
    result=dict(before=before,after=after,enabled=sum(x['enabled'] for x in inputs),fps=sorted(set(x['fps'] for x in inputs)),
        activeMs=(end-start)*1000,draws=sum(x['k']=='will' and inside(x['t']) for x in events),
        presented=len(stamps),observedHz=(len(stamps)-1)/(stamps[-1]-stamps[0]),intervalMs=stats(intervals),
        long=sum(t>25 for t in intervals),longPercent=100*sum(t>25 for t in intervals)/len(intervals),
        getMs=stats([(v['end']-v['t'])*1000 for v in gets.values()]),unconfirmed=len(set(gets)-ids),getToScreenMs=stats(lag),
        wakeMs=stats([(v['woke']-v['wake'])*1000 for v in inputs]),apiMs=stats([(v['end']-v['start'])*1000 for v in inputs]),
        cpuMs=stats([v['cpu'] for v in inputs]),firstPresentedMs=1000*(stamps[0]-start))
    # Repeated camera matrices do not prove identical pixels (paths, balls and overlays may change).
    poses=[v['pose'] for v in sorted(events,key=lambda x:x.get('t',0)) if v['k']=='will' and inside(v['t'])]
    result['samePoseDraws']=sum(a==b for a,b in zip(poses,poses[1:]))
    result['newPoseDraws']=len(poses)-result['samePoseDraws']-1
    result['modelChanges']=sum(a['pose']!=b['pose'] for a,b in zip(inputs,inputs[1:]))
    result['inputGapMs']=stats([1000*(b['wake']-a['wake']) for a,b in zip(inputs,inputs[1:])])
    api=sum(v['end']-v['start'] for v in inputs)*1000
    wake=sum(v['woke']-v['wake'] for v in inputs)*1000
    lead=sum(v['start']-v['woke'] for v in inputs)*1000
    cpu=sum(v['cpu'] for v in inputs)
    result['budgetMs']=dict(api=api,mainThreadCPUInAPI=cpu,otherInsideAPI=api-cpu,wake=wake,lead=lead,
        scheduledGap=len(inputs)*11.793,otherAfterAPI=result['activeMs']-api-wake-lead-len(inputs)*11.793)
    result['visibleSize']=sorted({(v['w'],v['h'],v['format']) for v in gets.values()})
    return result,inputs
allresults={};series={};pairs={}
for key in ('A1','B1','B2','A2'):
    src=root/key
    if not (src/'motion.json').exists():continue
    launch=get(root/(key+'-launch.json'))['result']['process']['processIdentifier']
    assert get(src/'done.json')['pid']==launch==get(src/'started.json')['pid']
    assert get(src/'done.json')['status']=='complete'
    config=get(src/'config.json');rig=get(src/'rig.json')
    assert rig['legacy']==key.startswith('A')
    events=get(src/'motion.json')['events']
    allresults[key]=dict(config=config,rig=rig,pid=launch)
    for i,label in enumerate(['first','third']):
        obj,rows=info(events,i); series[key,label]=rows; allresults[key][label]=obj
        print(key,label,*[round(x,2) for x in [obj['activeMs'],obj['observedHz'],obj['intervalMs']['p95'],obj['longPercent'],obj['getMs']['mean'],obj['apiMs']['mean']]],obj['enabled'],obj['before']['first'],obj['after']['pending'])
for label in ['first','third']:
    pairs[label]=[]
    for i in ('1','2'):
        a,b='A'+i,'B'+i
        if not (b in allresults and a in allresults):continue
        ref,candidate=allresults[a][label],allresults[b][label]
        comp={k:sum(x[k]==y[k] for x,y in zip(series[a,label],series[b,label])) for k in ['delta','aim','pose','enabled']}
        comp['finalPose']=ref['after']['pose']==candidate['after']['pose']
        comp['states']={p:[k for k in ('balls','stick','paths','lines','pending','first','free','detail','visible','foreground','inWindow','playing','paused') if ref[p][k]!=candidate[p][k]] for p in ['before','after']}
        comp['timeSavedPercent']=100*(1-candidate['activeMs']/ref['activeMs'])
        comp['rateChangePercent']=100*(candidate['observedHz']/ref['observedHz']-1)
        pairs[label].append(comp)
print(pairs)
if len(allresults)==4:
    (Path(__file__).parent/'report.json').write_text(json.dumps(dict(runs=allresults,pairs=pairs),indent=2,ensure_ascii=False)+'\n')
