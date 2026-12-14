"""Simultaneous reference and candidate, focus on fast shadow boundaries and edge views."""
from lib9 import *
def dual(y):
    start='float3 E,S;'
    end='// v64ClothNap:'
    # Use the actual old calculation. Retain identical inputs, sums and derivatives.
    return y[:y.index(end)]+'''
    float3 newE=E,newS=S;
    {
'''+y8[y8.index(start):y8.index(end)].replace('compressed(p,n)','v62PanelDiffuse(p,n)')+'''
        float2 delta=abs(float2(newE.x-E.x,newS.x-S.x))*1.e5f;
        return float4(min(delta,float2(60000.f)),float(diagnosticGlobalQuality),2);
    }
}'''
test=variants9()
# A,B,C,F compare the same diffuse function. Quantify raw irradiance differences for U,H,R.
for k,v in test.items():
    x=dual(v)
    if k in 'ABCFW':
        a=x.index('float3 newE')
        x=x[:a]+x[a:].replace('v62PanelDiffuse(p,n)','compressed(p,n)')
    test[k]=x
cases=['base','low','fp','rack','crowd','rail','lift','soft','move','tilt','deep','restore']
s=host9(test,cases)
s=once(s,'let balls=ballsAt(pose=="rack" ? 8:0).withUnsafeBytes{Data($0)}','''var frameBalls=ballsAt(pose=="rack" ? 8:0)
        if pose=="crowd" {frameBalls=State("cluster",0).values}
        if pose=="move" {frameBalls=State("moving",8).values}
        if pose=="rail" {frameBalls=State("rail",7).values}
        if pose=="lift" {frameBalls=State("lift",2).values;frameBalls[0].z=0.11}
        if pose=="soft" {
            frameBalls=State("cluster",0).values
            for j in 0..<16 {frameBalls[j].w *= 0.35+0.2*Float(j%3)}
        }
        let balls=frameBalls.withUnsafeBytes{Data($0)}''')
s=once(s,'"active":ballsAt(pose=="rack" ? 8:0).filter','"active":frameBalls.filter')
s=once(s,'if pose=="fp" {s.eye.simdTransform=', '''if pose=="tilt" || pose=="deep" {
            let q=simd_quatf(angle:pose=="tilt" ? -0.22:1.15,axis:SIMD3<Float>(0,1,0))
            s.eye.simdTransform=simd_mul(simd_float4x4(q),State("edge",0).camera)
        } else if pose=="rail" {s.eye.simdTransform=State("rail",7).camera}
        else if pose=="fp" {s.eye.simdTransform=''')
validate(s,list(test))
out={}
for pose in cases:
    row=out[pose]={}
    for k in test:
        e,s,shadow,a=readImage(pose,k)
        assert e.min()>=0 and s.min()>=0
        full=a==2
        old=full&(shadow==1)
        val=row[k]=dict(full=int(full.sum()),shadow=int(old.sum()))
        for name,t in [('E',e),('S',s)]:
            val[name]=dict(peak=float(t.max())*1e-5,over=int((t>10).sum()),shadowPeak=float(t[old].max(initial=0))*1e-5,
                p99=float(np.percentile(t[full],99))*1e-5)
    (ev/'checks.json').write_text(json.dumps(out,indent=1))
assert out['base']==out['restore']
assert json.loads((ev/'base-validate.json').read_bytes())['images']==json.loads((ev/'restore-validate.json').read_bytes())['images']
