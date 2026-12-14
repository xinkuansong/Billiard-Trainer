"""Offline W65 reference, one selection rule and a planar proxy. Run from repo root with -B."""
import hashlib
import json
from pathlib import Path
import struct
import sys

import numpy as np

if not __debug__:
    raise RuntimeError('assertions required')
here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / 'adaptive'))
from kernel11 import cone

raw = Path('output/performance-daily-wave65-20261214/rack/device')
proof = Path('tasks/performance-audit-20261209/implementation')
build = Path('output/local-test-runs/f353e752573c46a2ab07f7353a5155d9/evidence')
surface = Path('output/local-test-runs/2d8c258a1b5f4254a69884a1d8257059/evidence/W30-W.surface')
read = lambda f: json.loads(f.read_bytes())
sha = lambda f: hashlib.sha256(f.read_bytes()).hexdigest()
checks = read(proof/'w65/result.json')['sha256']
inputs = {}
keep = {'cueBall', '_1', '_5', '_9', '_13'}
radius = np.float32(.028575)


def mat(bits):
    return np.array(struct.unpack('<16f', struct.pack('<16I', *bits))).reshape((4, 4), order='F')


def pick(arm):
    for f in ('block.json', 'state.json', 'args.json'):
        key = arm+'/'+f
        inputs[key] = sha(raw/key)
        assert inputs[key] == checks[key]
    b, s = [read(raw/arm/f) for f in ('block.json', 'state.json')]
    assert s['arm'] == ('AB'.index(arm)+1) and s['status'] == 'done'
    keys = s['keys65']
    assert keys == s['startRack'] == sorted(keep | {'_'+str(i) for i in range(1, 16)})
    ready, stopped = s['samples'][:2]
    assert [ready['phase'], stopped['phase']] == ['ready','stopped']
    assert all(sorted(x['board']) == keys and x['active'] and x['attached'] for x in [ready,stopped])
    assert s['direct'] and s['msaa'] and not s['closeup'] and s['rate'] == 60
    assert [e['action'] for e in b['inputs']] == ['strike','contact','stop','toThird']
    _, t0, t1, _ = [e['t'] for e in b['inputs']]
    ev = sorted(b['events'], key=lambda e:e['id'])
    assert all(e['n']==s['arm'] for e in ev)
    get, will, did, shown, gpu = [[e for e in ev if e['event']==name]
                                 for name in ('get','will','did','shown','gpu53')]
    by_id = {e['id']:e['time'] for e in shown}
    cmd = {e['drawable']:e for e in gpu}
    assert len(get)==len(will)==len(did)==len(shown)==len(gpu)==len(by_id)==len(cmd)
    assert len(get)==len({e['id'] for e in get})==len({e['drawable'] for e in get})
    eligible = []
    for i,(g,w,d) in enumerate(zip(get,will,did)):
        y, c = by_id[g['id']], cmd[g['drawable']]
        assert c['ok'] and not w['native'] and not d['native']
        assert g['id']<w['id']<d['id']
        assert i+1==len(get) or c['submit']<=get[i+1]['start']
        assert g['start']<=g['time']<=c['encode']<=w['start']<=d['start']<=c['submit']
        assert not y or y>=c['gpuEnd']
        assert len(w['poses65'])==17 and not d['poses65']
        if t0+.250<=w['start']<t1 and 0<y<t1 and w['p']==d['p'] and w['m']==d['m']:
            eligible.append(i)
    i = eligible[0]
    g,w,d = get[i],will[i],did[i]
    assert [g['width'],g['height']]==s['size']==[1640,2360]
    assert w['p']==will[i-1]['p']==will[i+1]['p']
    assert w['m']==s['solved']['camera']==ready['pose']
    m = mat(w['p'])
    assert np.max(abs(m[:3,:3].T @ m[:3,:3]-np.eye(3))) < 1e-5
    names = keys+['cueStick.rootNode']
    poses = dict(zip(names,w['poses65']))
    xyz = {k:mat(v)[:3,3] for k,v in poses.items()}
    motion = {k:[float(np.linalg.norm(xyz[k]-mat(will[l]['poses65'][j])[:3,3]))
                 for l in (i-1,i+1)] for j,k in enumerate(names)}
    assert any(min(v)>.0001 for k,v in motion.items() if k in keys)
    assert ready['t']<t0<w['start']<by_id[g['id']]<t1<=stopped['t']
    fov = struct.unpack('<d',struct.pack('<Q',s['solved']['fov']))[0]
    frame = dict(arm=arm,pid=s['pid'],frameIndex0=i,eligible=len(eligible),getID=g['id'],
                 drawable=g['drawable'],willID=w['id'],didID=d['id'],gpuID=cmd[g['drawable']]['id'],
                 contact=t0,will=w['start'],shown=by_id[g['id']],stop=t1,
                 sinceContactMs=(w['start']-t0)*1000,size=s['size'],format=g['format'],
                 solvedFOVdeg=fov,solvedFOVBits=s["solved"]["fov"],willModelBits=w['m'],willPresentationBits=w['p'],
                 cameraToWorldRows=m.tolist(),keys65=keys,poses65BitsByName=poses,
                 worldXYZ={k:v.tolist() for k,v in xyz.items()},neighborDisplacementMetres=motion,
                 modelPresentationMaxAbs=float(np.max(abs(mat(w['m'])-m))))
    return frame,ready['board']


