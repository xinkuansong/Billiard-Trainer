"""Read-only W27 geometry and twelfth-batch inputs. No rendering or timing.
Run python3 -B tasks/render-sustained-20261212/region/proof13.py from the repo root.

Proof domain: all active balls are finite and on the bed; p is the same world
coordinate as W. The original shadowPossible is the union of inclusive XZ
disks, independent of Y. A cell is guaranteed clear if each disk is separated
from its closed XZ rectangle. Expand disks by 1 mm before classification.
For occupied cells keep W, including belowBed's wider secondary mask.
AO, material derivatives and the full far lighting are never culled.
"""
from pathlib import Path
import hashlib
import json
import numpy as np

here = Path(__file__).resolve().parent
task = here.parent
archive = task/'workload'
W_SHA = 'e5947bae499bca6724cfff2cd12f8455d0fb4080fa28cc1b9997db29315c16a1'
RUNS = [('entry','first'), ('rolling','second'), ('window','third'), ('sight','rail')]
ORIGIN = np.array([-2., -1.])
R = .028575
EXT = 3.0931346330254206
PAD = .001

# Import the archived decoder up to, but excluding, its reporting and file IO.
geo = {}
exec((task/'factor/depth.py').read_text().split('def anisotropy')[0], geo)
world, cloth, triangles, depth, rows, cam, low = map(
    geo.get, ['world','cloth','triangles','depth','rows','cam','low'])


def source(job, name):
    folder = Path('output/local-test-runs')/job
    data = (folder/'evidence'/name).read_bytes()
    digest = json.loads((folder/'run.json').read_bytes())['evidence_sha256'][name]
    assert hashlib.sha256(data).hexdigest() == digest
    return data


def balls(tag, run):
    job = json.loads((archive/(run+'.json')).read_bytes())['job']
    w = source(job, 'W.metal')
    assert hashlib.sha256(w).hexdigest() == W_SHA
    assert w.count(b'shadowPossible=shadowPossible || top>=2.2 || dot(offset,offset)<=bound*bound;') == 16
    assert b'if(shadowPossible) {\nbool belowBed=p.y<0.8;' in w
    assert b'uint row=shadowPossible?5u:0u;' in w
    assert b'frame<12 ? State("edge",0).camera:State("edge",0).camera' in source(job,'main.swift')
    data = source(job,'frames.bin')
    fixture = json.loads((archive/(tag+'.json')).read_bytes())
    assert np.array(fixture['balls'],'<f4').tobytes() == data
    return np.frombuffer(data,'<f4').reshape(24,16,4), job


def projected(i):
    # Approximate the low camera from the recorded look-at and yaw. The only
    # use of depth is the coverage denominator. No view enters the proof.
    angle = (i-5.5)*.033
    s, c = np.sin(angle), np.cos(angle)
    inv = np.array([[c,0,s,0],[0,1,0,0],[-s,0,c,0],[0,0,0,1]])@low
    pf = cam[2,1,1]
    def project(points):
        t = points@np.linalg.inv(inv).T
        q = -1/t[:,2]
        assert q.min() > 0
        return q, np.c_[1180+820*pf*q*t[:,0],820-820*pf*q*t[:,1]]
    q, xy = project(cloth)
    target, prim = depth(q,xy,triangles[404])
    q, xy = project(world)
    other = np.maximum.reduce([depth(q,xy,triangles[k],cull==2)[0]
                               for _,k,_,cull,_ in rows if k != 404])
    valid = (target > 0) & (other <= target+1e-5)
    y, x = np.where(valid)
    ray = np.c_[(4*x+.5-1180)/(820*pf),(820-4*y-.5)/(820*pf),-np.ones(len(y))]
    p = inv[:3,3]+(ray@inv[:3,:3].T)/target[valid,None]
    return p.astype('f'), prim[valid]


def disk_radius(c):
    top = c[:,2]+R
    return R+top/np.maximum(.01,2.2-top)*(np.sqrt(c[:,0]**2+c[:,1]**2)+EXT)


def allowed(b):
    c = b[b[:,3] > 0]
    return (len(b) <= 16 and np.isfinite(b).all() and
            (abs(c[:,:2]) <= [1.27,.635]).all() and (abs(c[:,2]-R) <= .00001).all())


def masks(b, scale):
    # Two UInt16 interval arrays. Separately construct one-bit cell sets
    # using a fixed square and disk/row intersections for comparison.
    assert allowed(b)
    nx, nz = 4*scale, 2*scale
    xx = np.zeros(nx,'u2')
    zz = np.zeros(nz,'u2')
    square = np.zeros((nz,nx),bool)
    circle = np.zeros_like(square)
    for j in np.flatnonzero(b[:,3] > 0):
        a = b[j,:2].astype(float)-ORIGIN
        r = float(disk_radius(b[j:j+1].astype(float))[0])+PAD
        assert r < .151
        bit = 1 << int(j)
        lo, hi = np.floor((a+np.array([[-1],[1]])*.151)*scale).astype(int)
        square[lo[1]:hi[1]+1, lo[0]:hi[0]+1] = True
        lo, hi = np.floor((a+np.array([[-1],[1]])*r)*scale).astype(int)
        xx[lo[0]:hi[0]+1] |= bit
        zz[lo[1]:hi[1]+1] |= bit
        for z in range(lo[1], hi[1]+1):
            dz = max(0., z/scale-a[1], a[1]-(z+1)/scale)
            dx = np.sqrt(max(0., r*r-dz*dz))
            first, last = np.floor((a[0]+np.array([-dx,dx]))*scale).astype(int)
            circle[z,first:last+1] = True
    return xx, zz, square, np.packbits(circle,axis=1,bitorder='little')


