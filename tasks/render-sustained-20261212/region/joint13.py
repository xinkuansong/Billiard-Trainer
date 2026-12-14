"""CPU-only. At repo root run python3 -B tasks/render-sustained-20261212/region/joint13.py.
Frozen camera/material inputs. Field interpolation is mathematical after half storage.
Discrete transmittance includes every original direction and applicable ball in slot order.
"""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np

task = Path('tasks/render-sustained-20261212')
sys.path[:0] = [str(task/k) for k in ('factor','adaptive','visibility')]
from gloss import area, buf, dot, eyes, lamps, pi, root, scenes, unit, visibility
from kernel11 import cone
from rational import basis, exact
geo = Path('output/local-test-runs/f2025482c6d0468f94606321e285454f/evidence')
checks = json.loads((geo.parent/'run.json').read_bytes())['evidence_sha256']
X, Z = lamps(True)[::8,0].astype(float), lamps(True)[:8,2].astype(float)
panel = np.tile([-.635, .635], 8)
t4 = np.array([-3., -1., 1., 3.])
continuous, discrete = [np.array(json.loads((task/path).read_bytes())['3']['coeff'])
                        for path in ['visibility/rational.json','angular/block.json']]
H = {}
exec((task/'angular/grazing.py').read_text().split('def stress(')[0], H)
r13 = dict(np=np)
src = (task/'region/run13.py').read_text()
exec(src[src.index('def inputs('):src.index('def stream13(')], r13)
frames = r13['inputs']()
moment = (task/'region/moment13.py').read_text()
exec(moment[moment.index('def cards('):moment.index('def load13(')], r13)
cards = r13['cards']()
eyes = {**eyes,'low':np.array([-1.72,.909,-.31]), 'fp':np.array([-1.9557025,.95290905,-.4597053])}


def read(name):
    raw = (geo/name).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==checks[name]
    return raw


def measured():
    for key in ['low','fp']:
        read(key+'-geom.npy')
        t = np.load(geo/(key+'-geom.npy'), allow_pickle=False).astype(float)
        x,h,z,nx,ny,nz,r,lo,hi,nv,vy,near,lit,front,dist = t.T
        valid = ((abs(h)<.02) & (abs(x)<=1.27) & (abs(z)<=.635) & (ny>=.985)
                 & (abs(r-.8)<=.05) & (1-ny+4*(r-.8)**2<=.015)
                 & (vy>=.05) & (nv>.00101) & (dist>=.5))
        p = np.c_[x, .8+.001*h, z][valid]
        n, v, r = unit(t[valid,3:6]), unit(eyes[key]-p), r[valid]
        balls = np.frombuffer(read('balls.bin'), '<f4').reshape(-1,4)
        cases = [('archive',balls),('five13',frames[0]),('three13',frames[12]),
                 ('four_moment',cards[0]),('sixteen_moment',cards[12])]
        for f in ['entry','rolling']:
            cases.append((f,np.array(json.loads((task/'workload'/(f+'.json')).read_text())['balls'])[12]))
        for tag, b in cases:
            mask = np.zeros(len(p), int)
            for j,(a,bz,y,w) in enumerate(b.astype(float)):
                if w<=0:
                    continue
                top = y+.028575
                rad = .028575+top/(2.2-top)*(np.hypot(a,bz)+3.093134633)
                mask[(p[:,0]-a)**2+(p[:,2]-bz)**2<=rad*rad] |= 1<<j
            i = cone(p,mask,b)
            yield key+'_'+tag, (p[i],n[i],v[i],r[i],b,mask[i],eyes[key])
    for name,x,k,bed,_,y in scenes():
        b = np.frombuffer(buf(root/name/'balls.bin'),'<f4').reshape(-1,4)
        mask = y[:,7].astype(int)
        p,n,v,r = x[:,:3],unit(x[:,4:7]),unit(x[:,8:11]),x[:,11]
        i = (bed & (abs(p[:,1]-.8)<2e-5) & (abs(p[:,0])<=1.27) & (abs(p[:,2])<=.635)
             & (n[:,1]>=.985) & (abs(r-.8)<=.05) & (v[:,1]>=.05) & (dot(n,v)>.001)
             & (np.linalg.norm(eyes[name]-p,axis=1)>=.5) & (1-n[:,1]+4*(r-.8)**2<=.015) & (y[:,3]==1))
        ix = np.flatnonzero(i)
        ix = ix[cone(p[ix],mask[ix],b)]
        yield name, (p[ix],n[ix],v[ix],r[ix],b,mask[ix],eyes[name])


