"""Run from repo root with python3 -B tasks/render-sustained-20261212/factor/depth.py.
CPU-only visibility proxy, W27 position stream 400. No GPU timing or MSAA simulation.
"""
import ast
from pathlib import Path
import numpy as np

root = Path('tasks/render-sustained-20261212')
# Load only decoder helpers and W27 identity checks. Do not run the map writer.
source = (root/'w27/map_capture.py').read_text()
assert source.count('passes=[') == 1
exec(source.split('passes=[')[0])
B = block(b'MTLBuffer-675-1')
camera = B[3328:3584] + B[4160:4288]
cam = np.frombuffer(camera, '<f4').reshape(-1,4,4).transpose(0,2,1).astype(float)
expected = [(627,404,58830,0,4160), (632,405,31176,0,4288), (637,407,56232,2,4352),
            (644,408,15720,0,4416), (649,409,17448,2,4480), (653,410,197472,2,4544),
            (660,411,14160,0,4608), (746,406,300342,0,5120)]
streams, rows, triangles = {}, [], {}
depthStates = named_ref(-16311)
for i in range(594,747):
    _,tag,sig,data = cmd[i]
    assert u(data) == u(cmd[594][3])
    if tag == -16254:
        state = depthStates[u(data,8)]
    if tag == -16269:
        winding = u(data,8)
    if tag == -16268:
        cull = u(data,8)
    if tag == -16278:
        streams[u(data,24)] = indices[u(data,8)],u(data,16)
    if tag == -16224:
        slot = u(data,16)
        streams[slot] = streams[slot][0],u(data,8)
    if tag == -16277:
        n = int(sig.split(b'@')[1].split(b't')[0])
        first = u(data,8+16*n)
        assert u(data,16+16*n) == n
        for j in range(n):
            streams[first+j] = indices[u(data,8+j*8)],u(data,8+8*n+8*j)
    if tag != -16248 or streams[18] != (b'MTLBuffer-400-0',0):
        continue
    assert all(streams[18+j] == (f'MTLBuffer-{400+j}-0'.encode(),0) for j in range(4))
    assert streams[0] == (b'MTLBuffer-675-0',3328) and streams[1][0] == streams[0][0]
    assert winding == 1 and state == b'D6AF88BB860A5E3D'
    assert (u(data,8),u(data,24),u(data,40)) == (3,1,0)
    buf = indices[u(data,32)]
    k = int(buf.split(b'-')[1])
    count, off = u(data,16), streams[1][1]
    ref = 4160 if k in (404,406) else 4224
    assert B[off:off+64] == B[ref:ref+64]
    rows.append((i,k,count,cull,off))
    triangles[k] = np.frombuffer(block(buf),'<u4',count=count).reshape(-1,3)
assert rows == expected
depthWords = struct.unpack('<18Q',block(state))
assert depthWords[:3] == (225,6,1)
assert np.allclose(cam[0]@cam[4],cam[5],atol=1.e-5)
pos = np.frombuffer(block(b'MTLBuffer-400-0'),'<f4').reshape(-1,3)
world = np.c_[pos,np.ones(len(pos))]@cam[4].T
cloth = world[:39102].copy()
y = cloth[:,1]
y[(y>=.79473769664764404-1e-5)&(y<.8-1e-5)] += .005262315273284912
uv = np.frombuffer(block(b'MTLBuffer-402-0'),'<f4',count=39102*2).reshape(-1,2)*2
W,H,S = 2360,1640,4
def unit(x):
    return x/np.linalg.norm(x)
eye = np.array([-1.72,.909,-.31])
back = unit(eye-[0,.8,0])
right = unit(np.cross([0,1,0],back))
low = np.eye(4)
low[:3] = np.stack([right,np.cross(back,right),back,eye],1)
dev = json.loads(read(root/'response/device.json'))
fp = np.array(ast.literal_eval(dev['first']['cfg']['camera'][14:-1])).T
zones = Path('output/local-test-runs/707ead91ecee49b39faefde255452623/evidence')