def cells(p, scale):
    ij = np.floor((p[:,[0,2]]-ORIGIN.astype('f'))*scale).astype(int)
    assert (ij >= 0).all() and (ij < [4*scale,2*scale]).all()
    return ij.T


def test(p, prim, b):
    active = b[b[:,3] > 0]
    px, pz = p[:,0], p[:,2]
    ids = np.unique(prim)
    verts = cloth[triangles[404][ids]][:,:,[0,2]]
    lo, hi = verts.min(1), verts.max(1)
    box = np.zeros(len(triangles[404]),bool)
    corners = box.copy()
    exact = np.zeros(len(p),'u2')
    for j in np.flatnonzero(b[:,3] > 0):
        center = b[j,:2]
        r = disk_radius(b[j:j+1])[0]
        hit = (px-center[0])**2+(pz-center[1])**2 <= r*r
        exact[hit] |= 1 << int(j)
        box[ids] |= (np.maximum(0,np.maximum(lo-center,center-hi))**2).sum(1) <= (r+PAD)**2
        corners[ids] |= ((verts-center)**2).sum(2).min(1) <= (r+PAD)**2
    far = exact == 0
    assert not (~far & ~box[prim]).any()
    below = p[:,1] < .7995
    out = dict(total=len(p), far=int(far.sum()), below=int(below.sum()),
               belowFar=int((far & below).sum()), triangleBoxFar=int((~box[prim]).sum()),
               vertexOnlyMisses=int((~far & ~corners[prim]).sum()),
               activeChecks=len(p)*len(active))
    for scale in (16,32):
        x,z = cells(p,scale)
        xx,zz,square,packed = masks(b,scale)
        axis = xx[x] & zz[z]
        row = packed[z,x//8] & (1 << (x%8))
        assert not (exact & ~axis).any()
        assert not ((~far) & ((row == 0) | ~square[z,x])).any()
        out.update({f'fixed{scale}':int((~square[z,x]).sum()),
                    f'axis{scale}':int((axis == 0).sum()),
                    f'row{scale}':int((row == 0).sum()),
                    f'candidateChecks{scale}':int(np.unpackbits(axis.view('u1')).sum())})
    return out


def guards():
    # Test analytic domain limits, zero opacity and height/opacity transitions.
    worst = float(disk_radius(np.array([[1.27,.635,R+.00001,1.]]))[0])
    assert worst < .149
    probe = np.array([[0.,0.,R,.0001]],'f')
    assert masks(probe,16)[3].any()
    probe[0,3] = 0
    assert not masks(probe,16)[3].any()
    probe[0,3] = .85
    for height in (.11, 2.2-R, np.nan):
        probe[0,2] = height
        assert not allowed(probe)
    # A wider secondary mask is never a reason to declare the far tier near.
    return dict(maxNominalRadius=worst, fixedMargin=.151-worst, failClosed=True)


def main():
    inputs = {tag: balls(tag,run) for tag,run in RUNS}
    output = dict(Wsha=W_SHA, guards=guards(), bounds=[cloth.min(0)[:3].tolist(),cloth.max(0)[:3].tolist()],
        triangles=len(triangles[404]),
        assumptions='XZ tests only. Coverage uses W27 #404 + seven depth draws, nominal low pose with 12 yaws, stride 4 centers, no MSAA, balls as blockers of light only. No timing. Any mismatch or out-of-grid lookup uses W.',
        counts='Sums over each 12-frame segment. Far counts are certified rejections on the proxy samples. candidateChecks counts slot bits before original radius verification, excluding contact AO and below-bed secondary slots.',
        bytesPerFrame={'fixed16':256,'row16':256,'axis16':192,'row32':1024,'axis32':384},
        jobs={tag:job for tag,(_,job) in inputs.items()}, segments={})
    for i in range(12):
        p, prim = projected(i)
        for tag,(data,_) in inputs.items():
            for phase in (0,1):
                b = data[i+12*phase]
                key = tag+str(phase)
                rec = output['segments'].setdefault(key,dict(active=int((b[:,3]>0).sum()),frames=[]))
                rec['frames'].append(test(p,prim,b))
    for rec in output['segments'].values():
        frames = rec['frames']
        rec['sums'] = sums = {k:sum(r[k] for r in frames) for k in frames[0]}
        rec['fractionOfSamples'] = {k:sums[k]/sums['total'] for k in
            ('far','triangleBoxFar','vertexOnlyMisses','fixed16','axis16','row16','row32','axis32')}
        rec['fractionOfActiveChecks'] = {str(s):sums[f'candidateChecks{s}']/sums['activeChecks']
                                          for s in (16,32)}
    (here/'proof13.json').write_text(json.dumps(output, indent=2,allow_nan=False)+'\n')


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('requires assertions')
    main()
