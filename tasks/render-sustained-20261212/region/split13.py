"""CPU only. Run from the repo root with python3 -B tasks/render-sustained-20261212/region/split13.py.
W27 geometry, 12 distinct views of eight recorded streams. Outputs JSON to stdout.
"""
from pathlib import Path
import json,numpy as np
task=Path('tasks/render-sustained-20261212')
inputs=task/'workload'
rc={}
exec((task/'factor/depth.py').read_text().split('def anisotropy')[0],rc)
W,H=2360,1640
S=rc['S']
cloth,world,low,triangles,rows,depth=(rc[k] for k in ('cloth','world','low','triangles','rows','depth'))
tri=triangles[404]
pf=rc['cam'][2,1,1]
block=cloth[tri,:3]
lo=block.min(1)
hi=block.max(1)
def load(k):return json.loads((inputs/(k+'.json')).read_bytes())
streams={k:np.array(load(k)['balls']) for k in ('entry','rolling','window','sight')}
record=load('horizon')['resolved']|load('sight-count')['poses']
def eye(j):
    angle=(j-5.5)*.033
    c,s=np.cos(angle),np.sin(angle)
    yaw=np.array([[c,0,s,0],[0,1,0,0],[-s,0,c,0],[0,0,0,1]])
    return np.linalg.inv(yaw@low)

def project(p,M):
    v=p@M.T
    assert np.all(v[:,2]<0)
    q=-1/v[:,2]
    return q,np.c_[1180+820*pf*q*v[:,0],820-820*pf*q*v[:,1]]

def raster(M):
    q,xy=project(cloth,M)
    c,pr=depth(q,xy,tri)
    q,xy=project(world,M)
    o=np.maximum.reduce([depth(q,xy,triangles[k],cull==2)[0] for _,k,_,cull,_ in rows if k!=404])
    valid=(c>0)&(o<=c+1.e-5)
    iy,ix=np.nonzero(valid)
    sy,sx=S*iy+.5,S*ix+.5
    points=np.c_[(sx-1180)/(820*pf),(820-sy)/(820*pf),-np.ones(len(sx))]/c[valid,None]
    inv=np.linalg.inv(M)
    return sx,sy,points@inv[:3,:3].T+inv[:3,3],pr[valid]

def balls(a):
    active=a[a[:,3]>0]
    b=active[:,:2]
    top=active[:,2]+.028575
    rad=.028575+top/np.maximum(.01,2.2-top)*(np.linalg.norm(b,axis=1)+3.0931346330254206)
    return b,rad

def active(p,b,r):
    m=np.zeros(len(p),dtype=bool)
    for (x,z),a in zip(b,r):
        m|=(p[:,0]-x)**2+(p[:,2]-z)**2<=a*a
    return m
def ranges(b,r):
    sel=np.zeros(len(tri),bool)
    for a,sz in zip(b,r):
        d=np.maximum(np.maximum(lo[:,[0,2]]-a,a-hi[:,[0,2]]),0)
        sel|=(d*d).sum(1)<=sz*sz
    return sel

def interval(b,r,M,ylow=.7448,yhigh=.8367):
    if not len(b):return []
    p=np.stack([np.c_[b[:,0],np.full(len(b),v),b[:,1],np.ones(len(b))] for v in (ylow,yhigh)],1)
    v=p@M.T
    z=-v[:,:,2]
    D=-M[2,[0,2]]
    A=z*z-r[:,None]**2*(D@D)
    if not (z>0).all() or not (A>0).all():return fullScreen()
    lo,hi=[],[]
    for i in (0,1):
        N=M[i,[0,2]]
        w=v[:,:,i]
        B=z*w-r[:,None]**2*(N@D)
        C=w*w-r[:,None]**2*(N@N)
        root=np.sqrt(np.maximum(0,B*B-A*C))
        a=(B-root)/A;d=(B+root)/A
        if i==0:left,right=1180+820*pf*a,1180+820*pf*d
        else:left,right=820-820*pf*d,820-820*pf*a
        lo.append(np.floor((left.min(1)-2)/4)*4)
        hi.append(np.ceil((right.max(1)+2)/4)*4)
    low=np.clip(np.stack(lo,1),0,[W,H]).astype(int)
    high=np.clip(np.stack(hi,1),0,[W,H]).astype(int)
    return [(a,b) for a,b in zip(low,high) if (a<b).all()]

def gaps(rects,i):
    cover=0
    for a,b in sorted([(a[i],b[i]) for a,b in rects]):
        if a>cover:yield cover,a
        cover=max(cover,b)
    if cover<[W,H][i]:yield cover,[W,H][i]


def bedLine(M):
    pts=np.array([[x,.8,z,1.] for x in [-1.27,1.27] for z in [-.635,.635]])
    xy=project(pts,M)[1]
    return np.maximum([0,0],xy.min(0)),np.minimum([W,H],xy.max(0))

