"""Keep a failed idle refresh independent of the new fixed-frame comparison."""
from pathlib import Path
import json,sys,hashlib
home=Path(sys.argv[1]);base=Path(__file__).resolve().parent
read=lambda f:json.loads(f.read_bytes())
f=home/'VC/result/state.json'
d=read(f)
b=read(home/'VB/result/state.json')
assert d['pid']==read(home/'VC/launch.json')['result']['process']['processIdentifier']
assert not d['control'] and d['status']=='done' and d['foreground'] and all(d['captures'].values())
assert set(d['captures'])==set(['before','release','loupe','idle','changed','awake'])
assert d['counts']['release']['filtered']>0 and d['counts']['loupe']['filtered']==0
pair=read(base/'pixels-BC-fixed.json')
idle=read(base/'pixels-idle.json')
out={k:d[k] for k in ('pid','foreground','hasSnapshot','wasPlaying','pausedAgain','rotation','newRotation','unassistedFrames','explicitFrames','counts')}
out['sha']=hashlib.sha256(f.read_bytes()).hexdigest()
out['images']={k:hashlib.sha256((f.parent/(k+'.png')).read_bytes()).hexdigest() for k in d['captures']}
out['checks']={
    'matchingBoard': d['visibleBalls']==b['visibleBalls'] and d['rotation']==b['rotation'] and d['dimensions']==b['dimensions'] and d['mode']==b['mode'],
    'loupe': d['hasSnapshot'] and d['counts']['loupe']['visible']>0,
    'changedOrientation':d['rotation']!=d['newRotation'],
    'stableCamera': d['idlePose']==d['changedPose']==d['awakePose'],
    'idleEnds': not d['wasPlaying'] and d['pausedAgain'],
    'positive':d['explicitFrames']>0 and idle['awake']['changed']>0,
    'automatic':d['unassistedFrames']>0 and idle['changed']['changed']>0
}
for key in ('before','release','loupe'):
    out['checks'][key+'State']=b['final'][key]==d['final'][key]
    out['checks'][key+'RGBA']=pair[key]['changed']==0 and pair[key]['total']==3870400 and pair[key]['centerColors']>1
out['failed']=[k for k,v in out['checks'].items() if not v]
(base/'display.json').write_text(json.dumps(out,indent=1)+'\n')
print('failed',out['failed'],'frames',d['unassistedFrames'],d['explicitFrames'])
print('pixel differences',{k:v['changed'] for k,v in {**pair,**idle}.items()})
assert not out['failed']
