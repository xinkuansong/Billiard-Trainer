"""Compare payload bytes of the bound cloth maps across two old captures."""
from pathlib import Path
import sys,json,hashlib
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base.parent/'lamps'))
import trace_read as mac
exec((base.parent/'w27/map_capture.py').read_text().split('passes=[')[0])
assert hashlib.sha256((mac.ev/'trace.zip').read_bytes()).hexdigest()==json.loads((mac.ev.parent/'run.json').read_text())['evidence_sha256']['trace.zip']
out={}
for label,a,updates,draws in mac.passes():
    for cnt,ps,bs,ts in draws:
        if cnt!=58830:continue
        lib,source,slots=mac.pipeline_info(ps)
        if lib!='1A4B574F2A33B886':continue
        assert 'scn_filteredAlphaFromRoughness(_surface.normal, roughness)' in source
        for name,new in [('u_roughnessTexture',139),('u_normalTexture',142)]:
            h=ts[slots[name]]
            assert mac.texture(h)[:2]==[2048,2048]
            levels=[]
            for _,tag,_,x in mac.res:
                if tag!=-10236 or mac.u(x)!=h:continue
                f=mac.name(x,72).decode()
                j=int(f.split('mipmap')[1].split('-')[0])
                levels.append(j)
                a=mac.get(f) if 'routes.gputrace/'+f in mac.z.namelist() else mac.block(f.encode())
                fn=f'MTLTexture-{new}-0-mipmap{j}-slice0'
                b=(trace/fn).read_bytes() if (trace/fn).exists() else block(fn.encode())
                n=(2048>>j)**2*4
                assert len(a)>=256+n and a[256:256+n]==b[256:256+n]
                out[name+'-'+str(j)]=hashlib.sha256(a[256:256+n]).hexdigest()
            assert sorted(levels)==list(range(12))
assert len(out)==24
print(json.dumps(out,indent=2))
