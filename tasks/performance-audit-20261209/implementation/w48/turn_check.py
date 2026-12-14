"""Only compare the newly aligned, previously failing idle frames to the frozen native reference."""
from pathlib import Path
import sys,json,hashlib,subprocess
root=Path(sys.argv[1]).resolve()
base=Path(__file__).resolve().parent
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
p=root/'turnImages'
d=read(p/'result/state.json')
assert d['pid']==read(p/'launch.json')['result']['process']['processIdentifier']
assert d['status']=='done' and d['foreground'] and not d['control']
assert all(d['captures'].values()) and set(d['captures'])=={'turnidle','turnchanged','turnawake'}
b=read(root/'VN/result/state.json')
frozen=read(base.parent/'w47/idle.json')['rows']['VN']
for k,h in frozen['imageSHA256'].items():assert sha(root/'VN/result'/(k+'.png'))==h
out={k:v for k,v in d.items() if k not in ('final','steps','counts')}
out['sha']=sha(p/'result/state.json')
out['images']={k:sha(p/'result'/(k+'.png')) for k in d['captures']}
checks=out['checks']={}
checks['inputs']=all(d[k]==b[k] for k in ['mode','rotation','dimensions','visibleBalls','newRotation'])
checks['camera']=d['idlePose']==d['changedPose']==d['awakePose']==b['idlePose']
checks['opaque']=all(d['opacity'])
checks['frame']=not d['wasPlaying'] and d['unassistedFrames']==1 and d['explicitFrames']>0 and d['pausedAgain']
for ref,names in [('VN',['idle@turnidle','changed@turnchanged','awake@turnawake']),('turnImages',['turnidle@turnchanged','turnchanged@turnawake'])]:
    result=json.loads(subprocess.check_output([root/'compare',root,'turnImages',ref,*names]))
    for k,v in result.items():
        assert v['width']==2360 and v['height']==1640
        checks[k]=(v['changed']>0 if k=='turnidle@turnchanged' else v['changed']==0)
        if v['changed']>20:v.pop('examples')
        print(k,v['changed'],v['peak'])
    out[ref]=result
out['failed']=[k for k,v in checks.items() if not v]
(base/'turn.json').write_text(json.dumps(out,indent=1)+'\n')
print('pid',d['pid'],'auto',d['unassistedFrames'],'explicit',d['explicitFrames'],'failed',out['failed'])
assert not out['failed']
