"""Second experiment. Keep the first driver intact and freeze all generated source."""
from pathlib import Path
here=Path(__file__).resolve().parent
from make import once,variants
def new(source):
    f=variants(source)['R']
    f=once(f,'float3 z=float3(n.xz,a2-.4096f);','float3 z=float3(n.xz,rough-.8f);')
    f=once(f,'dot(c.yzw,z)+b.w*(n.y-1)','dot(c.yzw,z)')
    f=once(f,'dot(m,z*z.yzx)','dot(m,z*z.yzx)+b.w*(n.y-1)')
    f=once(f,'float f=c.x*a2','float f=c.x*.4096f')
    f=once(f,'v.y>=.30f','v.y>=.05f && nv>.001f')
    out={}
    for arm in 'TUVJKL':
        domain={'T':'n.y>=.995f && abs(rough-.8f)<=.025f','V':'n.y>=.97f && abs(rough-.8f)<=.08f','J':'(1-n.y)+3.5f*(rough-.8f)*(rough-.8f)<=.004f'}.get(arm,'n.y>=.99f && abs(rough-.8f)<=.04f')
        s=once(f,'n.y>=.999f && abs(rough-.8f)<=.02f',domain)
        out[arm]=once(s,'f/(den*den)','f*(1+lin+quad)' if arm=='L' else 'f*(1+lin+quad+lin*quad-lin*lin*lin/3)')
    return out
def update(ev):
    import shutil
    shutil.copyfile(here/'second.py',ev/'second.py')
    b=ev/'build.metal'
    b.write_text(once(b.read_text(),'    table.write(val,',"""
    float g=2.048f,k=3.84f;
    diag.z=g*g*(diag.z+val.w/R)+k*(val.w+val.x/R);
    mixCoeff.yz=g*(mixCoeff.yz+val.zy/R);
    val.w=g*(val.w+val.x/R);
    table.write(val,"""))
    p=ev/'setup.swift'
    p.write_text(p.read_text().replace('["Q","R","H","N","readOnly","wide"]','["T","U","V","J","K","L"]').replace('name=="H"','name=="K"'))
    p=ev/'draw.swift'
    p.write_text(p.read_text().replace(', current != "readOnly" || !builtReadOnly','').replace('if current=="readOnly" {builtReadOnly=true}',''))
s=(here/'run.py').read_text().replace('**variants(','**new(').replace('371213','372213')
s=s.replace('names=list(arms)','update(ev)\nnames=list(arms)').replace("(here/'setup.swift')","(ev/'setup.swift')").replace("(here/'draw.swift')","(ev/'draw.swift')")
s='\n'.join(r for r in s.splitlines() if 'read-only control' not in r and 'var builtReadOnly=false' not in r)
exec(s)
