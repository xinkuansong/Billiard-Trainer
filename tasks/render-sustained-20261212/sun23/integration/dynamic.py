"""Export just the eight W66 inputs. Overlay the single-bit R23 decision on the R21 geometry audit."""
from pathlib import Path
import json,sys,hashlib
import numpy as np
here=Path(__file__).resolve().parent
loc=here.parents[1]/'clear21/integration/locate06'
sys.path.insert(0,str(loc))
from gates import read,root,matrix,digest,evaluate,shadow,unit,norm,r
path=Path('output/performance-daily-wave66-20261214/device/shot')
def mask(p,balls):
    top=balls[:,2]+r
    bound=r+top/(2.2-top)*(norm(balls[:,:2])+3.0931346330254206)
    dist=norm(balls[:,:2]-p[[0,2]])
    keep=dist<=bound
    if keep.any() and p[1]<np.float32(.8):
        radius=.028576001524925232;q0=.2533283829689026
        gap=3-.8-balls[:,2]-radius-q0
        keep|=dist<=radius+(.8+balls[:,2]-p[1]+radius)/gap*(norm(balls[:,:2])+2.484830617904663+q0+radius)
    return keep
def main():
    expected={'block.json':'52ce36245788dd80284e5e0cd06d247cd0b85cac3b8fb7b7399f6196fb3110e3',
              'state.json':'7956f4a835972a9a35be54dd86c1003430606b5fe84aeb4d0b3715cd55c40a85'}
    for k,h in expected.items():assert digest((path/k).read_bytes())==h
    s=read(path/'state.json')
    ref=read(root/'third/images/frozen.json')
    assert s['cameraFOV']==ref['fov'] and s['keys65']==ref['keys'] and s['size']==ref['size']==[1640,2360]
    f=1180/np.tan(np.deg2rad(s['cameraFOV']/2))
    m=matrix(ref['eye']);o=m[:3,3]
    events=read(path/'block.json')['events']
    w,d,g=[sorted([e for e in events if e['event']==k],key=lambda e:e['start']) for k in ('will','did','get')]
    shown={e['id']:e['time'] for e in events if e['event']=='shown'}
    result=dict(source=expected,keys=ref['keys'],fov=ref['fov'],size=s['size'],frames=[])
    sites=[(444,1320),(1201,1084),(1589,1239)]
    probes={str(k):[] for k in sites}
    for i in range(57,65):
        e=w[i];assert e['p']==ref['eye']==d[i]['p'] and e['thread']==d[i]['thread']==g[i]['thread']
        assert not e['hidden'] and len(e['poses'])==18 and g[i]['id']==i+1
        assert e['start']<=g[i]['start']<w[i+1]['start'] and shown[i+1]>g[i]['end']
        c=np.array([matrix(j)[:3,3] for j in e['poses'][:16]])
        assert np.all(abs(c[:,1]-.828575)<1e-6)
        balls=np.column_stack((c[:,[0,2]],np.maximum(np.float32(r),c[:,1]-np.float32(.8)),np.full(16,np.float32(.85))))
        names=ref['keys']+['cueStick.rootNode','cueStickModel']
        pixels={}
        for key,xyz in zip(ref['keys'],c):
            X,Y,Z=m[:3,:3].T@(xyz-o)
            u,v=820-f*X/Z,1180+f*Y/Z
            if Z<0 and 4<u<1636 and 4<v<2356:pixels[key]=[u,v]
        result['frames'].append(dict(id=i,getID=i+1,shown=shown[i+1],camera=e['p'],bits=dict(zip(names,e['poses'],strict=True)),
                                     pixels=pixels,values=balls.tolist(),phase='roll'))
        for x,y in sites:
            states=set()
            for dx,dy in [(i,j) for i in (-.5,0,.5) for j in (-.5,0,.5)]:
                ray=m[:3,:3]@np.array([x+.5+dx-820,1180-y-.5-dy,-f])
                for height in [.799999,.8,.800001]:
                    p=o+ray*(height-o[1])/ray[1]
                    branch,_,gap=evaluate(p,balls)
                    ids=[k for k,v in zip(ref['keys'],mask(p,balls)) if v]
                    mode='single' if branch=='fallback' and len(ids)==1 else branch
                    states.add(mode)
                    if dx==dy==0 and height==.8:
                        clearance=np.min(norm(np.cross(unit(ray),c-o)))-r
                        assert clearance>.003
                        row=dict(i=i,candidates=ids,path=mode,filterMM=shadow(p,balls,8)*1000,
                                coneMM=gap*1000,clearanceMM=clearance*1000)
            row['subpixelPaths']=sorted(states)
            probes[str((x,y))].append(row)
    assert [v['path'] for v in probes['(444, 1320)']]==['64']+['single']*5+['64','8']
    assert all(v['path']=='single' for v in probes['(1589, 1239)'])
    assert all(v['path']=='fallback' for v in probes['(1201, 1084)'][1:5])
    assert all(v['filterMM']>=0 for rs in probes.values() for v in rs if v['path'] in ('64','8'))
    result['probes']=probes
    (here/'motion.json').write_text(json.dumps(result,indent=1,allow_nan=False)+'\n')
    for k,v in probes.items():print(k,[(l['i'],l['candidates'],l['path'],round(l['filterMM'],1),l['subpixelPaths']) for l in v])
if __name__=='__main__':main()
