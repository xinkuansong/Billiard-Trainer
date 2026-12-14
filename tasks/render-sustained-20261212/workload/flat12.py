"""Run from the repo root with python3 -B tasks/render-sustained-20261212/workload/flat12.py.
CPU estimates on previously archived inputs only. No rendering or timing.
"""
import hashlib
import json
from pathlib import Path
import numpy as np

task = Path('tasks/render-sustained-20261212')
base = Path('output/local-test-runs/f2025482c6d0468f94606321e285454f/evidence')
hashes = json.loads((base.parent/'run.json').read_bytes())['evidence_sha256']

# Read only the existing basis calculation and the validated W27 geometry decoder.
compute = {}
exec((task/'angular/grazing.py').read_text().split('def stress(')[0], compute)
nodes, exact, evalField, dot, unit = map(compute.get, ['nodes','exact','evalField','dot','unit'])
helpers = {}
exec((task/'factor/depth.py').read_text().split('def anisotropy')[0], helpers)
eyes = {k:np.array(z['camera']['eye']) for k,z in json.loads((task/'angular/grazing.json').read_text())['poses'].items()}


def visible(g, name):
    imports=helpers
    world,cloth,triangles,depth,rows,zones=map(imports.get, ['world','cloth','triangles','depth','rows','zones'])
    obj=json.loads((task/'factor/depth.json').read_bytes())['poses']['first56' if name=='fp' else name]
    inv=np.array(obj['camera']);pf=obj['projectionY']
    def projection(points):
        v=points@np.linalg.inv(inv).T
        q=-1/v[:,2]
        return q,np.c_[1180+820*pf*q*v[:,0],820-820*pf*q*v[:,1]]
    q,xy=projection(cloth)
    target=depth(q,xy,triangles[404])[0]
    q,xy=projection(world)
    other=np.maximum.reduce([depth(q,xy,triangles[k],cull==2)[0] for _,k,_,cull,_ in rows if k!=404])
    if name!='fp':
        region=np.load(zones/(name+'-zones.npz'))['counts']
        iy,ix=np.where(region[:,:,0]==4)
        assert np.array_equal(region[iy[::41],ix[::41],1]>0,g[:,11]>0)
        ix,iy=ix[::41],iy[::41]
    else:
        _,xy=projection(np.c_[g[:,0],.8+g[:,1]/1000,g[:,2],np.ones(len(g))])
        ix,iy=(xy-.5).T
    I,J=np.clip(np.rint(ix/4).astype(int),0,589),np.clip(np.rint(iy/4).astype(int),0,409)
    return (target[J,I]>0)&(other[J,I]<=target[J,I]+1e-5)


def sides(p):
    x, z = np.abs(p[:, 0]), np.abs(p[:, 2])
    return ((x>=1.27) | (z>=.635)) & (x<=1.32) & (z<=.685)


def strip(p, n, r, eye, M=3, N=64):
    # Four independent rail strips, negative X / positive X / negative Z / positive Z.
    # The X strip takes precedence at corners. Bilinear filtering stays in each strip.
    end = abs(p[:, 0])>=1.27
    x, z = p[:, 0], p[:, 2]
    K = np.where(end, x, z)
    T = np.where(end, z, x)
    E = np.where(end, eye[2], eye[0])
    L = np.where(end, .685, 1.32)
    K0 = np.where(end, 1.27, .635)
    y = .836594
    w = np.clip((1.18-eye[1])/.23, 0, 1)
    w = w*w*(3-2*w)
    f = lambda s: s/(1+w*abs(s))
    w0, w1 = f(-L-E), f(L-E)
    u = np.clip((abs(K)-K0)*M/.05, 0, M)
    v = np.clip((f(T-E)-w0)*N/(w1-w0), 0, N)
    i, j = np.minimum(u.astype(int), M-1), np.minimum(v.astype(int), N-1)

    def gain(q):
        return 1-w+w*dot(eye-q, eye-q)

    def corner(a, b):
        kn = np.sign(K)*(K0+(i+a)*(.05/M))
        q = w0+(j+b)*(w1-w0)/N
        tn = E+q/(1-w*abs(q))
        X, Z = np.where(end, kn, tn), np.where(end, tn, kn)
        grid = np.c_[X, np.full(len(X), y), Z]
        unique, index = np.unique(grid, axis=0, return_inverse=True)
        return (nodes(unique, eye, 8)*gain(unique)[:, None]).astype('f2').astype(float)[index.reshape(-1)]

    du, dv = (u-i)[:, None], (v-j)[:, None]
    c = ((1-du)*((1-dv)*corner(0, 0)+dv*corner(0, 1)) +
         du*((1-dv)*corner(1, 0)+dv*corner(1, 1)))
    p0 = p.copy()
    p0[:, 1] = y
    pred = evalField(c, n, r)/gain(p0)
    truth = exact(p, n, r, eye, 8)
    nv = np.maximum(.001, dot(n, unit(eye-p)))
    return abs(pred-truth)/(nv+np.sqrt(r**4+(1-r**4)*nv**2))


