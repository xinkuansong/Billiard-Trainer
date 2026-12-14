"""Compare the new two-arm observation, keeping heterogeneous native input and failed checks explicit."""
import sys,json,hashlib
from pathlib import Path
here=Path(__file__).resolve().parent
base=Path(sys.argv[1])
reg=json.loads((base.parent/'run.json').read_bytes())
assert reg['id']==base.parent.name
def data(path):
    raw=path.read_bytes()
    assert reg['evidence_sha256'][str(path.relative_to(base))]==hashlib.sha256(raw).hexdigest()
    return raw
def read(path):return json.loads(path.read_bytes())
a,b=[read(here/k/'metrics.json')for k in ['control','isolated']]
candidate=base/'isolated/evidence'
terms=[]
for ev,s in [(base,a),(candidate,b)]:
    assert s['run']==reg['id'] and s['motion']==hashlib.sha256(data(ev/'T1/motion.json')).hexdigest()
    assert s['system'] is not None
    assert data(ev/'before.txt')==data(ev/'after.txt')
    rec=json.loads(data(ev/'summary.json'))
    assert [rec[k]for k in ['passedTests','failedTests','skippedTests']]==[1,0,0]
    terms.append([(r['pan'],r['delta'],r['aim'],r['pose'])for r in json.loads(data(ev/'T1/motion.json'))['events']if r['k']=='input'])
for k in ['CuePhys.uuid','CuePhysUITests-Runner.uuid','identity0.json','gesture.swift','probe.patch','LampMotion.swift']:
    assert data(base/k)==data(candidate/k)
assert json.loads(data(base/'args.json'))+['-w45Hidden']==json.loads(data(candidate/'args.json'))
assert json.loads(data(base/'T1/rig.json'))==json.loads(data(candidate/'T1/rig.json'))
for ev,s in [(base,a),(candidate,b)]:
    assert json.loads(data(ev/'T1/probe45.json'))==dict(isolated=ev==candidate)
    w=s['loupe']
    assert w['writes']==w['off']>0 and w['published']==(0 if ev==candidate else w['writes'])
    assert w['hudEvaluations']>0 and w['sampledPages']>0
    assert not any(w[k]for k in ['statesEnabled','observers','visible','enabled','projections','placements','canvas','callbacks'])
    rows=json.loads(data(ev/'T1/motion.json'))['events']
    assert all(r['stored'] for r in rows if r['k']=='write45')
    assert all(r['daily'] and r['view3D'] and r['configured'] and not r['enabled'] for r in rows if r['k']=='state45' and r['where']=='page')
def diff(a,b,ignore=()):
    return {k:[a.get(k),b.get(k)]for k in sorted(a.keys()|b.keys())if k not in ignore and a.get(k)!=b.get(k)}
def info(s):
    sys=s['system']
    return dict(pid=s['pid'],duration=s['release'],inputs=s['input'],activeDraws=s['activeRequests'],allDraws=s['allDraws'],
        writes=s['loupe']['writes'],changed=s['loupe']['changed'],notified=s['loupe']['published'],visible=s['loupe']['visible'],
        early=read(here/s['arm']/'early90.json'),
        page=s['ui'].get('page',0),updateUIView=s['mainSpans']['updateUIView']['n'],publish=s['ui'].get('publish',0),
        roots=sys['roots'],rootRate=sys['rootRate'],sleeping=sys['sleepingRoots'],queueMs=sys['all']['queueMs'],queuePct=sys['queuePct'],
        running=sys['all']['states']['Running'],runningPct=sys['runningPct'],blocked=sys['all']['states'].get('Blocked',0),
        gaps=s['firstGaps'][:2],request=[r['issue'] for r in s['firstFrames'][:3]],reqFromSample=s['firstSampleToRequest'],
        eyes=[r['eye'] for r in s['firstFrames'][:3]],latest=[r['commitAtSample']for r in s['firstFrames'][:3]],
        shown=[r['on']for r in s['firstFrames'][:3]],cpuStart=[r['states'].get('Running',0)for r in sys['early'][:2]],
        queueStart=[r['queueMs']for r in sys['early'][:2]],firstWait=s['firstSolve']['wait'],wait=s['wait'],
        waitOverlap=sys['solveOverlapMs'],lag=s['touchToCallback'],p95=s['requestGaps']['p95'],peak=s['requestGaps']['maximum'],
        pose=s['exactPose'],poseDiff=s['poseDiff'])
aa,bb=info(a),info(b)
out=dict(run=reg['id'],control=aa,isolated=bb,hiddenOnly=True,configDiff=diff(a['config'],b['config']),
    beforeDiff=diff(a['before'],b['before'],['t','mem']),afterDiff=diff(a['after'],b['after'],['t','mem']),
    inputMatch=terms[0]==terms[1],lastMatch=terms[0][-1][2:]==terms[1][-1][2:])
(here/'pair.json').write_text(json.dumps(out,indent=2)+'\n')
for k in aa:
    if k!="early":print(k,aa[k],bb[k])
for k in ['configDiff','beforeDiff','afterDiff','inputMatch','lastMatch']:print(k,out[k])
assert not out['beforeDiff'] and not out['afterDiff'] and out['inputMatch'] and aa['pose']==bb['pose']=='PASS'
