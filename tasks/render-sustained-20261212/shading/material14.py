"""Audit archived W27 captures on CPU from repository root. No app, GPU or service calls."""
from pathlib import Path
import json, hashlib
import numpy as np

if not __debug__:
    raise RuntimeError("Assertions required")
root = Path("tasks/render-sustained-20261212")
ev = Path("output/local-test-runs/fc4d9e59b9114b3593dfeb3023dd525f/evidence")
def sha(b): return hashlib.sha256(b).hexdigest()
manifest = json.loads((ev.parent/"run.json").read_bytes())["evidence_sha256"]
for file in ["W.metal","levels.json","main.swift"]:
    assert sha((ev/file).read_bytes()) == manifest[file]
levels = json.loads((ev/"levels.json").read_bytes())
assert len(levels) == 12
decoder = (root/"w27/map_capture.py").read_text().split("passes=[")[0]
env = {}
exec(decoder, env)
def texture(k,j):
    key = f"MTLTexture-{k}-0-mipmap{j}-slice0"
    path = env["trace"]/key
    data = env["read"](path) if path.is_file() else env["block"](key.encode())
    assert data[:8] == b"erutpac\x00"
    h,w = (64,128) if k==136 else (2048>>j,)*2
    return np.frombuffer(data,dtype=np.uint8,count=4*h*w,offset=256).reshape(h,w,4)
def merged(j):
    a,b = texture(142,j),texture(139,j)
    c = a.copy()
    c[:,:,3] = b[:,:,0]
    assert c.nbytes == levels[j]["size"]
    assert [sha(z.tobytes()) for z in [a,b,c]] == levels[j]["sha"]
    return c

def audit(c):
    raw = c.reshape(-1,4)
    keys = raw.view("<u4").reshape(-1)
    distinct = np.unique(keys)
    n = len(distinct)
    rows = distinct.view('u1').reshape(-1,4)
    result = dict(texels=len(keys),distinct=n,bits=(n-1).bit_length(),
                  lo=raw.min(0).tolist(),hi=raw.max(0).tolist())
    # A nonzero determinant of four differences rules out any 3-scalar
    # affine decode. For small degenerate levels evaluate all distinct tuples.
    basis = [raw[0].astype(np.int64)]
    for sample in raw[1:]:
        v = sample.astype(np.int64)
        if np.linalg.matrix_rank(np.array(basis[1:]+[v])-basis[0]) == len(basis):
            basis.append(v)
            if len(basis)==5:
                break
    result['affineRank'] = len(basis)-1
    if len(basis)==5:
        from itertools import permutations
        d = np.array(basis[1:])-basis[0]
        determinant = sum((-1)**sum(p[i]>p[j] for i in range(4) for j in range(i+1,4))*
                          int(np.prod(d[np.arange(4),p])) for p in permutations(range(4)))
        assert determinant != 0
        result.update(witness=np.array(basis).tolist(),det=determinant)
    else:
        assert np.linalg.matrix_rank(rows.astype(float)-basis[0])==len(basis)-1
    loss = {}
    for axis,name in enumerate("XYZA"):
        mask = np.uint32(0xffffffff ^ (255<<(8*axis)))
        reduced = distinct & mask
        order = np.argsort(reduced,kind='stable')
        a = reduced[order]
        same = np.flatnonzero(a[1:]==a[:-1])
        pair = rows[order[same[0]:same[0]+2]].tolist() if len(same) else []
        loss[name] = dict(excess=len(same),collision=pair)
    result["omit"] = loss
    return result

def rectangle(a):
    # Longest contiguous run per row interval. Inclusive texel bounds.
    best=(0,None)
    for lo in range(a.shape[0]):
        cols=np.ones(a.shape[1],bool)
        for hi in range(lo,a.shape[0]):
            cols &= a[hi]==255
            if not cols.any(): break
            edges=np.diff(np.r_[0,cols,0])
            for l,r in zip(np.where(edges==1)[0],np.where(edges==-1)[0]):
                area=(hi-lo+1)*(r-l)
                if area>best[0]: best=int(area),[int(l),lo,int(r)-1,hi]
    return best

