"""Per-pixel reference and candidate inside the same visible cloth fragment."""
from host10 import *
def inspect(k,v):
    cut='// v64ClothNap:'
    ref=parent[parent.index('float3 E,S;'):parent.index(cut)]
    head=v[:v.index(cut)]
    head=once(head,'float3 E,S;','uint skipped=0u;float saved=0.f;bool miss=false;float3 E,S;')
    if k in 'MPC':
        head=once(head,'seen=activeCols!=255u;', 'seen=activeCols!=255u;skipped=(~activeCols)&255u;')
        ref=once(ref,'      float2 raw=n.x','''      miss=miss || (((skipped>>uint(ix))&1u)!=0u && any(vis<1.f));
      float2 raw=n.x''')
        head+='saved=float(popcount(skipped))*8.f;\n'
    ref=once(ref,'if(!diagnosticGlobalQuality &&  abs(p.y','if(false &&  abs(p.y')
    return head+'''
    float3 newE=E,newS=S;
    {
'''+ref+'''
      float2 err=min(float2(60000.f),abs(float2(newE.x-E.x,newS.x-S.x))*1.e5f);
      return float4(err,miss?-4096.f:saved,any(newS<0.f)?10.f:2.f);
    }
}'''
from special import fastColumns,isolate
m=shaders()['M']
p=fastColumns(m)
test={k:inspect(k,v) for k,v in dict(M=m,P=p,C=isolate(parent,p)).items()}
from verify_columns import cases,verify
s=once(swift(test),'mode=="validate" ? ["base"]:["high","rack","fp"]',json.dumps(cases))
s=once(s,'let balls=ballsAt(pose=="rack" ? 8:0).withUnsafeBytes{Data($0)}','''let j=(pose=="normal5" || pose=="low16") ? 0:(pose=="edge5" ? 5:11)
        let rail=pose=="base" || pose=="restore" || pose=="normal5" || pose=="edge5"
        var frameBalls=State(rail ? "rail":"moving",j).values
        if pose=="lift" {frameBalls=State("lift",2).values;frameBalls[0].z=0.11}
        if pose=="soft" {
            frameBalls=State("cluster",0).values
            for n in 0..<16 {frameBalls[n].w *= 0.35+0.2*Float(n%3)}
        }
        let balls=frameBalls.withUnsafeBytes{Data($0)}''')
s=once(s,'"active":ballsAt(pose=="rack" ? 8:0).filter','"active":frameBalls.filter')
i=s.index('if pose=="fp" {s.eye.simdTransform=')
s=s[:i]+'''let low=pose != "normal5" && pose != "normal16"
        let q=simd_quatf(angle:(Float(j)-5.5)*0.033,axis:SIMD3<Float>(0,1,0))
        s.eye.simdTransform=simd_mul(simd_float4x4(q),low ? State("edge",0).camera:cameraWorld)
        '''+s[s.index('SCNTransaction.flush()',i):]
validate(s,list(test))
verify(ev,work)