def stress(eye,seed=3,m=6144,cap=.015,lift=False):
    rng = np.random.default_rng(seed)
    xz = rng.uniform([-1.235,-.60],[1.235,.60],(m,2))
    p = np.c_[xz[:,0],np.full(m,.8),xz[:,1]]
    v,d = unit(eye-p),np.linalg.norm(eye-p,axis=1)
    phi = rng.uniform(-np.pi,np.pi,m)
    dr = rng.uniform(-1,1,m)*min(.05,np.sqrt(cap/4))
    y = 1-cap+4*dr**2
    n = np.c_[np.sqrt(1-y*y)*np.cos(phi),y,np.sqrt(1-y*y)*np.sin(phi)]
    active = (v[:,1]>=.05) & (d>=.5) & (dot(n,v)>.001)
    ray = lamps(True)[rng.integers(64,size=m)]-p
    pos = p+(rng.uniform(.028575,.21,m)[:,None] if lift else .028575)/2.2*ray
    k = rng.uniform(0,2*np.pi,m)
    off = rng.uniform(0,.04,m)
    pos[:,0] += off*np.cos(k)
    pos[:,2] += off*np.sin(k)
    active &= (abs(pos[:,0])<1.24) & (abs(pos[:,2])<.605)
    return p[active], n[active], v[active], .8+dr[active], pos[active], None, eye


def synthetic_vis(p,l,r2,pos):
    c = pos[:,None]-p
    t = dot(c,l)
    f = np.maximum(1e-6,np.sqrt(area/(32*pi))*t/np.sqrt(r2))
    d = np.sqrt(np.maximum(0,dot(c,c)-t*t))
    u = np.clip((d-.028575+f)/(2*f),0,1)
    return np.where((t>0)&(t*t<r2),u*u*(3-2*u),1)


def model(p,n,v,r,balls,mask,eye):
    d = lamps(True)-p[:,None]
    l, r2 = unit(d), dot(d,d)
    vis = (visibility(p[:,None],l,r2,mask,balls) if mask is not None
           else synthetic_vis(p[:,None],l,r2,balls))
    A, N = r**4, np.maximum(.001,dot(n,v))
    view = N+np.sqrt(A+(1-A)*N*N)
    w = (12.96944123374527/pi)*(area/32)*np.maximum(0,dot(n[:,None],l))*l[:,:,1]/r2

    def g(light):
        h = unit(light+v[:,None])
        m = np.maximum(.001,dot(n[:,None],light))
        b = np.maximum(0,dot(n[:,None],h))
        F = .012+.988*(1-np.maximum(0,dot(h,v[:,None])))**5
        return A[:,None]/pi*F/(1+(A[:,None]-1)*b*b)**2/(m+np.sqrt(A[:,None]+(1-A[:,None])*m*m))/view[:,None]

    def at(x,z):
        y = 3-p[:,1:2]+np.zeros_like(z)
        return g(unit(np.stack([x-p[:,0:1],y,z-p[:,2:3]],2)))

    # Reference and R both keep every visibility and weight. Only R needs the unblocked field.
    a = w*(1-vis)
    spec = g(l)
    truth = (w*vis*spec).sum(1)
    loss = (a*spec).sum(1)
    S0 = H['evalField'](H['sample'](p,eye,64),n,r)/view
    seen = (vis>0).any(1)
    restore = lambda amount: np.maximum(0,S0-amount)*seen
    # Sums by panel commute with the scalar diffuse mass. Preserve the original fitted denominator.
    x,y,z = p.T
    def approx(C):
        U = basis(x,z,3)@C
        return dot(U[:,:3]*np.c_[x,np.ones_like(x),z],n)/U[:,3]
    mass = a.reshape(-1,16,4).sum(2)
    E = approx(continuous)*np.clip(1-mass.sum(1)/approx(discrete),0,1)*seen
    Eref = dot(n,exact(x,z,y))*(w*vis).sum(1)/w.sum(1)

    # Negative control, one pair per X column preserving the first two Z moments.
    c = a.reshape(-1,8,8)
    total = c.sum(2)
    prob = c/np.maximum(1e-10,total[:,:,None])
    mean = prob@Z
    sd = np.sqrt(np.maximum(0,prob@(Z*Z)-mean*mean))
    whole = (.5*total*(at(X,mean-sd)+at(X,mean+sd))).sum(1)

    # For each of the two half panels on this column, preserve mass and first two or three moments.
    u = a.reshape(-1,16,4)/np.maximum(1e-12,mass[:,:,None])
    mu = u@t4
    var = np.maximum(0,1+8*(u[:,:,0]+u[:,:,3])-mu*mu)
    skew = u@(t4**3)-mu**3-3*mu*var
    k = np.clip(skew/(2*np.maximum(var,1e-5)),-3,3)
    def pairs_at(shift, limit=False):
        width = np.sqrt(var+shift*shift)
        alpha = shift/np.maximum(1e-6,width)
        t = mu+shift
        lo,hi = t-width,t+width
        if limit:
            lo,hi = np.clip(lo,-3,3),np.clip(hi,-3,3)
        minus = at(np.repeat(X,2),panel+.15875*lo)
        plus = at(np.repeat(X,2),panel+.15875*hi)
        return (.5*mass*((1+alpha)*minus+(1-alpha)*plus)).sum(1)
    two, three = pairs_at(0), pairs_at(k, True)
    count = (a.reshape(-1,32,2)>0).any(2).sum(1)
    count2 = (mass>0).sum(1)
    # Candidate gate is based on pre-shading material and geometry only.
    guarded = (r>=.78) & (v[:,1]>=.08)
    terms = dict(diffuse=abs(E-Eref), baseline=abs(truth-restore(loss)), full_column=abs(truth-restore(whole)),
                 two_loss=abs(two-loss), two=abs(truth-restore(two)), three=abs(truth-restore(three)))
    return terms, count, count2, guarded


