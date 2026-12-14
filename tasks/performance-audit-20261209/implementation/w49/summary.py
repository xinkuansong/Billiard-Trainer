"""Summarise frozen samples without counting a zero presentation timestamp as an event."""
from pathlib import Path
import hashlib,json,sys,statistics
home=Path(sys.argv[1]).resolve()
run=Path((home/'run.txt').read_text().strip())
ev=run/'evidence'
base=Path(__file__).resolve().parent
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
folders=dict(A=home,B=home,C=home/'short',D=home/'early')
groups=dict(A='results',B='results',C='short',D='early')
doc={'run':run.name,'buildDrift':read(ev/'source-diff.json'),'device':(home/'device.txt').read_text().splitlines(),
     'args':sha(ev/'args.json'),'cases':{}}
def report(data):
    nums=[x for x in data if x is not None]
    return {'rows':[round(x,5) if x is not None else None for x in data],
            'n':len(nums),'median':round(statistics.median(nums),6) if nums else None,'sum':round(sum(nums),5)}
for tag,folder in folders.items():
    check=read(base/(groups[tag]+'.json'))
    runInfo=check[tag]
    assert runInfo['sha']==sha(folder/tag/'state.json')
    rows=runInfo['rows']
    intervals={}
    intervals['wakeAndFirst']=report([r['beginMs']+r['firstMoveMs'] for r in rows])
    intervals['allCallbacks']=report([r['beginMs']+r['firstMoveMs']+r['laterTotalMs'] for r in rows])
    intervals['betweenRequests']=report([r['secondMs']-r['f1Ms'] for r in rows])
    intervals['firstRequestToPositive']=report([r['f1PresentMs']-r['f1Ms'] if r['f1PresentMs'] else None for r in rows])
    intervals['bothTransitions']=report([r.get('totalGateMs',r['wakeMs'])+r['sleepMs'] for r in rows])
    for k in ('beginMs','firstMoveMs','laterTotalMs','sleepMs','f1Ms','secondMs','f1PresentMs','secondPresentMs'):
        intervals[k]=report([r[k] for r in rows])
    if tag=='D':intervals['nextRequestInput']=[r['secondInputIndex'] for r in rows]
    if tag!='A':
        for k,v in intervals.items():
            if type(v)!=dict:continue
            deltas=[y-x for x,y in zip(doc['cases']['A']['metrics'][k]['rows'],v['rows']) if x is not None and y is not None]
            v['fasterThanA']=sum(x<0 for x in deltas)
            v['pairedMedianDelta']=round(statistics.median(deltas),6) if deltas else None
    meta=read(folder/'summary.json')
    doc['cases'][tag]=dict(pid=runInfo['info']['pid'],executable=meta['digest'],state=runInfo['sha'],
         delta=sha(folder/'delta.json'),failed=check['failed'],metrics=intervals)
    print(tag,runInfo['info']['pid'],check['failed'],{k:[v['median'],v.get('fasterThanA')] for k,v in intervals.items() if type(v)==dict})
(base/'summary.json').write_text(json.dumps(doc,indent=1,ensure_ascii=False)+'\n')
