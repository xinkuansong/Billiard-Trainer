"""Read receipt times for the two isolated camera segments, without extrapolating hardware utilization."""
import json, statistics as st, math, sys
from pathlib import Path
import hashlib
if not __debug__:raise RuntimeError('assertions required')
root=Path(sys.argv[1]).resolve()
hashes=json.loads((root.parent/'run.json').read_text())['evidence_sha256']
for f,h in hashes.items():
    if f.endswith(('.json','.png','.swift','.py')):
        assert hashlib.sha256((root/f).read_bytes()).hexdigest()==h,f
payload=json.loads((root/'payload.json').read_bytes())
trial=json.loads(Path(__file__).resolve().parents[1].joinpath('device.json').read_text())
assert trial['third']['shader']['data']==payload['blob']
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
    ready=hits('ready')
    assert [v['i'] for v in inputs]==[v['i'] for v in ready]
    waits=[(v['t']-v['due'])*1000 for v in ready]
    moved=sorted((v for v in events if v['k']=='will' and inside(v['t'])),key=lambda v:v['t'])
    changes=[y['t'] for x,y in zip(moved,moved[1:]) if x['pose']!=y['pose']]
    motion=[1000*(y-x) for x,y in zip(changes,changes[1:])]
    result.update(queueDelayMs=stats(waits),totalDelayMs=sum(waits),poseGapMs=stats(motion),
        long50=sum(t>50.5 for t in intervals),getIDs=len(gets),sumCPU=sum(x['cpu'] for x in inputs),
        queueOver25=sum(x>25 for x in waits),lastToReleaseMs=1000*(end-inputs[-1]['end']))
    # Separate the initial wake-up from steady motion as a secondary check.
    result['longAtMs']=[round(1000*(a-start),3) for a,b in zip(stamps,stamps[1:]) if b-a>.025]
    steady=[t for t in stamps if t-start>=.25]
    result['after250ms']=dict(hz=(len(steady)-1)/(steady[-1]-steady[0]),
        count=len(steady)-1,long=sum(b-a>.025 for a,b in zip(steady,steady[1:])))
    result['cameraRate']=1000*len(changes)/result['activeMs']
    result['frameByGap']={str(n):sum(round(t*60/1000)==n for t in intervals) for n in sorted({round(t*60/1000) for t in intervals})}
    return result,inputs
allresults={};series={};pairs={}
for key in ('A1','B1','B2','A2'):
    src=root/key
    if not (src/'motion.json').exists():continue
    launch=get(root/(key+'-launch.json'))['result']['process']['processIdentifier']
    assert get(src/'done.json')['pid']==launch==get(src/'started.json')['pid']
    assert get(src/'done.json')['status']=='complete'
    config=get(src/'config.json');rig=get(src/'rig.json')
    assert rig['baseline']==key.startswith('A')
    lights=rig['lights']
    assert len(lights)==2 and all(y['type']=='area' and y['intensity']>0 and not y['shadow'] for y in lights)
    shader=get(src/'shader.json')
    assert all(shader[k]==trial['third']['shader'][k] for k in ('A','B','data'))
    assert config['aa']==2 and config['app']==0 and not config['power']
    events=get(src/'motion.json')['events']
    ids=[e['j'] for e in events if e['k']=='get']
    confirmed=[e['j'] for e in events if e['k']=='on' and e['t']>0]
    assert len(set(ids))==len(ids)
    allresults[key]=dict(config=config,rig=rig,pid=launch,receipts=len(confirmed),
        draws=len(ids),missingIDs=sorted(set(ids)-set(confirmed)),shader=shader)
    for i,label in enumerate(['first','third']):
        obj,rows=info(events,i); series[key,label]=rows; allresults[key][label]=obj
        assert obj['visibleSize']==[(2360,1640,81)] and obj['enabled']==72
        for when in ('before','after'):
            x=obj[when]
            assert x['candidate']==key.startswith('B') and x['first']==(i==0)
            assert x['shaderOK'] and set(x['surfaces'])=={shader[key[0]]}
            assert x['foreground'] and x['visible'] and x['inWindow'] and x['thermal']<2
            path=x.pop('pathXYZ')
            x['pathDigest']=hashlib.sha256(json.dumps(path).encode()).hexdigest()
        print(key,label,*[round(x,2) for x in [obj['activeMs'],obj['observedHz'],obj['intervalMs']['p95'],obj['longPercent'],obj['getMs']['mean'],obj['apiMs']['mean']]],obj['enabled'],obj['before']['first'],obj['after']['pending'])
for label in ['first','third']:
    pairs[label]=[]
    for i in ('1','2'):
        a,b='A'+i,'B'+i
        if not (b in allresults and a in allresults):continue
        ref,candidate=allresults[a][label],allresults[b][label]
        comp={k:sum(x[k]==y[k] for x,y in zip(series[a,label],series[b,label])) for k in ['delta','aim','pose','enabled']}
        comp['finalPose']=ref['after']['pose']==candidate['after']['pose']
        comp['states']={p:[k for k in ('balls','stick','paths','pathDigest','lines','hdr','exposure','pending','first','free','detail','visible','foreground','inWindow','playing','paused') if ref[p][k]!=candidate[p][k]] for p in ['before','after']}
        comp['timeSavedPercent']=100*(1-candidate['activeMs']/ref['activeMs'])
        comp['rateChangePercent']=100*(candidate['observedHz']/ref['observedHz']-1)
        pairs[label].append(comp)
        for field in ['queueDelayMs','poseGapMs','getToScreenMs','inputGapMs','apiMs','intervalMs','getMs']:
            comp[field+'MeanSaved']=ref[field]['mean']-candidate[field]['mean']
        comp['longChangePP']=candidate['longPercent']-ref['longPercent']
print(pairs)
if len(allresults)==4:
    (Path(__file__).parent/'report.json').write_text(json.dumps(dict(runs=allresults,pairs=pairs),indent=2,ensure_ascii=False)+'\n')
