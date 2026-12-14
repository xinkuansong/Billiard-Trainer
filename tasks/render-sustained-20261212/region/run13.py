from pathlib import Path
import sys
here13=Path(__file__).resolve().parent
sys.path.insert(0,str(here13.parent/'workload'))
from base12 import *
def archive(k):
    f=here13/k
    shutil.copyfile(f,ev/('r13-'+k))
    return f.read_text()
for f in here13.iterdir():
    if f.suffix in ('.swift','.py') or f.name=='PLAN.md':archive(f.name)
def inputs():
    y=np.zeros((24,16,4),'<f4')
    for j in range(12):
        for i,(x,z) in enumerate([(-.59,-.16),(-.24,.32),(.4,-.36),(.73,.08),(.97,.41)]):
            y[j,i]=[x+.005*j,z-.002*j,.028575,.85]
        for i in range(3):
            y[12+j,i]=[-1.18+.004*j,-.42+.16*i+.006*j,.028575,.85]
    return y
def stream13(name):
    a=inputs()
    (ev/'frames.bin').write_bytes(a.tobytes())
    return sha(a.tobytes())
def masked(w):
    w=once(w,'fragment float4 cloth(', 'fragment float4 cloth(constant uint *mask13 [[buffer(2)]],')
    w=once(w,'bool shadowPossible=false;', '''bool shadowPossible=false;
    int2 tile=int2(floor((p.xz+float2(2,1))*16.f));
    if(any(tile<0)||any(tile>=int2(64,32))||(mask13[tile.y*2+(tile.x>>5)]&(1u<<(tile.x&31)))!=0u){
''')
    return once(w,'bool diagnosticConeEligible=', '}\nbool diagnosticConeEligible=')
def far(w):
    a=w.index('bool shadowPossible=false;')
    b=w.index('float3 E,S;',a)
    return w[:a]+'''constexpr bool shadowPossible=false;
constexpr bool diagnosticGlobalQuality=false;
constexpr uint shadowMask=0u;
'''+w[b:]
def modify(s):
    mark='e.drawIndexedPrimitives(type:.triangle,indexCount:58830,indexType:.uint32,indexBuffer:buffers[4],indexBufferOffset:0)'
    s=once(s,'var pipes=[String:MTLRenderPipelineState]()',archive('region.swift')+'\nvar pipes=[String:MTLRenderPipelineState]()')
    s=once(s,'picks.append(route(hook.matrices[4].inverse,data))','''let b13=bounds13(hook.matrices[4],hook.matrices[2],data)
            picks.append(String(b13.x)+","+String(b13.y))''')
    return once(s,mark,'''func bed13(){'''+mark+'''}
            if current=="U" {bind13(e,balls)}
            if current=="F" || current=="C" {
                let cut=bounds13(live[4],live[2],balls)
                func stripe(_ l:Int,_ h:Int,_ useFull:Bool) {
                    guard h>l else {return}
                    e.setScissorRect(MTLScissorRect(x:0,y:l,width:2360,height:h-l))
                    e.setRenderPipelineState(useFull ? pipes["W"]!:pipe)
                    bed13()
                }
                stripe(0,Int(cut.x),false)
                stripe(Int(cut.x),Int(cut.y),true)
                stripe(Int(cut.y),1640,false)
            } else {bed13()}''')
def play13(test,seed,patch=modify,sourceFrames=stream13):
    src=(here11/'h11.py').read_text()
    src=src[src.index('def trial('):]
    src=src.replace("('turn','late','straight')","('turn','late','straight','sample13')")
    src=once(src,'    src=motion10',"""    src=once(motion10,'order=[];','s=patch(s)\\norder=[];')""")
    env=dict(globals(),stream=sourceFrames,patch=patch,local=keep)
    exec(src,env)
    env['trial']('sample13',test,selector='choice.swift',seed=seed)
if __name__=='__main__':
    play13(dict(W=parent,L=parent,F=far(parent),C=parent,U=masked(parent)),1301)