def rebuild(a):
    # Fixed indices for replay only. No claim to recover historical uniforms.
    xyz = np.array([a['worldXYZ'][k] for k in a['keys65']],dtype='f')
    h = xyz[:,1]-np.float32(.8)
    assert np.max(abs(h-radius))<1e-6
    full = np.c_[xyz[:,0],xyz[:,2],np.maximum(radius,h),np.float32(.85)*np.clip(h/radius,0,1)]
    sparse = full.copy()
    sparse[[k not in keep for k in a['keys65']],3]=0
    assert np.count_nonzero(full[:,3])==16 and np.count_nonzero(sparse[:,3])==5
    return dict(full=full,sparse=sparse)


def estimate(frame,layouts,vfov,stride):
    width,height = frame['size']
    m = mat(frame['willPresentationBits'])
    eye = m[:3,3]
    f = height/(2*np.tan(np.deg2rad(vfov)/2))
    assert width%stride==height%stride==0
    y,x = np.mgrid[0:height:stride,0:width:stride]
    rays = np.column_stack(((x.ravel()+stride/2-width/2)/f,
                            (height/2-y.ravel()-stride/2)/f,-np.ones(x.size))) @ m[:3,:3].T
    rays = rays[rays[:,1]<-1e-7]
    p = eye+((.8-eye[1])/rays[:,1,None])*rays
    p = p[(abs(p[:,0])<1.26)&(abs(p[:,2])<.625)]
    p[:,1]=.8
    ray = p-eye
    dist2 = (ray*ray).sum(1)
    rows = {}
    for name,slots in layouts.items():
        mask = np.zeros(len(p),np.int64)
        blocked = np.zeros(len(p),bool)
        for j,(bx,bz,h,w) in enumerate(slots.astype(float)):
            if w<=0: continue
            top = h+.028575
            bound = .028575+top/max(.01,2.2-top)*(np.hypot(bx,bz)+3.0931346330254206)
            mask[(top>=2.2)|((p[:,0]-bx)**2+(p[:,2]-bz)**2<=bound**2)] |= 1<<j
            offset = np.array([bx,.8+h,bz])-eye
            t = np.clip((ray*offset).sum(1)/dist2,0,1)
            blocked |= ((ray*t[:,None]-offset)**2).sum(1)<=.028575**2
        near = mask!=0
        high = cone(p,mask,slots)
        assert not (high & ~near).any()
        clear = near & ~high
        rows[name] = dict(bedAfterBalls=int((~blocked).sum()),clear64BeforeBalls=int(clear.sum()),
                          clear64=int((clear & ~blocked).sum()),check64=int((high & ~blocked).sum()),
                          far8=int((~near & ~blocked).sum()))
        r=rows[name]
        assert r['clear64']+r['check64']+r['far8']==r['bedAfterBalls']
        r['screenPct']=100*r['clear64']/x.size
        r['bedPct']=100*r['clear64']/r['bedAfterBalls']
    return dict(verticalFOV=vfov,stride=stride,gridSamples=x.size,bedBeforeBalls=len(p),**rows,
                deltaScreenPoints=rows['full']['screenPct']-rows['sparse']['screenPct'])


def main():
    before,delta=[read(build/f) for f in ('before.json','delta.json')]
    for f in ('edit.py','shot.swift.in'):
        assert sha(build/f)==sha(proof/'w65'/f)
    for name in ('MobileTableRendering','DailyClothSupportExperiment','MobileReferenceLighting',
                 'StaticClothIrradiance','CameraRig'):
        path = Path('CuePhys/Core/Scene')/(name+'.swift')
        assert str(path) not in delta and sha(path)==before[str(path)]['sha256']
    digest=sha(surface)
    assert digest==read(proof/'w62/third.json')['recipe']['sha']
    assert digest in Path('CuePhys/Core/Scene/StaticClothIrradiance.swift').read_text()
    a,board=pick('A')
    b,bboard=pick('B')
    assert board==bboard and a['willPresentationBits']==b['willPresentationBits']
    assert a['solvedFOVdeg']==b['solvedFOVdeg']
    layouts=rebuild(a)
    v=a['solvedFOVdeg']
    alt=np.rad2deg(2*np.arctan(np.tan(np.deg2rad(v)/2)*2360/1640))
    cases=[estimate(a,layouts,vfov,step) for vfov,step in [(v,4),(v,8),(v-5,8),(v+5,8),(alt,8)]]
    result=dict(inputSHA256=inputs,referenceSurface=str(surface),referenceSHA256=digest,
                rule='first will >= contact + 250 ms, before stop, positive shown before stop, will/did m and p stable',
                rawMatrices='16 UInt32 float bits, column-major simdWorldTransform. Only will samples nodes.',
                selected=a,crossCheckB={k:b[k] for k in ('pid','frameIndex0','getID','drawable','willID',
                'sinceContactMs','shown','solvedFOVdeg','willPresentationBits')},
                sameReadyBoard=True,readyBoardBits=board,
                replayOnly='Slots use keys65 order: x,z,height,weight. Visible opaque spheres assumed. '
                           'Perspective uses solved vertical FOV. Not measured uniforms, depth or fragment counts.',
                sparseKeys=[k for k in a['keys65'] if k in keep],
                reconstructedSlots={k:v.tolist() for k,v in layouts.items()},proxy=cases)
    (here/'w65.json').write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
    print(a['getID'],a['drawable'],a['sinceContactMs'],a['shown'],a['modelPresentationMaxAbs'])
    for row in cases: print(row['verticalFOV'],row['stride'],row['full']['screenPct'],row['sparse']['screenPct'])

if __name__=='__main__':
    main()
