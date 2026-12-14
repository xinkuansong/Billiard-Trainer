from pathlib import Path
import sys,json,hashlib,subprocess
root=Path(sys.argv[1]).resolve()
base=Path(__file__).resolve().parent
def read(f): return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
p=root/'edge'
d=read(p/'result/state.json')
assert d['pid']==read(p/'launch.json')['result']['process']['processIdentifier']
assert d['status']=='done' and not d['control'] and d['foreground'] and all(d['captures'].values())
assert set(d['captures'])=={'before','release','loupe','prePulse','noChange','highlight','expired'}
out={k:v for k,v in d.items() if k not in ('final','steps','events')}
out['sha']=sha(p/'result/state.json')
out['images']={k:sha(p/'result'/(k+'.png')) for k in d['captures']}
b=read(root/'VB/result/state.json')
checks=out['checks']={}
checks['input']=all(d[k]==b[k] for k in ['mode','rotation','dimensions','visibleBalls'])
checks['loupe']=d['hasSnapshot'] and d['counts']['loupe']['visible']>0 and not d['counts']['release']['visible']
checks['routing']=d['counts']['release']['filtered']>0 and d['counts']['loupe']['filtered']==0
checks['opaque']=all(all(d['opaque'+k]) for k in ('before','release','loupe'))
def pixels(ref,*pairs):
    data=json.loads(subprocess.check_output([root/'compare',root,'edge',ref,*pairs]))
    for v in data.values():
        assert v['width']==2360 and v['height']==1640
        if v['changed']>10:v.pop('examples')
    return data
out['compare']=pixels('VB','before','release','loupe')
for k,v in out['compare'].items():
    checks[k+'State']=d['final'][k]==b['final'][k]
    checks[k+'RGBA']=v['changed']==0
out['idle']=idle=pixels('edge','prePulse@noChange','noChange@highlight','noChange@expired')
events=d['events']
checks['camera']=all(e['pose']==b['final']['before']['camera'] for e in events)
out['events']=[{k:v for k,v in row.items() if k!='pose'} for row in events]
a,z,pending,on,off,end=events
assert [e['id'] for e in events]==['idle','untouched','pending','highlight','expired','quiet']
checks['initialQuiet']=not a['playing'] and not z['playing'] and z['frames']==a['frames']==0 and a['hidden'] and a['opacity']==0
checks['noChangeRGBA']=idle['prePulse@noChange']['changed']==0
checks['pending']=pending['ms']<500 and pending['hidden'] and pending['opacity']==0 and pending['frames']>0
checks['highlight']=500<=on['ms']<3500 and not on['hidden'] and on['opacity']==1 and idle['noChange@highlight']['changed']>0 and on['frames']>pending['frames']
checks['expired']=off['ms']>3500 and off['hidden'] and off['opacity']==0 and off['frames']>on['frames']
checks['expiredRGBA']=idle['noChange@expired']['changed']==0
checks['oneSignal']=end['requests']-z['requests']==1
checks['quiet']=off['frames']==end['frames'] and not off['playing'] and not end['playing']
out['failed']=[k for k,v in checks.items() if not v]
(base/'edge.json').write_text(json.dumps(out,indent=1)+'\n')
for k in ('pid','failed','opacityAdjustments','opaquebefore','opaquerelease','opaqueloupe','events'):print(k,out[k])
for k,v in {**out['compare'],**idle}.items():print(k,v['changed'],v['peak'])
assert not out['failed']