def region(rects,M):
    # Choose either one internal gap or both exterior margins, at most 3 draws.
    best=(-1,0,[])
    clip0,clip1=bedLine(M)
    for i in [0,1]:
        n=[W,H][i]
        pieces=list(gaps(rects,i))
        options=[[g] for g in pieces if g[0]>0 and g[1]<n]+[[g for g in pieces if g[0]==0 or g[1]==n]]
        for seq in options:
            score=sum(max(0,min(b,clip1[i])-max(a,clip0[i])) for a,b in seq)/max(1,clip1[i]-clip0[i])
            if score>best[0]:best=(score,i,seq)
    return best

def fullScreen():
    return [(np.array([0,0]),np.array([W,H]))]

def boxes(a,M,thin=False):
    # Conservative fallback for unsupported inputs; the mesh and camera are frozen here.
    if not np.isfinite(a).all() or len(a)!=16 or not np.isfinite(M).all():
        return fullScreen()
    used=a[a[:,3]>0]
    if np.any(abs(used[:,2]-.028575)>1e-5) or np.any(abs(used[:,:2])>[1.27,.635]):
        return fullScreen()
    b,r=balls(a)
    # Add 0.1 mm to the shader bound. Heights include all indexed vertices.
    return interval(b,r+.0001,M,.8,.8) if thin else interval(b,r+.0001,M)

def inside(rects,sx,sy):
    result=np.zeros(len(sx),bool)
    for a,c in rects:result|=(sx>=a[0])&(sx<c[0])&(sy>=a[1])&(sy<c[1])
    return result

def mask(M,rect,sx,sy):
    _,coord,segments=region(rect,M)
    axis=[sx,sy][coord]
    far=np.zeros(len(sx),bool)
    for x,y in segments:far|=(axis>=x)&(axis<y)
    splits=sum(int(x>0)+int(y<[W,H][coord]) for x,y in segments)
    assert splits<=2
    return far,1+splits,coord,[(int(a),int(b)) for a,b in segments]

