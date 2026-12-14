"""Verify raw direction-vector contraction on the actual mesh, without rerunning B."""
from stages import *
coeff=json.loads((home/'rational.json').read_bytes())
c2=rational.code(coeff['2']['coeff'])
c3=rational.code(coeff['3']['coeff']).replace('compressed','higher')
source=once(w,'fragment float4 cloth',c2+c3+'fragment float4 cloth')
guard=c2[c2.index('if(')+3:c2.index(')\n        return v62')]
source=source[:source.index('bool shadowPossible=false;')]+'''
    float E=v62PanelDiffuse(p,n).x;
    float2 approx=float2(compressed(p,n).x,higher(p,n).x);
    return float4(min(float2(60000.f),abs(approx-E)*1.e5f),float(!('''+guard+''')),2);
}'''
cases=['base','turn','low','high','fp','tilt1','tilt2','tilt3','tilt4','tilt5','restore']
s=once(program(dict(raw=source)),'mode=="validate" ? ["base"]:["high","rack","fp"]',json.dumps(cases))
s=once(s,'if pose=="fp" {s.eye.simdTransform=', '''if pose.hasPrefix("tilt") {
    let angle:[Float]=[0,-0.22,0.18,0.64,1.15,1.57]
    let q=simd_quatf(angle:angle[Int(pose.suffix(1))!],axis:SIMD3<Float>(0,1,0))
    s.eye.simdTransform=simd_mul(simd_float4x4(q),State("edge",0).camera)
} else if pose=="fp" {s.eye.simdTransform=''')
shutil.copyfile(home/'rational.json',ev/'rational.json')
validate(s,['raw'])
from audit_raw import record
out=record(cases,readImage)
(ev/'irradiance.json').write_text(json.dumps(out,indent=1))
