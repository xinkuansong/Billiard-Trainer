"""Read the shader library options in both captures. Texel comparison, no GPU."""
from pathlib import Path
import io, sys, runpy, contextlib, json, hashlib, plistlib, re
import numpy as np
sys.dont_write_bytecode=True
with contextlib.redirect_stdout(io.StringIO()):
    ctx=runpy.run_path(str(Path(__file__).with_name('native14.py')))
name,u,mac,trace,block=(ctx[k] for k in ['name','u','mac','trace','block'])
rows={}
for row in ctx['out']:
    lib=row['shader']
    is_mac=row['host']=='Mac'
    res=mac.res if is_mac else ctx['res']
    rec,=[x for _,t,_,x in res if t==-16305 and name(x).decode()==lib]
    key=name(rec,25)
    b=(mac.block if is_mac else block)(key)
    assert u(b)==225 and b[16:24]==b'bplist00'
    objects=plistlib.loads(b[16:16+u(b,8)])['$objects']
    pairs=objects[1]
    defs={objects[k.data]:objects[v.data] for k,v in zip(pairs['NS.keys'],pairs['NS.objects'],strict=True)}
    assert defs['USE_NORMAL_TEXTURE_COMPONENT']=='14' and defs['USE_ROUGHNESS_TEXTURE_COMPONENT']=='8'
    assert defs['USE_TANGENT']==defs['USE_BITANGENT']==2
    assert all(k in defs for k in ('USE_PBR','USE_NORMAL_MAP','USE_NORMAL_INTENSITY','USE_ROUGHNESS_MAP','USE_DOUBLE_SIDED','USE_SURFACE_MODIFIER'))
    assert all(k not in defs for k in ('USE_ROUGHNESS_INTENSITY','USE_SELFILLUMINATION','USE_EMISSION_MAP'))
    src=(mac.get(lib) if is_mac else (trace/lib).read_bytes()).decode()
    assert 'kC3DColorMaskRed    = 0x1 << 3' in src
    assert '_surface._normalTS.z = sqrt(1.f - saturate(length_squared(_surface._normalTS.xy)))' in src
    assert not re.search(r'#\s*undef\s+USE_(?:NORMAL|ROUGHNESS)_TEXTURE_COMPONENT',src)
    rows[lib]=key.decode()
hashes=json.loads((ctx['root']/'third/mips.json').read_bytes())
mips=[]
for i in range(12):
    fn=f'MTLTexture-142-0-mipmap{i}-slice0'
    data=((trace/fn).read_bytes() if (trace/fn).exists() else block(fn.encode()))[256:256+4*(2048>>i)**2]
    assert hashlib.sha256(data).hexdigest()==hashes[f'u_normalTexture-{i}']
    xyz=np.frombuffer(data,dtype='u1').reshape(-1,4)[:,:3].astype('f8')*(2/255)-1
    z=np.sqrt(np.maximum(0,1-xyz[:,0]**2-xyz[:,1]**2))
    delta=np.abs(z-xyz[:,2])
    # Angle after mixing toward (0,0,1), assuming an orthonormal basis.
    h=np.hypot(xyz[:,0],xyz[:,1])*.65
    angle=np.abs(np.arctan2(h,.35+.65*z)-np.arctan2(h,.35+.65*xyz[:,2]))*180/np.pi
    mips.append(dict(mip=i,count=len(z),zAbsMax=float(delta.max()),zAbsOverOneStep=int((delta>2/255).sum()),
                     angleDegMedian=float(np.median(angle)),angleDegP99=float(np.percentile(angle,99)),angleDegMax=float(angle.max())))
print(json.dumps(dict(options=rows,masks=[14,8],mips=mips),indent=2))
