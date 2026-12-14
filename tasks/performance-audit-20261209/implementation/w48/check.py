"""Keep W47's strict full-frame and state gates. Distinguish wake, recovery and visual identity."""
from pathlib import Path
import sys,json,hashlib,subprocess
root=Path(sys.argv[1]).resolve()
base=Path(__file__).resolve().parent
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
def data(name):
    p=root/name
    d=read(p/'result/state.json')
    assert d['pid']==read(p/'launch.json')['result']['process']['processIdentifier']
    assert d['status']=='done' and not d['control'] and d['foreground'] and all(d['captures'].values())
    return d
def compare(candidate,reference,*pairs):
    return json.loads(subprocess.check_output([root/'compare',root,candidate,reference,*pairs]))
arm='wake'
d,b,c,n=map(data,(arm,'VB','VC','VN'))
names=('before','release','loupe')
assert set(d['captures'])==set([*names,'idle','changed','awake','hidden','restored'])
old=read(base.parent/'w47/display.json')
assert old['sha']==sha(root/'VC/result/state.json')
for tag in ['VC','VN']:
    row=read(base.parent/'w47/idle.json')['rows'][tag]
    for k,h in row['imageSHA256'].items():assert sha(root/tag/'result'/(k+'.png'))==h
for k in names:assert sha(root/'VB/result'/(k+'.png'))==read(base.parent/'w47/visual.json')['cases']['VB']['images'][k]
images=compare(arm,'VB',*names)
same=compare(arm,arm,'idle@changed','idle@awake','changed@awake','awake@hidden','awake@restored')
idle=compare(arm,'VN','changed','awake')
control=compare(arm,'VC','idle','awake')
out={k:v for k,v in d.items() if k not in ('steps','final','captures')}
out['images']={k:sha(root/arm/'result'/(k+'.png')) for k in d['captures']}
out['sha']=sha(root/arm/'result/state.json')
out['compare']={}
for k,group in [('VB',images),('same',same),('VN',idle),('VC',control)]:
    for p in group.values():
        assert (p['width'],p['height'])==(2360,1640)
    out['compare'][k]={name:{f:v[f] for f in ('changed','peak')} for name,v in group.items()}
checks=out['checks']={}
checks.update({k:d[k]==b[k]==c[k]==n[k] for k in ['mode','rotation','dimensions','visibleBalls']})
checks['sameChange']=d['rotation']!=d['newRotation']==n['newRotation']==c['newRotation']
checks['stableCamera']=d['idlePose']==d['changedPose']==d['awakePose']==n['idlePose']==c['idlePose']
checks['loupe']=d['hasSnapshot'] and d['counts']['loupe']['visible']>0 and not d['counts']['release']['visible']
checks['routing']=d['counts']['release']['filtered']>0 and d['counts']['loupe']['filtered']==0
checks['idleEnds']=not d['wasPlaying'] and d['pausedAgain'] and d['stillPaused']
checks['positive']=d['explicitFrames']>0 and same['idle@awake']['changed']>0
checks['automatic']=d['unassistedFrames']>0 and same['idle@changed']['changed']>0 and not same['changed@awake']['changed']
checks['oneWake']=d['unassistedFrames']==1
checks['hideAndShow']=d['hideFrames']==d['showFrames']==1 and same['awake@hidden']['changed']>0 and not same['awake@restored']['changed']
checks['quiet']=d['quietFrames']==d['restFrames']==0
checks['coalesced']=d['idleRequests']-d['initialRequests']==2
for k in names:
    checks[k+'State']=b['final'][k]==d['final'][k]
    checks[k+'RGBA']=images[k]['changed']==0
for k,v in idle.items(): checks[k+'RGBA']=v['changed']==0
out['failed']=[k for k,v in checks.items() if not v]
(base/'wake.json').write_text(json.dumps(out,indent=1)+'\n')
(root/'comparisons.json').write_text(json.dumps(dict(native=images,same=same,after=idle,control=control),indent=1)+'\n')
for k in ('failed','compare','unassistedFrames','explicitFrames','hideFrames','showFrames','quietFrames','restFrames','idleTimes','layers','direct','defaults','hits'):print(k,out[k])
assert not out['failed']
