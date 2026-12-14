"""Compare the exact state and every pixel. Missing checkpoints and differences remain failures."""
from pathlib import Path
import sys,json,hashlib,subprocess
here=Path(__file__).resolve().parent
b=Path(sys.argv[1])
ev=Path((b/'run.txt').read_text().strip())/'evidence'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
fixed=read(ev/'fixed.json')
assert sha(ev/'replay-on-w47.patch')==fixed['patch']==sha(here/'replay-on-w47.patch')
assert sha(ev/'candidate.patch')==fixed['clean']==sha(here/'candidate.patch')
assert fixed['ids']==[3,7,12,13,73,79]
results=dict(checks={},runs={},package=read(ev/'app.json'),fixed=sha(ev/'fixed.json'),ids=fixed['ids'])
def check(name,flag):results['checks'][name]=bool(flag)
data={}
for arm in ('native','linked'):
    folder=ev/arm
    state=data[arm]=read(folder/'state.json')
    assert state['pid']==read(folder/'launch.json')['result']['process']['processIdentifier']
    assert state['status']=='fixed' and state['routeD']==state['direct']==(arm=='linked') and state['native']!=state['direct']
    x=state['steps']; f=state['checkpoints']; before=f['before']; end=f['idle']
    check(arm+'.target',state['msaa']and not state['closeup']and state['rate']==60)
    check(arm+'.inputs',state['accepted']==fixed['bits'] and len(x)==6 and [s['direction']for s in x]==fixed['expected'])
    check(arm+'.order',len(state['boards61'])>=6 and all(z==['_1','_8','_2','_9'] for z in state['boards61']))
    check(arm+'.start',not before['busy'] and not before['table'] and 'strikeDisabled' in before and 'clothObservation'in before)
    check(arm+'.active',all(s['table'] and s['busy'] and not s['statusBusy'] and s.get('strikeDisabled') is True and s.get('clothObservation') is False for s in [f['pressed'],*x]))
    check(arm+'.solved',all(not s['computing'] and s.get('current') and s.get('complete') and s['first']and s['free'] for s in x))
    check(arm+'.release',not end['busy'] and not end['table'] and end.get('current')and end.get('complete')and end['direction']==x[-1]['direction'] and state['rest'] and f['release']==end)
    flips=['move-'+str(i+1)for i,s in enumerate(x) if s['cuePocketed']!=([before]+x)[i]['cuePocketed']]
    check(arm+'.changed','move-5' in flips and all(k in f for k in flips))
    check(arm+'.scope',bool(state['filtered'])==(arm=='linked'))
    check(arm+'.captures',set(f)=={'cold','before','pressed','move-1','move-6','release','idle',*flips})
    results['runs'][arm]=dict(sha=sha(folder/'state.json'),pid=state['pid'],pages=state['pages'],flips=flips,solves=len(state['boards61']),
        filtered=len(state['filtered']),forwarded=len(state['forwarded']),environment=state['environment'],
        images={k:sha(folder/'result'/(k+'.png'))for k in f})
l,r=data['native'],data['linked']
left=read(ev/'native/args.json')
right=read(ev/'linked/args.json')
check('arguments',right.count('-daily.directRenderingTrial')==1 and [v for v in right if v!='-daily.directRenderingTrial']==left)
check('settings',all(l[k]==r[k]for k in ['rate','bounds','scale','msaa','closeup','rotation','positions61']))
check('identicalFields',l['steps']==r['steps'] and l['checkpoints']==r['checkpoints'])
check('changedForwarding',r['pages']<l['pages'] and len(r['forwarded'])<len(l['forwarded']))
def diff(x,y):return sorted(k for k in x.keys()|y.keys() if k not in x or k not in y or x[k]!=y[k])
results['stepDifferences']={str(i):diff(x,y) for i,x,y in zip(fixed['ids'],l['steps'],r['steps'])if x!=y}
names=sorted(l['checkpoints'].keys() & r['checkpoints'].keys())
results['checkpointDifferences']={k:diff(l['checkpoints'][k],r['checkpoints'][k])for k in names if l['checkpoints'][k]!=r['checkpoints'][k]}
assert names
swift=(here.parent.parent/'w47/pixels.swift').read_text()
first=swift.index('let idle =');last=swift.index('    let a=Pixels')
swift=swift[:first]+'for name in '+json.dumps(names)+' {\n    let source=name\n'+swift[last:]
(b/'pixels.swift').write_text(swift)
out=subprocess.check_output(['xcrun','swift',str(b/'pixels.swift'),str(ev),'linked','native'])
pixels=json.loads(out)
results['pixels']=pixels
for name,v in pixels.items():
    check('pixels.'+name,v['changed']==0 and v['peak']==0 and v['centerColors']>1 and v['w']==2360 and v['h']==1640)
check('sameCaptureNames',set(pixels)==set(l['checkpoints'])==set(r['checkpoints']))
results['failed']=[name for name,ok in results['checks'].items()if not ok]
(here/'results.json').write_text(json.dumps(results,indent=1,ensure_ascii=False)+'\n')
for name,v in results['runs'].items():
    print(name, *(v[k] for k in ['pid','pages','filtered','forwarded','flips','solves']))
print('step and checkpoint differences',results['stepDifferences'],results['checkpointDifferences'])
print('pixels', {k:(v['changed'],v['peak'])for k,v in pixels.items()})
print('failed',results['failed'])
if results['failed']:sys.exit(1)