def test(M,frame,a):
    sx,sy,p,pr=frame
    b,r=balls(a)
    near=active(p,b,r)
    rect=boxes(a,M)
    fast,draws,axis,segs=mask(M,rect,sx,sy)
    hit=inside(rect,sx,sy)
    assert not (hit&fast).any()
    # Check both the XZ triangle bounds and a coarse 128-primitive grouping.
    sel=ranges(b,r+.0001)
    coarse=classify(128,b,r+.0001)
    # Negative controls only, not eligible for rendering.
    thin=boxes(a,M,True)
    unguarded=mask(M,thin,sx,sy)[0]
    nn=active(p,b,r*.0+.028575)
    misses=int((near&~hit).sum())
    triMiss=int((near&~sel[pr]).sum())
    assert not misses and not triMiss and (coarse[pr//128]|~near).all()
    horizontal=np.zeros(len(sx),bool)
    for x,y in gaps(rect,1):
        if x==0 or y==H:horizontal|=(sy>=x)&(sy<y)
    # No need to rearrange primitives for any scissor. Triangle runs counted
    # below would instead reuse the original buffer with per-run offsets.
    runs=lambda active:int(1+(active[1:]!=active[:-1]).sum())
    return dict(samples=len(p),activeBalls=len(b),near=int(near.sum()),boundsMiss=misses,
        bandFast=int(fast.sum()),bandMiss=int((fast&near).sum()),bandFalsePositive=int((~fast&~near).sum()),
        axis='xy'[axis],fastRanges=segs,draws=draws,allBoxExterior=int((~hit).sum()),
        horizontalExterior=int(horizontal.sum()),triangleExterior=int((~sel[pr]).sum()),
        triangleRuns=runs(sel),coarseExterior=int((~coarse[pr//128]).sum()),coarseRuns=runs(coarse),
        triangleMiss=triMiss,thinBoxMiss=int((near&~inside(thin,sx,sy)).sum()),
        thinBandMiss=int((near&unguarded).sum()),ballRadiusMiss=int((near&~nn).sum()),
        avoidedDiskTests=int(fast.sum())*len(b))

def summarize(records):
    total=sum(r['samples'] for r in records)
    share=lambda k:sum(r[k] for r in records)/total
    avg=lambda k:float(np.mean([r[k] for r in records]))
    avgDraw=avg('draws')
    freq={k:sum(r['axis']==k for r in records) for k in 'xy'}
    return dict(samples=total,activeBalls=avg('activeBalls'),axisCount=freq,
        shares={k:share(k) for k in ('near','horizontalExterior','bandFast','bandFalsePositive','allBoxExterior','triangleExterior','coarseExterior')},
        maxFullCountDelta=max(abs(S*S*r['samples']/r['archivedFull']-1) for r in records),
        maxNearShareDelta=max(abs(r['near']/r['samples']-r['archivedNearProxy']/r['archivedFull']) for r in records),
        minMedianMaxFast=[float(v) for v in np.percentile([r['bandFast']/r['samples'] for r in records],[0,50,100])],
        avgDraws=avgDraw,avgExtraTriangles=(avgDraw-1)*len(tri),avgExtraIndexBytes=(avgDraw-1)*tri.nbytes,
        avgTriangleRuns=avg('triangleRuns'),avgCoarseRuns=avg('coarseRuns'),
        estimatedDiskTestsRemoved=S*S*avg('avoidedDiskTests'),
        misses={k:sum(r[k] for r in records) for k in ('boundsMiss','bandMiss','triangleMiss','thinBoxMiss','thinBandMiss','ballRadiusMiss')})
def groups(size):
    cuts=np.arange(0,len(tri),size)
    return np.minimum.reduceat(lo[:,[0,2]],cuts,axis=0),np.maximum.reduceat(hi[:,[0,2]],cuts,axis=0)
sizes=(128,)
coarseBoxes={k:groups(k) for k in sizes}
def classify(k,b,r):
    x0,x1=coarseBoxes[k]
    index=np.zeros(len(x0),bool)
    for a,rad in zip(b,r):
        d=np.maximum(np.maximum(x0-a,a-x1),0)
        index|=(d*d).sum(1)<=rad*rad
    return index

assert lo[:,1].min()>=.7448 and hi[:,1].max()<=.8367
out={}
jobs={}
for key,title in zip(streams,['first','second','third','rail']):
    job=load(title)['job']
    folder=Path('output/local-test-runs')/job
    raw=(folder/'evidence/sweep-time.json').read_bytes()
    digest=rc['hashlib'].sha256
    assert digest(raw).hexdigest()==json.loads((folder/'run.json').read_bytes())['evidence_sha256']['sweep-time.json']
    run=json.loads(raw)
    assert run['balls']==digest(streams[key].astype('<f4').tobytes()).hexdigest()
    assert run['views'][:12]==run['views'][12:]
    if key=='entry':referenceViews=run['views']
    else:assert referenceViews==run['views']
    jobs[key]=job
for j in range(12):
    M=eye(j)
    frame=raster(M)
    for key,s in streams.items():
        for i in [0,1]:
            k=key+str(i)
            item=test(M,frame,s[j+12*i])
            actual=record[key+str(j+12*i)]
            item['archivedFull']=actual['full']
            item['archivedNearProxy']=int(sum(actual['classes'][i] for i in (1,2,3,9,10,11)))
            out.setdefault(k,[]).append(item)
for k,v in out.items():
    for r in v:
        assert abs(S*S*r['samples']/r['archivedFull']-1)<.01
        assert r['bandMiss']==0
checks=[]
for x,z,y,w in [(1.28,0,.028575,.85),(0,0,.2,.85),(0,0,2.18,.22),(np.nan,0,.028575,.85)]:
    a=streams['entry'][0].copy()
    a[0]=[x,z,y,w]
    checks.append(not region(boxes(a,M),M)[2])
assert all(checks)
a=np.zeros((16,4))
a[0]=[-.6,0,.028575,.22]
b=a.copy();b[0,3]=.85
assert np.array_equal(np.asarray(boxes(a,M)),np.asarray(boxes(b,M)))
assert region(boxes(np.zeros_like(a),M),M)[0]==1
print(json.dumps(dict(
    notes=[
        'World XZ, y up. Only frozen cloth #404 with original bed lift. Y endpoints .7448 and .8367 cover every indexed vertex. Bounds assume finite positive homogeneous depth, actual eye/projection, no other vertex displacement.',
        'Positive weight uses full shader disk even when faded. Out-of-table centres, unsupported height or capacity and invalid state go full. Use original AO everywhere. Outside all support only shadowPossible is folded to false, retaining old 8-direction, lookup and material behavior.',
        'For each ball project XZ support enlarged by .1 mm. At each Y endpoint solve (n-u*d)^2=r^2*|N-u*D|^2 for the two screen slopes; nonpositive minimum depth uses full. Pad 2 pixels, round out to 4 px. Screen ranges are half open.',
        'Choose x or y single interior gap or both exterior margins by projected nominal bed-box overlap only. This prioritization never authorizes dropping a disk. Original index order repeated in each disjoint scissor. No inter-frame state.',
        'CPU sampled visible centers every four pixels after seven opaque blockers. Archived full and near proxies use GPU 4x resolved classes, which include boundary mixing. No per-sample identity, hardware, fast-math or timing claim. Triangle bounds assume interpolation inside primitive and require a guard for extrapolated center attributes.',
        'Extra index bytes count submissions, not memory traffic. Avoided disk tests extrapolate the active-slot scan only, before compiler short circuit. AO, normal sampling, far illumination and field construction remain. Exterior of all projected boxes is diagnostic, not the three-draw plan.',
        'Thin controls only use y=.8. Ball radius alone omits the shading branch support. Coarse grouping uses consecutive 128-triangle XZ bounds. Input tags 0/1 denote the two successive 12-state segments.'
    ],jobs=jobs,triangles=len(tri),indexBytes=tri.nbytes,vertices=len(cloth),
    yExtent=[float(lo[:,1].min()),float(hi[:,1].max())],fallbackChecks=checks,
    aggregate=summarize(sum(out.values(),[])),summary={k:summarize(v) for k,v in out.items()},
    frames=out),indent=2,allow_nan=False))