def directional(p, n, v, r, lights):
    d = lights-p[:, None]
    l = unit(d)
    h = unit(l+v[:, None])
    A = r[:, None]**4
    nv = np.maximum(.001, dot(n, v))
    m = np.maximum(0, dot(n[:, None], l))
    D = A/(np.float32(np.pi)*(1+(A-1)*np.maximum(0, dot(n[:, None], h))**2)**2)
    F = .012+.988*(1-np.maximum(0, dot(v[:, None], h)))**5
    w = (12.96944123374527/3.14159265)*m*l[:, :, 1]/dot(d, d)*(6.45159980621338/4)
    k = np.maximum(.001, m)
    g = w*D*F/(k+np.sqrt(A+(1-A)*k*k))
    scale = nv+np.sqrt(A[:, 0]+(1-A[:, 0])*nv**2)
    return w, g, scale


def anti(p, n, v, r):
    p, n, v, r = (x.astype('f') for x in (p, n, v, r))
    z = np.array([-.9525, -.3175, .3175, .9525], 'f')
    a = 1.27*n[:, 0:1]+n[:, 2:3]*z
    b = n[:, 1]*(3-p[:, 1])-dot(n[:, [0, 2]], p[:, [0, 2]])
    gate = (b[:, None]-abs(a)<-.0002).all(1)
    column = b-1.27*abs(n[:, 0])+.9525*abs(n[:, 2])<-.0002
    lights = np.array([(xx, 3, zz) for xx in [-1.27, 1.27] for zz in z], 'f')
    s = np.copysign(np.float32(1), a)
    four = np.stack([1.27*s, 3*np.ones_like(s), s*z], 2)
    w, g, scale = directional(p, n, v, r, lights)
    u, f, _ = directional(p, n, v, r, four)
    total = lambda x: x[:, ::2].sum(1)+x[:, 1::2].sum(1)
    norm = lambda x: x/np.maximum(x, 1e-6)
    dr = abs(total(g)-f.sum(1))/scale
    de = abs(norm(total(w))-norm(u.sum(1)))
    assert np.all((w>0).sum(1)[gate]==(u>0).sum(1)[gate])
    return gate, dict(active_histogram=np.bincount((w>0).sum(1), minlength=9).tolist(),
                      eligible=int(gate.sum()), single_column=int(column.sum()),
                      red_delta=float(dr[gate].max()), red_normalization_delta=float(de[gate].max()),
                      no_gate_delta=float(dr.max()), no_gate_over=int((dr>1e-4).sum()))


def report(err):
    return dict(count=len(err), peak=float(err.max()), p99=float(np.quantile(err,.99)),
                above=int((err>1e-4).sum()))


