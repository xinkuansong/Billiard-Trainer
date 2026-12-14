"""Offline only. Run from repository root with NumPy, two pinned archive layouts."""
from pathlib import Path
import contextlib, io, numpy as np, hashlib, json, struct
if not __debug__: raise RuntimeError("assertions required")
base=Path("tasks/render-sustained-20261212")
reader=(base/"shading/native14.py").read_text()
needle="        out.append("
assert reader.count(needle)==1
capture=[]
with contextlib.redirect_stdout(io.StringIO()):
    exec(reader.replace(needle,'''        capture.append((host,lib,source,{k:maps[bindings[k]] for k in names}))
'''+needle))
assert len(capture)==6
def digest(a): return hashlib.sha256(a.tobytes()).hexdigest()
def texels(host,h,mips,faces,size,fmt):
    records0,lookup,desc=(mac.res,mac.block,mac.textures) if host=="Mac" else (res,block,textures)
    b=lookup(desc[h])
    assert [u(b,j) for j in (8,16,24,32,48,56)]==[5 if faces==6 else 2,fmt,size,size,mips,1]
    rows={}
    for _,t,s,d in records0:
        if t!=-10236 or u(d)!=h: continue
        mip,face=u(d,56),u(d,64)
        key=name(d,72)
        assert key.endswith(f"-0-mipmap{mip}-slice{face}".encode())
        width=size>>mip
        stride=width*(8 if fmt==115 else 4)
        assert u(d,32)==u(d,40)==width and u(d,len(d)-24)==stride
        assert u(d,len(d)-16)==width*stride
        if host=="Mac":
            blob=mac.get(key.decode()) if 'routes.gputrace/'+key.decode() in mac.z.namelist() else lookup(key)
            if blob.startswith(b'MTLTexture-'):
                assert blob.rsplit(b'slice',1)[0]==key.rsplit(b'slice',1)[0]
                blob=mac.get(blob.decode())
        else:
            fn=trace/key.decode()
            blob=fn.read_bytes() if fn.is_file() else lookup(key)
        assert blob[:8]==b'erutpac\0' and (mip,face) not in rows
        rows[mip,face]=np.frombuffer(blob,'<f2' if fmt==115 else 'u1',count=width*width*4,offset=256).reshape(width,width,4)
    assert len(rows)==mips*faces
    return [np.stack([rows[m,f] for f in range(faces)]) for m in range(mips)]

summary={}
saved=[]
for host0 in ["W27","Mac"]:
    group=[v for v in capture if v[0]==host0]
    maps0=group[0][-1]
    for _,lib0,src,mapping in group:
        assert mapping==maps0
        for token in ["#define USE_PBR_DOMINANT_DIRECTION 1","_surface.diffuse.rgb=float3(0.0);","_surface.metalness=1.0;",
                      "pbr.NoV = abs(dot(n, v))","pbr.reflectance * specularDFG.r + specularDFG.g",
                      "roughness * float(specularLD.get_num_mip_levels() - 1)","pbr.probeReflectance * LD * surface.ambientOcclusion * environmentIntensity",
                      "dfdx(N)","dfdy(N)","half filteredAlphaSquared = saturate(alpha * alpha + kernelAlphaSquared)"]:
            assert token in src, (lib0,token)
        assert not re.search(r'_surface\.roughness\s*[*+/-]?=',src.split('float clothFiber')[1])
    rough=texels(host0,maps0["u_roughnessTexture"],12,1,2048,70)
    minima=[int(v[...,0].min()) for v in rough]
    assert min(minima)/255>.53
    cube=texels(host0,maps0["u_radianceTexture"],5,6,256,115)
    dfg=texels(host0,maps0["u_specularDFGDiffuseHammonTexture"],1,1,128,115)[0][0,:,:,1]
    assert np.isfinite(dfg).all()
    details=[]
    for k,c in enumerate(cube):
        assert np.isfinite(c).all()
        rgb=c.view('<u2')[...,:3]
        assert np.all(rgb==rgb[...,:1])
        # Four lateral faces at equal row and column share the same Y.
        side=c[[0,1,4,5],:,:,0].astype('f8')
        span=np.ptp(side,axis=0)
        details.append(dict(mip=k,count=c[...,0].size,unique=len(np.unique(c[...,0])),differentSideGroups=int((span!=0).sum()),maxSideSpread=float(span.max())))
    # From r>=0.51, y=128*r-0.5>=64.78. Remap to a 64-row texture at 2*r-1.
    g=dfg[64:]
    x=np.arange(0x0000,0x3c01,dtype='<u2').view('<f2').astype('f4')
    x=x[x>=.51]
    assert np.array_equal(128*x-.5,64*(2*x-1)-.5+64)
    assert np.array_equal(4*x,4*x-2+2)
    arr=np.concatenate([v[...,0].ravel() for v in cube[2:]])
    saved.append((arr,g))
    # Synthetic 1:1 footprint on real mip 0, orthonormal basis. Top left of each quad.
    n=texels(host0,maps0['u_normalTexture'],12,1,2048,70)[0][0,:512,:512,:2].astype('f8')*(2/255)-1
    n=np.dstack([n,np.sqrt(np.maximum(0,1-(n*n).sum(-1)))])*.65+[0,0,.35]
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    a=n[::2,::2]
    var=.25*((a-n[1::2,::2])**2+(a-n[::2,1::2])**2).sum(-1)
    r=rough[0][0,:512:2,:512:2,0].astype('f8')/255
    widened=np.minimum(1,r**4+np.minimum(.18,var))**.25
    changes=int(np.count_nonzero((r<.75)&(widened>=.75)))
    summary[host0]=dict(programs=sorted(set(v[1] for v in group)),roughMinR=minima,
       quadTests=r.size,crossedMip3=changes,peakWidthDelta=float((widened-r).max()),cube=details,fullCubeTexels=sum(v[...,0].size for v in cube),keptCubeTexels=arr.size,
       cubeHash=digest(arr),greenHash=digest(g),greenRange=[float(g.min()),float(g.max())],greenNonzero=int(np.count_nonzero(g)),
       rawActiveKiB=(arr.size+g.size)*8//1024,scalarActiveKiB=(arr.nbytes+g.nbytes)//1024)
summary["crossCapture"]={k:dict(changed=int((a!=b).sum()),maxAbs=float(np.abs(a.astype('f8')-b).max()))
    for k,a,b in zip(['cube','green'],*saved,strict=True)}
print(json.dumps(summary,indent=2))
