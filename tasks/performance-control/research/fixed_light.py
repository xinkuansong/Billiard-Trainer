"""Offline geometry-only envelope for fixed-camera cloth lighting. No GPU timing."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np

root = Path(__file__).resolve().parents[3]
folder = root/'output/performance-daily-wave65-20261214/rack/device'
native = root/'output/performance-daily-wave66-20261214/device/shot'
evidence = root/'tasks/performance-audit-20261209/implementation/w65/result.json'
archive = root/'tasks/render-sustained-20261212/rack20'
sys.path.insert(0, str(archive.parent/'adaptive'))
from kernel11 import cone
read = lambda p: json.loads(p.read_bytes())
digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()


def matrix(bits):
    return np.asarray(bits, dtype='<u4').view('<f4').astype('d').reshape(-1, 4, 4).transpose(0, 2, 1)


def sample(arm):
    hashes = read(evidence)['sha256']
    parent = native if arm=='W66' else folder/arm
    if arm!='W66':
        for name in ('block', 'state'):
            f = arm+'/'+name+'.json'
            assert digest(folder/f) == hashes[f]
    state = read(parent/'state.json')
    block = read(parent/'block.json')
    if arm=='W66':
        assert state['native']=='LayoutAwareSceneView' and state['maxRate']==60
        assert state['keys65']==read(folder/'A/state.json')['keys65']
    assert state['status'] == 'done' and len(state['keys65']) == 16
    at = {v['action']: v['t'] for v in block['inputs']}
    groups = {k:sorted([v for v in block['events'] if v['event']==k], key=lambda v:v.get('start',v.get('id')))
              for k in ('get','will','did','shown')}
    shown = {e['id']:e['time'] for e in groups['shown']}
    assert len(set(map(len, groups.values()))) == 1 and len(shown)==len(groups['get'])
    frames = []
    for g,w,d in zip(groups['get'],groups['will'],groups['did']):
        t = shown[g['id']]
        if not (at['contact'] <= w['start'] < t < at['stop']):
            continue
        if arm=='W66':
            assert w['start'] <= d['start'] <= g['start'] <= g['time'] < t
            assert w['thread']==g['thread']==d['thread']
            assert len(w['poses'])==18
        assert w['p']==d['p']
        frames.append(w)
    assert len(frames)>100 and all(e['p']==frames[0]['p'] for e in frames)
    poses = np.array([matrix(w['poses' if arm=='W66' else 'poses65'][:16])[:,:3,3] for w in frames])
    assert np.max(np.abs(poses[:,:,1]-.828575)) < 1e-6
    vfov = np.array([state['solved']['fov']],dtype='<u8').view('<f8')[0]
    return matrix(frames[0]['p'])[0], poses, vfov, state['size']


def model(arm, step=8, offset=0):
    cam, balls, vfov, (width,height) = sample(arm)
    f = height/(2*np.tan(np.deg2rad(vfov+offset)/2))
    y,x = np.mgrid[0:height:step,0:width:step]
    u,v = x.ravel()+step/2,y.ravel()+step/2
    rays = np.c_[(u-width/2)/f, (height/2-v)/f,-np.ones(len(u))]@cam[:3,:3].T
    eye = cam[:3,3]
    ground = eye+rays*((.8-eye[1])/rays[:,1,None])
    inside = (rays[:,1]<0)&(abs(ground[:,0])<1.26)&(abs(ground[:,2])<.625)
    p = ground[inside][:,(0,2)]
    # A conservative axis-aligned planar box is projected for each invalidated
    # disk. Include both original and current locations against a single anchor.
    # Never infer validity from the preceding frame when the anchor is older.
    radius = .028575
    top = balls[:,:,1]-.8+radius
    support = radius + top/(2.2-top)*(np.hypot(balls[:,:,0],balls[:,:,2])+3.0931346330254206)
    changed = np.any(balls!=balls[:1],axis=2)
    touched = changed.any(0)
    signs = np.array([[-1,0,-1],[-1,0,1],[1,0,-1],[1,0,1]])
    corners = balls[:,:,None,:]+signs*(support[:,:,None,None]+.001)
    corners[:,:,:,1] = .8
    local = (corners-eye)@cam[:3,:3]
    assert (local[:,:,:,2]<-.08).all()
    uv = local[:,:,:,:2]/-local[:,:,:,2:3]*[f,-f]+[width/2,height/2]
    lo,hi = uv.min(2),uv.max(2)
    m = 32
    nt = int(np.ceil(width/m))
    it = ((v[inside]//m)*nt+u[inside]//m).astype(int)
    grid = np.zeros((int(np.ceil(height/m)), nt),bool)
    def disk(i,j):
        b=balls[i,j]
        return (p[:,0]-b[0])**2+(p[:,1]-b[2])**2<=support[i,j]**2
    base = np.array([disk(0,j) for j in range(16)])
    initial = base.any(0)
    stable = base[~touched].any(0)
    slots = np.c_[balls[0,:,0],balls[0,:,2],np.maximum(radius,balls[0,:,1]-.8),np.full(16,.85)].astype('f')
    anchor_mask = (base.astype('i8') * (1<<np.arange(16))[:,None]).sum(0)
    bed = np.c_[p[:,0],np.full(len(p),.8),p[:,1]]
    check_shadow = cone(bed,anchor_mask,slots)
    # In a valid tile the moving balls cannot affect the current mask on
    # this plane. Filter out light hidden by unchanging balls as well.
    fixed_ball_hidden = np.zeros(len(p),bool)
    delta = bed-eye
    dist2 = (delta*delta).sum(1)
    for pos in balls[0,~touched]:
        vec=pos-eye
        t = np.clip((delta*vec).sum(1)/dist2,0,1)
        fixed_ball_hidden |= ((delta*t[:,None]-vec)**2).sum(1)<=radius**2
    extra=0
    near = reused = all_valid = 0
    for i in range(1,len(balls)):
        grid.fill(False)
        current = stable.copy()
        for j in np.flatnonzero(touched):
            current |= disk(i,j) if changed[i,j] else base[j]
            if not changed[i,j]:
                continue
            for a in [0,i]:
                x0,y0 = np.maximum(0,np.floor((lo[a,j]-2)/m).astype(int))
                x1,y1 = np.maximum(0,np.floor((hi[a,j]+2)/m).astype(int)+1)
                grid[y0:y1,x0:x1]=True
        valid = ~grid.ravel()[it]
        extra += int((valid & check_shadow & ~fixed_ball_hidden).sum())
        # No sample may change its nominal 8/64 choice outside invalidated tiles.
        assert not np.any(valid & (current!=initial))
        near += int(current.sum())
        reused += int((current & valid).sum())
        all_valid += int(valid.sum())
    total = len(balls)*len(p)
    return dict(arm=arm,step=step,vfovOffsetDeg=offset,frames=len(balls),
                ballsChangingCentre=int(touched.sum()),screenGridPoints=x.size,bedGridPoints=len(p),
                usableBedPctCountingAnchorAsMiss=100*all_valid/total,
                extraShadowVsClearOnlyPctOfBed=100*extra/total,
                extraShadowVsClearOnlyPctOfGrid=100*extra/(x.size*len(balls)),
                stableNearPctOfBed=100*reused/total,
                stableNearPctOfNear=100*reused/(near+int(initial.sum())))


if __name__=='__main__':
    assert __debug__
    source = read(archive/'result.json')
    spans = [z for z in source['stable'] if z['part']=='roll']
    print(json.dumps(dict(
        note='Flat bed before visibility. Nominal 64-direction support. No cost or visual-equivalence claim.',
        digests={str(x.resolve().relative_to(root)):digest(x) for x in [evidence,archive/'result.json',Path(__file__), native/'state.json', native/'block.json',archive.parent/'adaptive/kernel11.py']},
        handRollFixedFramesAtLeast={n:sum(z['n'] for z in spans if z['n']>=int(n)) for n in [12,30,60]},
        simulations=[model(a,s,d) for a,s,d in [('A',8,0),('B',8,0),('A',4,0),('A',8,5),('A',8,-5),('W66',8,0),('W66',4,0)]]),
        indent=2, allow_nan=False))
