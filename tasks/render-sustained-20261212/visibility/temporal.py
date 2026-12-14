"""Fixed-step simultaneous view and multi-ball changes. No timing or cross-frame reuse."""
from stages import *
test=dict(W=w,X=function(w,2),Y=function(w,3))
cases=['move'+str(i) for i in range(12)]+['move0back']
s=once(program(test),'mode=="validate" ? ["base"]:["high","rack","fp"]',json.dumps(cases))
s=once(s,'let balls=ballsAt(pose=="rack" ? 8:0).withUnsafeBytes{Data($0)}','''let index=Int(pose.filter{$0.isNumber})!
        var liveBalls=State("moving",index).values
        liveBalls[5].z+=0.065*sin(Float(index)*.pi/11)
        liveBalls[7].w=0.85*Float(11-index)/11
        let balls=liveBalls.withUnsafeBytes{Data($0)}'''.replace('*.pi','*Float.pi'))
s=once(s,'"active":ballsAt(pose=="rack" ? 8:0).filter','"active":liveBalls.filter')
a=s.index('        if pose=="fp" {s.eye.simdTransform=')
s=s[:a]+'''        let q=simd_quatf(angle:Float(index)*0.033,axis:SIMD3<Float>(0,1,0))
        let node=SCNNode()
        node.simdPosition=SIMD3(-1.72,0.92+Float(index)*0.027,-0.31)
        node.simdLook(at:SIMD3(0,0.8,0))
        s.eye.simdTransform=simd_mul(simd_float4x4(q),node.simdTransform)
        '''+s[s.index('SCNTransaction.flush()',a):]
shutil.copyfile(home/'rational.json',ev/'rational.json')
validate(s,list(test))
out={};last={}
for pose in cases:
    item=json.loads((ev/(pose+'-validate.json')).read_bytes())
    row=out[pose]={k:item[k] for k in ['images','active','balls']}
    a=readImage(pose,'W')
    for k in ('X','Y'):
        b=readImage(pose,k)
        assert np.array_equal(a[3],b[3])
        delta=b[:3]-a[:3]
        err=np.abs(delta).max(0)
        val=row[k]=dict(changed=int((err>0).sum()),peak=float(err.max()),over=int((err>.001).sum()))
        if k in last and pose!=cases[-1]:
            residual=np.abs(delta-last[k]).max(0)
            val.update(temporalPeak=float(residual.max()),temporalOver=int((residual>.001).sum()))
        last[k]=delta
    (ev/'temporal.json').write_text(json.dumps(out,indent=1))
assert out['move0']==out['move0back']
assert len({q['balls'] for q in out.values()})==12