def visibility(ao,rect):
    # Reuse authenticated W27 depth proxy and its analytic UV Jacobian.
    text=(root/'factor/depth.py').read_text().split("result = dict(columns=")[0]
    assert text.count('return eig[:,0]/')==1
    g={}
    exec(text.split('return eig[:,0]/')[0]+'return eig*2048\n',g)
    ref=json.loads((root/'factor/depth.json').read_bytes())
    depth,uv_derivative,t,world,cloth,rows=[g[k] for k in ('depth','anisotropy','triangles','world','cloth','rows')]
    assert g['W']==2360 and g['H']==1640 and g['S']==4
    out={}
    for name in ('base','low','first56'):
        row=ref['poses'][name]
        inv=np.array(row['camera'])
        f=820*row['projectionY']
        def project(points):
            view=points@np.linalg.inv(inv).T
            assert view[:,2].max()<0
            q=-1/view[:,2]
            return q,np.c_[1180+f*q*view[:,0],820-f*q*view[:,1]]
        q,xy=project(cloth)
        near,prim=depth(q,xy,t[404])
        qo,xyo=project(world)
        other=np.maximum.reduce([depth(qo,xyo,t[k],cull==2)[0] for _,k,_,cull,_ in rows if k!=404])
        keep=(near>0)&(other<=near+1.e-5)
        if name!='first56':
            path = g["zones"]/(name+"-zones.npz")
            assert sha(path.read_bytes())==ref['provenance'][str(path)]
            keep &= np.load(path)['counts'][::4,::4,0]==4
        assert keep.sum()==row['cases']['all']['remaining']
        y,x=np.nonzero(keep)
        screen=np.c_[4*x+.5,4*y+.5]
        major,minor=uv_derivative(q,xy,t[404],prim[keep],screen).T
        lod=np.clip(np.log2(np.maximum(1,np.maximum(minor,major/16))),0,11)
        ray=np.c_[(screen[:,0]-1180)/f,(820-screen[:,1])/f,-np.ones(len(x))]
        p=inv[:3,3]+(ray@inv[:3,:3].T)/near[keep,None]
        assert np.max(abs(project(np.c_[p,np.ones(len(p))])[1]-screen))<1.e-5
        use=abs(p[:,1]-.8)<.0005
        uv=(p[:,[0,2]]+[1.27,.635])/[2.54,1.27]
        texel=uv*[128,64]-.5
        # Half-texel extra inward margin on top of the centre-to-centre domain.
        safe=use & (texel>=np.array(rect[:2])+.5).all(1)&(texel<=np.array(rect[2:])-.5).all(1)
        i,j=np.floor(texel).astype(int).T
        white=use.copy()
        for dx in (0,1):
            for dy in (0,1):
                white &= ao[(j+dy).clip(0,63),(i+dx).clip(0,127)]==255
        assert not (safe & ~white).any()
        out[name]=dict(visible=len(x),aoReads=int(use.sum()),whiteSupports=int(white.sum()),
            rectangleSkips=int(safe.sum()),skipFraction=round(float(safe.sum()/use.sum()),6),
            lodFloor=np.bincount(lod.astype(int),minlength=12).tolist(),
            lodPercentiles=np.percentile(lod,[0,50,95,100]).round(4).tolist())
    return out

def main():
    ao=texture(136,0)[:,:,0]
    assert sha(ao.tobytes())=="5a574ec2ca8babb3ee121a79de970dcf0e4003edec824415ca0f5f5e03a9a391"
    area,rect=rectangle(ao)
    x,y,r,b=rect
    assert (ao[y:b+1,x:r+1]==255).all()
    out=dict(evidence=str(ev),source={k:manifest[k] for k in ['W.metal','levels.json','main.swift']},
        mip=[audit(merged(j)) for j in range(12)],
        ao=dict(shaRed=sha(ao.tobytes()),white=int((ao==255).sum()),area=area,
            inclusiveXY=rect,guardUV=[(x+1)/128,(y+1)/64,r/128,b/64]),
        poses=visibility(ao,rect),
        limits=["RGB are normal XYZ bytes, A roughness. Excess = distinct full tuples minus distinct retained triples.",
          "Same depth proxy and views as factor/depth.json. No ball depth. Counts are sampled centres, not GPU transactions.",
          "LOD proxy = clamp(log2(max(minor,major/16)),0,11) on analytic UV Jacobian in texels/pixel. Not Metal-selected LOD.",
          "AO x,z in metres, Y up at 0.8. AO sampler is linear clamp, no mip. Extra half-texel guard inward from white texel centres."])
    print(json.dumps(out,indent=2))

if __name__=="__main__":
    main()
