"""Compare fixed replay outputs only. No time-based performance assertion is made here."""
import sys,json,hashlib,subprocess
from pathlib import Path
here=Path(__file__).resolve().parent
a,b=map(Path,sys.argv[1:3])
ev=Path((b/'run.txt').read_text().strip())/'evidence'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
fixed=read(ev/'fixed.json')
assert sha(ev/'replay-on-w47.patch')==fixed['patch']==sha(here/'replay-on-w47.patch')
assert sha(a/'core/gesture/direct.json')==fixed['w54']
inputs=[z for z in read(a/'core/gesture/direct.json')['events']if z['type']=='aim']
results={'checks':{},'runs':{},'package':read(ev/'app.json'),'patch':fixed['patch']}
def check(name,flag):
    results['checks'][name]=bool(flag)
data={}
for arm in ('W52C','D'):
    folder=ev/arm
    state=data[arm]=read(folder/'state.json')
    assert state['pid']==read(folder/'launch.json')['result']['process']['processIdentifier']
    assert state['status']=='fixed' and state['routeD']==(arm=='D')
    x=state['steps']; f=state['checkpoints']; before=f['before']; end=f['idle']
    check(arm+'.target',state['direct']and state['msaa']and not state['closeup']and state['rate']==60)
    check(arm+'.inputs',state['accepted']==fixed['bits'] and len(x)==len(inputs)==79)
    check(arm+'.start',not before['busy'] and not before['table'] and 'strikeDisabled' in before and 'clothObservation'in before)
    check(arm+'.active',all(s['table'] and s['busy'] and not s['statusBusy'] and s.get('strikeDisabled') is True and s.get('clothObservation') is False for s in [f['pressed'],*x]))
    check(arm+'.solved',all(not s['computing'] and s.get('current') and s.get('complete') and s['first']and s['free'] for s in x))
    check(arm+'.release',not end['busy'] and not end['table'] and end.get('current')and end.get('complete')and end['direction']==x[-1]['direction'] and state['rest'] and f['release']==end)
    flips=['move-'+str(i+1)for i,s in enumerate(x) if s['cuePocketed']!=([before]+x)[i]['cuePocketed']]
    check(arm+'.changed',len(flips)>0 and all(k in f for k in flips))
    chosen=state['filtered'] if arm=='D' else state['forwarded']
    check(arm+'.routed',6 in chosen and (arm=='D' or not state['filtered']))
    check(arm+'.captures',set(f)=={'before','pressed','move-1','move-79','release','idle',*flips})
    results['runs'][arm]=dict(sha=sha(folder/'state.json'),pid=state['pid'],pages=state['pages'],flips=flips,
        filtered=state['filtered'],forwarded=state['forwarded'],exactRecordedAims=sum(s['direction']==u['aim'] for s,u in zip(x,inputs)),
        exactRecordedCameras=sum(s['worldPose']==u['pose']for s,u in zip(x,inputs)),environment=state['environment'])
l,r=data['W52C'],data['D']
check('arguments',read(ev/'W52C/args.json')+['-w55UseD']==read(ev/'D/args.json'))
check('settings',all(l[k]==r[k]for k in ['rate','bounds','scale','msaa','direct','closeup','rotation']))
check('identicalFields',l['steps']==r['steps'] and l['checkpoints']==r['checkpoints'])
check('changedForwarding',r['pages']<l['pages'] and [i for i in l['forwarded'] if i in (5,6,7,8)]==r['filtered'])
results['stepDifferences']={str(i):sorted(k for k in x.keys()|y.keys() if x.get(k)!=y.get(k)) for i,(x,y) in enumerate(zip(l['steps'],r['steps']),1) if x!=y}
names=sorted(l['checkpoints'].keys() & r['checkpoints'].keys())
assert names
swift=(here.parent/'w47/pixels.swift').read_text()
first=swift.index('let idle =');last=swift.index('    let a=Pixels')
swift=swift[:first]+'for name in '+json.dumps(names)+' {\n    let source=name\n'+swift[last:]
(b/'pixels.swift').write_text(swift)
out=subprocess.check_output(['xcrun','swift',str(b/'pixels.swift'),str(ev),'D','W52C'])
pixels=json.loads(out)
results['pixels']=pixels
for name,v in pixels.items():
    check('pixels.'+name,v['changed']==0 and v['peak']==0 and v['centerColors']>1 and v['w']==2360 and v['h']==1640)
check('sameCaptureNames',set(pixels)==set(l['checkpoints'])==set(r['checkpoints']))
results['failed']=[name for name,ok in results['checks'].items()if not ok]
(here/'results.json').write_text(json.dumps(results,indent=1,ensure_ascii=False)+'\n')
print(results['runs'],results['failed'])
if results['failed']:sys.exit(1)
