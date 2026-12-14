"""Use the W mask and force its direct 8/64 formula in the same fragment."""
from h11 import *
from changes import fused_contact
cut='// v64ClothNap:'
def inspect(code):
    reference=parent[parent.index('bool shadowPossible=false;'):parent.index(cut)]
    reference=once(reference,'if(!diagnosticGlobalQuality &&  abs(p.y','if(false &&  abs(p.y')
    return code[:code.index(cut)]+'''
    float3 observedE=E,observedS=S;
    uint observedMask=shadowMask;
    bool observedNear=shadowPossible;
    {
'''+reference+'''
        float2 delta=min(float2(60000.f),abs(float2(observedE.x-E.x,observedS.x-S.x))*1.e5f);
        bool changed=(observedMask!=shadowMask || observedNear!=shadowPossible);
        return float4(delta, changed ? 10.f:0.f, any(observedS<0.f)?10.f:2.f);
    }
}'''
R=shared_mask(J)
tests=dict(B=homogeneous(parent),C=columns_only(J),R=R,F=fused_contact(J),H=homogeneous(R))
test={k:inspect(v) for k,v in tests.items()}
cases=['base','before','after','late','break2','rail','sparse','lift','fade','restore']
stream('break')
shutil.copyfile(ev/'frames.bin',ev/'first.bin')
stream('mixed')
s=once(swift(test),'mode=="validate" ? ["base"]:["high","rack","fp"]',json.dumps(cases))
s=once(s,'let balls=ballsAt(pose=="rack" ? 8:0).withUnsafeBytes{Data($0)}','''let frame=["before":5,"after":6,"late":19,"rail":21,"sparse":12][pose] ?? 0
        let second=["break2","sparse","rail","lift","fade"].contains(pose)
        let frames=try Data(contentsOf:output.appendingPathComponent(second ? "frames.bin":"first.bin"))
        let slice=frames.subdata(in:frame*256..<(frame+1)*256)
        var frameBalls=slice.withUnsafeBytes { Array($0.bindMemory(to:V.self)) }
        if pose=="lift" {frameBalls[0].z=0.11;frameBalls[9].z=0.065}
        if pose=="fade" {for i in 0..<16 {frameBalls[i].w *= 0.25+0.2*Float(i%4)}}
        let balls=frameBalls.withUnsafeBytes{Data($0)}''')
s=once(s,'"active":ballsAt(pose=="rack" ? 8:0).filter','"active":frameBalls.filter')
i=s.index('if pose=="fp" {s.eye.simdTransform=')
s=s[:i]+'''let low=second ? (frame>=12 || pose=="lift" || pose=="fade"):(frame<12)
        let q=simd_quatf(angle:(Float(frame%12)-5.5)*0.033,axis:SIMD3<Float>(0,1,0))
        s.eye.simdTransform=simd_mul(simd_float4x4(q),low ? State("edge",0).camera:cameraWorld)
        '''+s[s.index('SCNTransaction.flush()',i):]
validate(s,list(test))
out={}
for pose in cases:
    row=out[pose]={}
    for k in test:
        e,s,mask,alpha=readImage(pose,k)
        assert e.min()>=0 and s.min()>=0
        x=row[k]=dict(full=int((alpha==2).sum()),mask=int((mask>0).sum()),negative=int((alpha>2).sum()))
        for channel,v in [('E',e),('S',s)]:
            x[channel]=dict(peak=float(v.max())*1e-5,over=int((v>10).sum()))
    (ev/'checks11.json').write_text(json.dumps(out,indent=1))
print('restore',out['base']==out['restore'])
