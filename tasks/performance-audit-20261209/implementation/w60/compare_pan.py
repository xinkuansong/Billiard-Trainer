"""Compare just the fresh native pan with W59's existing original. Never equate different angle streams."""
from callbacks import old,prior,read,sha,ms,stats,h
from gesture import evaluate
from pathlib import Path
import sys,json
d=Path(sys.argv[1]).resolve()
m=d.name
r=read(d/'state.json')
ref=read(old/'gesture.json')['baseline']
assert ref['sha']==sha(prior/'baseline/state.json')
a=evaluate(d)
a['wake']=r['wake60']
a['sameStartState']=r['before']==read(prior/'baseline/state.json')['before']
a['sameAngleSequence']=[z['aim']for z in a['inputs']]==[z['aim']for z in ref['inputs']]
a['sameFinalDirection']=r['after']['aim']==read(prior/'baseline/state.json')['after']['aim']
a['singlePairing']=len(a['inputs'])+1==a['pans']
a['callback1']=a['inputs'][0]['panToAccepted']
a['firstWakeAfterPan']=ms(r['wake60'][-1]['t'],r['events'][0]['t'])
a['firstRenderAfterPan']=ms(next(e for e in r['frames']if e['event']=='will')['time'],r['events'][0]['t'])
(h/(m+'-gesture.json')).write_text(json.dumps(a,indent=1)+'\n')
print({k:a[k]for k in ['wake','firstRenderAfterPan','firstWakeAfterPan','callback1','accepted','lastKept','rest','firstPerson','released','solved','sameStartState','sameAngleSequence','sameFinalDirection']})
if (d/'timing/pipeline.json').exists():
    body=(old/'delivery.py').read_text().replace("for mode in ('baseline','cached'):","for mode in ("+repr(m)+",):")
    sys.argv[1]=str(d.parent)
    env=dict(__file__=str(old/'delivery.py'))
    exec(compile(body,str(old/'delivery.py'),'exec'),env)
    result=env['out'][m]
    result['firstFrames']=env['rows'][:5]
    (h/(m+'-display.json')).write_text(json.dumps(result,indent=1)+'\n')