def depth(q,xy,tri,back=False):
    # Pixel (4i,4j) at +0.5. Front CCW maps to negative area under screen Y flip.
    bounds = [W//S,H//S]
    lo = np.ceil((xy[tri].min(1)-.5)/S).astype(int).clip(0,bounds)
    hi = (np.floor((xy[tri].max(1)-.5)/S).astype(int)+1).clip(0,bounds)
    w,h = (hi-lo).T
    a,b,c = xy[tri].transpose(1,0,2)
    u,v = (b-a).T
    r,s = (c-a).T
    den = u*s-v*r
    n = w*h*((den < -1e-12) if back else (abs(den)>1e-12))
    j = np.repeat(np.arange(len(n)),n)
    runs = np.arange(len(j))-(np.cumsum(n)-n)[j]
    xx,yy = lo[j,0]+runs%w[j],lo[j,1]+runs//w[j]
    X,Y = S*xx+.5-a[j,0],S*yy+.5-a[j,1]
    bb,cc = (X*s[j]-Y*r[j])/den[j],(Y*u[j]-X*v[j])/den[j]
    aa = 1-bb-cc
    good = (aa>=0)&(bb>=0)&(cc>=0)
    z = np.einsum('ij,ij->i',np.stack([aa,bb,cc],axis=1),q[tri[j]])
    image = np.zeros((H//S,W//S))
    np.maximum.at(image,(yy[good],xx[good]),z[good])
    good &= z == image[yy,xx]
    prim = np.zeros_like(image,dtype=int)
    prim[yy[good],xx[good]] = j[good]
    return image,prim

def anisotropy(q,xy,ij,ii,pos):
    # Analytic derivative of interpolated (UV*q)/q in pixel space, square texture.
    a,b,c = xy[ij].transpose(1,0,2)
    bases = np.stack([b-a,c-a],axis=1)
    safe = abs(np.linalg.det(bases)) > 1e-10
    assert safe[ii].all()
    bases[~safe] = np.eye(2)
    uq = np.c_[q,uv*q[:,None]][ij]
    grads = np.linalg.inv(bases)@(uq[:,1:]-uq[:,0:1])
    t = ((pos-a[ii])[:,None,:]@grads[ii])[:,0,:]+uq[ii,0,:]
    s = grads[ii]
    der = (s[:,:,1:]-s[:,:,:1]*(t[:,1:]/t[:,:1])[:,None,:])/t[:,0,None,None]
    eig = np.linalg.svd(der,compute_uv=False)
    return eig[:,0]/np.maximum(eig[:,1],1e-14)

result = dict(columns=['command','indexBuffer','indexCount','cull','uniformOffset'],draws=rows,
    depthState=state.decode(),depthWords=depthWords,cameraSHA256=hashlib.sha256(camera).hexdigest(),
    assumptions=[
        "Only #404 has cloth lift. Other shared-position subsets modeled opaque, depth-writing, no discard, displacement, stencil or bias. No balls or other draws.",
        "W27 tags and state words empirically decoded. Words 6,1 consistent with greaterEqual/write. Same nearest positive optical-axis depth used for every pose.",
        "Stride 4 centers at (4i+.5,4j+.5). low/base require archived standalone #404 coverage=4. first56 is reconstructed at same frame size with no MSAA gate.",
        "Depth margin mm = 1000*(1/q404-1/qNearestOther), q=-1/viewZ. Front if qOther>q404+1e-5. Behind uses symmetric epsilon. Percentiles min,p1,p5,p50,p95,max.",
        "Eligibility is geometry only. Singular-value ratio is not sampler taps. Zone counts refer to original #404, proxy direction-samples = 8*coverage+56*near, not GPU invocations or savings."
    ],poses={})
def stats(x):
    return np.percentile(x,[0,1,5,50,95,100]).round(6).tolist() if len(x) else []
for key,inv,pf in [('low',low,cam[2,1,1]),('base',cam[1],cam[2,1,1]),
                   ('first56',fp,(874/402)/np.tan(np.deg2rad(28)))]:
    def project(points):
        v = points@np.linalg.inv(inv).T
        assert v[:,2].max()<0
        q = -1/v[:,2]
        return q,np.c_[1180+820*pf*q*v[:,0],820-820*pf*q*v[:,1]]
    q,xy = project(cloth)
    near,prim = depth(q,xy,triangles[404])
    cov = near>0
    row = result['poses'][key] = dict(centerCount=int(cov.sum()),camera=inv.tolist(),projectionY=pf)
    zone = None
    if key != 'first56':
        path = zones/(key+'-zones.npz')
        provenance[str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
        actual = np.load(path)['counts'][::S,::S]
        mismatch = (~cov & (actual[...,0]==4))|(cov & (actual[...,0]==0))
        row['coverageConflicts'] = int(mismatch.sum())
        assert not mismatch.any()
        cov &= actual[...,0] == 4
        zone = actual[cov].astype(int)
    cy,cx = np.nonzero(cov)
    screen = np.c_[cx*S+.5,cy*S+.5]
    ratio = anisotropy(q,xy,triangles[404],prim[cov],screen)
    qc = near[cov]
    ray = np.c_[(screen[:,0]-1180)/(820*pf),(820-screen[:,1])/(820*pf),-np.ones(len(qc))]
    xyz = inv[:3,3]+(ray@inv[:3,:3].T)/qc[:,None]
    X,Y,Z = xyz.T
    dist = np.linalg.norm(ray,axis=1)/qc
    flat = abs(Y-.8)<.00002
    bed = flat&(abs(X)<=1.27)&(abs(Z)<=.635)
    eligible = bed&(dist>=.5)&((inv[1,3]-Y)/dist>=.05)
    qo,xyo = project(world)
    others = {k:depth(qo,xyo,triangles[k],cull==2)[0][cov] for _,k,_,cull,_ in rows if k!=404}
    row['frontBySubset'] = {k:int((z>qc+1e-5).sum()) for k,z in others.items()}
    row['cases'] = {}
    cases = dict(alone=np.zeros_like(qc),only407=others[407],
                 without407=np.maximum.reduce([z for k,z in others.items() if k!=407]),
                 all=np.maximum.reduce(list(others.values())))
    for label,z in cases.items():
        front,behind = z>qc+1e-5,(z>0)&(z<qc-1e-5)
        gap = (1/qc-1/np.maximum(z,1e-12))*1000
        keep = ~front
        info = row['cases'][label] = dict(front=int(front.sum()),behind=int(behind.sum()),
            absent=int((z==0).sum()),ties=int(((z>0)&~front&~behind).sum()),
            frontMM=stats(gap[front]),behindMM=stats(-gap[behind]),
            within1mm=int(((z>0)&(abs(gap)<=1)).sum()),
            frontBeyondMM={k:int((front&(gap>k)).sum()) for k in (1,5,10,20,50)},
            remaining=int(keep.sum()),flat=int((keep&flat).sum()),bed=int((keep&bed).sum()),
            eligible=int((keep&eligible).sum()),eligibleFraction=float(eligible[keep].mean()),
            ratio=stats(ratio[keep]),ratioAbove={k:int((keep&(ratio>k)).sum()) for k in (4,8,16)})
        if zone is not None:
            a,n,t = zone[keep].sum(0).tolist()
            info.update(coverage=a,near=n,tested=t,directionSamples=8*a+56*n)
result['provenance'] = provenance
print(json.dumps(result,indent=2))