def archive(name, eye):
    key = name+'-geom.npy'
    assert hashlib.sha256((base/key).read_bytes()).hexdigest()==hashes[key]
    t = np.load(base/key, allow_pickle=False).astype(float)
    x, h, z, nx, ny, nz, r, lo, hi, nv, vy, near, lit, front, dist = t.T
    p = np.c_[x, .8+.001*h, z]
    n, v = unit(t[:, 3:6]), unit(eye-p)
    bed = (abs(h)<.02) & (abs(x)<=1.27) & (abs(z)<=.635)
    material = (ny>=.985) & (abs(r-.8)<=.05) & (1-ny+4*(r-.8)**2<=.015)
    view = (vy>=.05) & (nv>.00101)
    old = bed & material & view & (lit==0) & (dist>=.5)
    far = ~old & (near==0)
    approx = visible(t, name)
    cap = (near==0) & (abs(h-36.594)<.05) & sides(p) & view & (dist>=.4) & material
    gate, pairs = anti(p[far], n[far], v[far], r[far])
    pairs.update(visible_proxy=int((gate & approx[far]).sum()))
    q = lambda a: np.quantile(a,[0,.05,.5,.95,1]).tolist()
    counts = {}
    for k, scope in [('alone', ~old), ('visible_proxy', ~old & approx)]:
        use = scope & far
        counts[k] = dict(fallback=int(scope.sum()), far=int(use.sum()), near=int((scope & (near!=0)).sum()),
                         clamped=int((use & (nv<=.00101)).sum()), too_close=int((use & (dist<.5)).sum()),
                         bad_material=int((use & ~material).sum()), grazing=int((use & (vy<.05)).sum()),
                         bed_height=int((use & (abs(h)<.02)).sum()), rail_height=int((use & (abs(h-36.594)<.1)).sum()),
                         quantiles={qk:q(a[use]) for qk,a in dict(nv=nv,vy=vy,ny=ny,rough=r,h_mm=h).items()})
    bars = dict(eligible=int(cap.sum()), with_distance_half=int((cap & (dist>=.5)).sum()),
                visible_proxy=int((cap & approx).sum()), width_nodes={})
    for m in [1,2,3]:
        bars['width_nodes'][str(m+1)] = report(strip(p[cap], n[cap], r[cap], eye, M=m))
    return dict(samples=len(t), visible_proxy=int(approx.sum()), counts=counts, antipodal=pairs, strips=bars)


def challenge(eye,seed=129,cap=.015,m=20480):
 rng=np.random.default_rng(seed)
 keys=rng.integers(4,size=m)
 nx=keys<2
 L=np.where(nx,.685,1.32)
 T=rng.uniform(-1,1,m)*L
 K=(np.where(nx,1.27,.635)+rng.uniform(0,.05,m))*np.where(keys%2==0,-1,1)
 p=np.c_[np.where(nx,K,T),.836594+rng.uniform(-.00005,.00005,m),np.where(nx,T,K)]
 v=unit(eye-p);d=np.linalg.norm(eye-p,axis=1)
 phi=rng.uniform(-np.pi,np.pi,m)
 dr=rng.uniform(-1,1,m)*min(.05,np.sqrt(cap/4))
 y=1-cap+4*dr**2
 n=np.c_[np.sqrt(1-y*y)*np.cos(phi),y,np.sqrt(1-y*y)*np.sin(phi)]
 r=.8+dr
 valid=(v[:,1]>=.05)&(d>=.4)&(dot(n,v)>.001)
 p,n,r=p[valid],n[valid],r[valid]
 return p,n,r


def stress():
    tests = {}
    for name, eye in list(eyes.items())+[('long',np.array([.25,.922,-1.12])), ('short',np.array([-1.714,.925,-.32]))]:
        p, n, r = challenge(eye)
        tests[name] = report(strip(p, n, r, eye))
    worst = dict(peak=0)
    for cy in [.88,.9,1.,1.08,1.16,1.22]:
        for cx in [0,1,1.27,1.65]:
            for cz in [-.92,-.65,-.45,0]:
                eye = np.array([cx,cy,cz])
                p, n, r = challenge(eye, m=4096)
                if not len(p):
                    continue
                err = strip(p, n, r, eye)
                if err.max()>worst['peak']:
                    k = err.argmax()
                    worst = dict(peak=float(err[k]), eye=eye.tolist(), sample=np.r_[p[k],n[k],r[k]].tolist())
    return dict(material_boundary=tests, worst_of_96_eyes=worst)


if __name__ == '__main__':
    out = dict(source=str(base), guard='Far only. Rail centre .836594 m, +-50 micrometres. Eye distance >=.4. Original material and view gates.',
               limitations=[
                   'Standalone half geometry, every 41st full pixel. Approximate path membership from rounded inputs.',
                   'CPU depth stride 4, nearest centre, seven opaque subsets, fp coordinates reprojected. No actual joint visibility counts.',
                   'Far fallback quantiles min, p5, median, p95, max. Gate failures overlap. Antipodal normalization is a ratio, not E.',
                   'Rail uses analytic series, half nodes, exact bilinear arithmetic. No GPU timing, interpolation hardware, temporal or perceptual test.'
               ],
               views={k:archive(k,v) for k,v in eyes.items()}, synthetic=stress())
    print(json.dumps(out, indent=2, allow_nan=False))
