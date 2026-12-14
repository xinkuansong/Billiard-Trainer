"""CPU-only. Run from repo root with python3 -B tasks/render-sustained-20261212/angular/grazing.py.
No GPU commands, no replay of depth.py. Stdout is the reproducible JSON.
"""
from pathlib import Path
import numpy as np,json
task=Path('tasks/render-sustained-20261212')
ref=Path('output/local-test-runs')
geom=ref/'f2025482c6d0468f94606321e285454f/evidence'
qzone=ref/'707ead91ecee49b39faefde255452623/evidence'
depth=json.loads((task/'factor/depth.json').read_text())['poses']
import re,hashlib
shader=ref/'26bcdc669ce643e8a725697ff85b1fec/evidence/scaled.metal'
assert hashlib.sha256(shader.read_bytes()).hexdigest()=='a61c895256e6ef4d741a1a504e2f0c3b69014cb576dd3f02cb152b460d8d3c0b'
src=shader.read_text()
# Transcribe only the frozen 20 scalar basis coefficients. Leave the independent
# 8/64 direction reference below separate from the Taylor approximation.
expr=src[src.index('float cf_mm_'):src.index('v0+=scale')].replace('float ','').replace(';','')
expr=re.sub(r'(?<=[\d.])f\b','',expr)
expr=re.sub(r'\b([lh])\.([xyz])',r'\1\2',expr)
expr+='\nreturn ['+','.join(re.findall(r'v\d\+=scale\*float4\((.*?)\);',src))+']'
exec('def basis(lx,ly,lz,hx,hy,hz,sqrt=np.sqrt):\n    '+expr.replace('\n','\n    '))
def dot(a,b):
    return (a*b).sum(axis=-1)
def unit(a):
    return a/np.sqrt(dot(a,a))[...,None]
def rays(p,eye,K):
    a,b=(2,4) if K==8 else (8,8)
    lights=np.array([[2.54*((2*i+1)/a-1),3.,1.27*((2*j+1)/b-1)] for i in range(a) for j in range(b)])
    u=lights-p[:,None]
    l=unit(u)
    v=unit(eye-p)
    h=unit(v[:,None]+l)
    gain=12.96944123374527*6.45159980621338*2/(3.14159265**2*K)
    w=gain*l[:,:,1]/dot(u,u)*(.012+.988*(1-dot(h,v[:,None]))**5)
    return l,h,v,w
def exact(p,n,r,eye,K):
    l,h,v,w=rays(p,eye,K)
    A=r[:,None]**4
    m=dot(n[:,None],l)
    t=dot(n[:,None],h)
    assert (m>.001).all() and (t>0).all()
    return np.sum(w*m*A/((1+(A-1)*t*t)**2*(m+np.sqrt(A+(1-A)*m*m))),axis=1)
def nodes(p,eye,K):
    l,h,v,w=rays(p,eye,K)
    coeff=basis(*np.moveaxis(l,2,0),*np.moveaxis(h,2,0))
    return np.stack([np.sum(c*w,axis=1) for c in coeff],axis=1)
ext=np.array([1.27,.635])
dim=np.array([64,32])
def sample(p,eye,K):
    t=np.clip((1.18-eye[1])/.23,0,1)
    weight=t*t*(3-2*t)
    gain=lambda points: 1-weight+weight*dot(eye-points,eye-points)
    f=lambda z:z/(1+weight*abs(z))
    lo,hi=f(np.array([-ext,ext])-eye[[0,2]])
    uv=np.clip((f(p[:,[0,2]]-eye[[0,2]])-lo)/(hi-lo)*dim,0,dim)
    ij=np.minimum(uv.astype(int),dim-1)
    corners=ij[:,None]+np.array([[0,0],[0,1],[1,0],[1,1]])
    cells,idx=np.unique(corners.reshape(-1,2),axis=0,return_inverse=True)
    st=lo+(hi-lo)*cells/dim
    x,z=(eye[[0,2]]+st/(1-weight*abs(st))).T
    grid=np.c_[x,np.full(len(x),.8),z]
    coeff=nodes(grid,eye,K)*gain(grid)[:,None]
    coeff=coeff.astype('f2').astype(float)
    a,b=(uv-ij).T
    w=np.stack([(1-a)*(1-b),(1-a)*b,a*(1-b),a*b],axis=1)
    bed=p.copy()
    bed[:,1]=.8
    return np.einsum('ijk,ij->ik',coeff[idx.reshape(-1,4)],w)/gain(bed)[:,None]