def report(rows, points, synthetic=False):
    p,n,v,r,balls,mask,eye = rows
    if not len(p):
        return dict(points=0)
    terms, original, candidate, guarded = model(*rows)
    def summary(q):
        if not q.any():
            return dict(points=0)
        return dict(points=int(q.sum()), original_pairs=int(original[q].sum()), candidate_pairs=int(candidate[q].sum()),
                    peaks={key:float(vals[q].max()) for key,vals in terms.items()},
                    over={key:int((vals[q]>1e-4).sum()) for key,vals in terms.items()})
    if synthetic:
        i = terms['two'].argmax()
        points.append(dict(error=float(terms['two'][i]),eye=eye.tolist(),p=p[i].tolist(),n=n[i].tolist(),
                           rough=float(r[i]),ball=balls[i].tolist(),three=float(terms['three'][i])))
    return dict(all=summary(np.ones(len(p),bool)),guarded=summary(guarded))


if __name__=='__main__':
    examples = []
    old = {key:report(args,examples) for key,args in measured()}
    tests = {}
    for label,eye in [('low',eyes['low']),('fp',eyes['fp']),('oblique',np.array([-1.885,.907,-.41]))]:
        for seed in [3,6,991]:
            args = stress(eye,seed,lift=seed==991)
            tests[label+str(seed)] = report(args,examples,True)
    def totals(rows):
        used = [r for r in rows.values() if 'all' in r]
        allold = sum(z['all']['original_pairs'] for z in used)
        allnew = sum(z['all']['candidate_pairs'] for z in used)
        saved = sum(z['guarded']['original_pairs']-z['guarded']['candidate_pairs'] for z in used)
        return dict(points=sum(z['all']['points'] for z in used),
                    guarded_points=sum(z['guarded']['points'] for z in used),
                    original_pairs=allold, all_candidate_pairs=allnew, guarded_candidate_pairs=allold-saved,
                    peaks={k:max(z['all']['peaks'][k] for z in used) for k in used[0]['all']['peaks']},
                    guarded_peaks={k:max(z['guarded']['peaks'][k] for z in used) for k in used[0]['all']['peaks']},
                    over={k:sum(z['all']['over'][k] for z in used) for k in used[0]['all']['over']})
    out = dict(summary=dict(archive=totals(old),stress=totals(tests)),
               inputs=dict(geometry=str(geo),frames13_sha256=hashlib.sha256(frames.tobytes()).hexdigest(),
                           cards_sha256=hashlib.sha256(cards.tobytes()).hexdigest()),
               caveats=['Old B3 and every 41st full half-precision geometry sample at frozen low/fp views.',
                        'Sparse positions are reused or recombined at these views. No motion capture or depth rejection.',
                        'Old third-order field rebuilt in double with half nodes. Not GPU precision or timings.',
                        'Pair counts ignore SIMD divergence and added work. Outside the guarded subset keep R.'],
               archive=old,stress=tests,counterexamples=examples)
    print(json.dumps(out,indent=2,allow_nan=False))