def evalField(coeff,n,r):
    x,z=n[:,0],n[:,2]
    dr=r-.8
    a=coeff[:,0]
    b=dot(coeff[:,1:4],np.c_[x,z,dr])/a
    c=dot(coeff[:,4:10],np.c_[x*x,x*z,x*dr,z*z,z*dr,dr*dr])/a
    d=dot(coeff[:,10:],np.c_[x**3,x*x*z,x*x*dr,x*z*z,x*z*dr,x*dr*dr,z**3,z*z*dr,z*dr*dr,dr**3])/a
    correction=d*(1.75*b+1.625*c-.25*b*b)+c*c*(.5-1.25*b)+b*b*(.75*b*b-2.2*c)
    return a*(1+b+c+d+correction)
def delta(p,n,r,eye,K):
    ref=exact(p,n,r,eye,K)
    pred=evalField(sample(p,eye,K),n,r)
    nv=np.maximum(.001,dot(n,unit(eye-p)))
    return abs(pred-ref)/(nv+np.sqrt(r**4+(1-r**4)*nv**2))
def stress(eye,K,cap=.004,seed=701,m=20000,minD=2.15):
    rng=np.random.default_rng(seed)
    x,z=rng.uniform(-1,1,(2,m))*ext[:,None]
    x[:m//8]=rng.choice([-1.27,1.27],m//8)
    z[m//8:m//4]=rng.choice([-.635,.635],m//8)
    p=np.c_[x,np.full(m,.8),z]
    d=np.linalg.norm(eye-p,axis=1)
    v=unit(eye-p)
    phi=rng.uniform(-np.pi,np.pi,m)
    dr=rng.uniform(-1,1,m)*min(.05,np.sqrt(cap/4))
    y=1-cap+4*dr**2
    n=np.c_[np.sqrt(1-y*y)*np.cos(phi),y,np.sqrt(1-y*y)*np.sin(phi)]
    r=.8+dr
    valid=(v[:,1]>=.034)&(v[:,1]<.05)&(d>=minD)&(dot(n,v)>.001)
    if not valid.any():return None
    p,n,r=p[valid],n[valid],r[valid]
    err=np.concatenate([delta(p[s],n[s],r[s],eye,K) for s in np.array_split(np.arange(len(r)),1+len(r)//1500)])
    i=err.argmax()
    return dict(count=len(err),peak=float(err[i]),over=int(np.sum(err>1e-4)),worst=np.r_[p[i],n[i],r[i]].tolist(),
                distance=float(np.linalg.norm(eye-p[i])),vy=float(unit(eye-p[i])[1]),
                nv=float(dot(unit(eye-p[i]),n[i])))
def projected(key,inv,pf,eye):
    # Only an analytic eye ray / bed-plane intersection. No depth replay.
    y,x=np.ogrid[:1640,:2360]
    sx=(x+.5-1180)/(820*pf)
    sy=(820-y-.5)/(820*pf)
    ray=lambda j:inv[j,0]*sx+inv[j,1]*sy-inv[j,2]
    slope=-ray(1)
    vy=slope/np.sqrt(1+sx*sx+sy*sy)
    gy,gx=np.nonzero((vy>=.034)&(vy<.05))
    xx,yy=sx[0,gx],sy[gy,0]
    v=np.c_[xx,yy,-np.ones(len(gx))]@inv[:3,:3].T
    point=eye+v*((.8-eye[1])/v[:,1])[:,None]
    inside=(abs(point[:,0])<=1.27)&(abs(point[:,2])<=.635)
    mask=np.zeros((1640,2360),dtype=bool)
    mask[gy[inside],gx[inside]]=True
    result=dict(plane=int(mask.sum()))
    if key=='low':
        count=np.load(qzone/'low-zones.npz')['counts']
        mask&=(count[...,0]==4)&(count[...,2]==0)
        result.update(fullClear=int(mask.sum()),near=int((mask&(count[...,1]>0)).sum()))
    if not mask.any():return result,mask
    yp,xp=np.nonzero(mask)
    result['bounds']=[int(v) for v in (xp.min(),yp.min(),xp.max(),yp.max())]
    for w,h in [(8,4),(4,8),(32,1)]:
        a=np.pad(mask,((0,(-1640)%h),(0,(-2360)%w)))
        inside=a.reshape(len(a)//h,h,-1,w).sum((1,3))
        result[f'{w}x{h}']=dict(touched=int((inside>0).sum()),full=int((inside==w*h).sum()),
                                   containedShare=float((inside==w*h).sum()*w*h/mask.sum()))
    return result,mask

def camera(eye):
    h=eye[1]-.8-.00002
    R=abs(eye[[0,2]])+ext
    bound=h/np.sqrt(dot(R,R)+h*h)
    return dict(eye=eye.tolist(),minVy=float(bound),minDistanceIfGrazing=float(h/.05),
                fullBed=bool(h>=.10751 and bound>=.03401))

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
samples=json.loads((task/'factor/samples.json').read_text())
archive=json.loads((task/'factor/geometry.json').read_text())['data']
sources=[task/'factor'/k for k in ('depth.json','geometry.json','samples.json','geometry.py')]
sources+=[qzone/'low-zones.npz',shader,shader.with_name('Y.metal')]
out=dict(
    gate='h=eye.y-.80002, R=abs(eye.xz)+(1.27,.635), fullBed=h>=.10751 && h*h>=.03401^2*(dot(R,R)+h*h). H replaces vy>=.05 by (fullBed || vy>=.05), keeps .015, nv, near, tested and all other gates.',
    limitations=[
        'Only the W full-coverage denominator is measured after the seven blockers. The added pixels are estimates from independent cloth inputs, not a joint visible mask.',
        'Standalone RGBA16F values from geometry.py, every 41st full pixel, material and cutoff rounding. nv>.00101 separates the clamped half value. Normal renormalized for error calculations.',
        'Projected bands intersect camera rays with the finite bed only. Low additionally requires archived full coverage and no tested sample. No occlusion replay. Rectangular groups are proxies, not physical SIMD order.',
        'Direction estimates count 8/64 evaluations per pixel, assume all near and bed points survive per the previous sampled evidence, omit five field reads and unchanged field construction. No GPU timings.',
        'Absolute red S error, frozen 20 coefficients in double then half node storage, exact linear interpolation, double evaluation. No hardware filtering precision, fast math, dynamic transitions or frame identity claim.',
        'Stress is synthetic at the joint material boundary and does not imply exhaustive coverage. Negative control changes only the view gate, with an artificial near-bed eye.'
    ],poses={})
for key in ['low','fp','base']:
    item=depth['first56' if key=='fp' else key]
    inv=np.array(item['camera']);eye=inv[:3,3]
    pf=item['projectionY']
    x,h,z,nx,ny,nz,r,lo,hi,nv,vy,near,tested,front,d=np.load(geom/(key+'-geom.npy')).astype(float).T
    bed=(abs(h)<.02)&(abs(x)<=1.27)&(abs(z)<=.635)
    mat=(ny>=.985)&(abs(r-.8)<=.05)&(1-ny+4*(r-.8)**2<=.015)
    old=bed&mat&(tested==0)&(d>=.5)&(vy>=.05)&(nv>.00101)
    grant=bed&mat&(tested==0)&(d>=.5)&(vy<.05)
    v=np.c_[x,h/1000+.8,z]-eye
    a,b,c=(v@inv[:3,:3]).T
    px=1180-820*pf*a/c
    py=820+820*pf*b/c
    src=geom/(key+'-geom.npy')
    sources.append(src)
    assert len(x)==(archive[key]['all']['count']+40)//41
    state=camera(eye)
    denom=samples[key]['W'][-1]
    band,mask=projected(key,inv,pf,eye)
    row=out['poses'][key]=dict(camera=state,full=archive[key]['all']['count'],visibleProxyFull=denom,
        geometryBeforeAfter={k:[item['cases'][c][k] for c in ('alone','all')] for k in ('bed','eligible')},
        sampled=len(x),old=int(old.sum()),viewOnlyBeforeNV=int(grant.sum()),band=band,tests={})
    if key=='low':
        counts=np.load(qzone/'low-zones.npz')['counts']
        iy,ix=np.where(counts[...,0]==4)
        assert len(iy)==archive[key]['all']['count']
        iy,ix=iy[::41],ix[::41]
        for i,v in [(1,near),(2,tested)]:
            assert np.array_equal(counts[iy,ix,i]>0,v>0)
    t=grant&(nv>.00101)
    assert not t.any() or (state['fullBed'] and (vy[t]>=.034).all() and (d[t]>=2.15).all())
    for cap in (.004,.015):
        g=t&(1-ny+4*(r-.8)**2<=cap)
        n8,n64=[int((g&(near==v)).sum()) for v in (0,1)]
        info=row['tests'][str(cap)]=dict(extra=int(g.sum()),far=n8,near=n64,
            estimatedExtra=int(g.sum()*41),estimatedShareOfProxy=float(g.sum()*41/denom),
            estimatedDirections=41*(8*n8+64*n64),errors={})
        if key=='low':
            # Independent extrapolation: preserved bed points and near counts
            # in the stored depth sample, not an exact joint gate measurement.
            prior=41*int(8*old.sum()+56*near[old].sum())
            gross=8*denom+56*archive[key]['all']['near']
            info['directionProxy']=dict(gross=gross,oldField=prior,
                remainingBefore=gross-prior,remainingAfter=gross-prior-info['estimatedDirections'],
                shareOfRemaining=info['estimatedDirections']/(gross-prior))
        if not g.any(): continue
        info['projectedRowRange']=[float(py[g].min()),float(py[g].max())]
        if key=='low':
            m=mask[iy,ix]
            info.update(projectedMatches=int((m&g).sum()),projectedPoints=int(m.sum()),
                        rowRange=[int(iy[g].min()),int(iy[g].max())])
        for K in (8,64):
            test=g&(near==(K==64))
            if not test.any():continue
            p=np.c_[x[test],.8+h[test]/1000,z[test]]
            n=unit(np.c_[nx[test],ny[test],nz[test]])
            err=delta(p,n,r[test],eye,K)
            info['errors'][K]=dict(count=len(err),peak=float(err.max()),over=int((err>1e-4).sum()),
                                  p99=float(np.percentile(err,99)))
out['sha256']={str(k):digest(k) for k in sources}
out['stress']=[]
eyes=[v['camera']['eye'] for v in list(out['poses'].values())[:2]]
eyes += [[0,.91,-1.6],[-2,.905,0],[-1.2,.88,.635],[1.55,.93,1.15],
         [-1.27,.912,-1.2],[-1.55,.923,-.8],[0,.94,2.5]]
for eye in map(np.array,eyes):
    out['stress'].append(dict(camera=camera(eye),caps={
        str(cap):{K:stress(eye,K,cap) for K in (8,64)} for cap in (.004,.015)}))
nearEye=np.array([-1.1967078707156782,.8205998211676557,-.2803273503915531])
out['negativeControl']=dict(camera=camera(nearEye),K=8,
                            caps={str(t):stress(nearEye,8,t,minD=.5) for t in (.004,.0149)})
print(json.dumps(out,indent=2,allow_nan=False))
