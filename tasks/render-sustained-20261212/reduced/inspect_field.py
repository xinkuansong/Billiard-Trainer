from kernel import *
import ast
def realFirst(s):
    record=json.loads((old.parent/'response/device.json').read_text())['first']['cfg']
    cols=ast.literal_eval(record['camera'].split('(',1)[1][:-1])
    matrix='simd_float4x4(columns:('+','.join('SIMD4<Float>('+','.join(map(str,v))+')' for v in cols)+'))'
    a=s.index('s.eye.simdTransform=pose==',s.index('    for pose in cases')) if 's.eye.simdTransform=pose=="low"' in s else s.index('if pose.hasPrefix("height")')
    b=s.index('SCNTransaction.flush()',a)
    return s[:a]+'''s.camera.fieldOfView = pose=="fp" ? CGFloat(27.485248):CGFloat(vertical)
        if pose=="fp" {s.eye.simdTransform='''+matrix+'''} else {'''+s[a:b]+'''}
        '''+s[b:]
def accuracy(arms,warped,poses,scaleNames):
    test={}
    for k,a in arms.items():
        a=once(a,'float3 E,S;\nif(!diagnosticGlobalQuality','float3 E,S;float val=0;\nbool use=(!diagnosticGlobalQuality')
        a=once(a,'length(eye-p)>=.5f) {','length(eye-p)>=.5f);\nbool whole=simd_all(use);if(use) {')
        a=once(a,'S=float3(1,.985f,.96f)*red;\n}else{','val=red;\n}{')
        test[k]=a[:a.index('// v64ClothNap:')]+'''return float4(use?abs(val-S.x)*1.e5f:0.f,float(use),float(whole),2.f);
}'''
    names=list(test)
    s=realFirst(camera(withScaled(program(test,warped,[]),scaleNames),poses))
    validate(s,names)
    src=(old/'probe.py').read_text()
    exec(src[src.index('out={}'):],dict(globals(),poses=poses,names=names))
def adjusted(x):
    # The node gain and the matching per-fragment reciprocal are paired.
    return once(x,'float red=value/', '''if(eye.y<1.15f) {
         float3 dp=eye-float3(p.x,.8f,p.z);
         value/=dot(dp,dp);
    }
    float red=value/''')
def scaled():
    s=build(frozen('cubic.metal'))
    start=s.index('table.write(')
    s=s[:start]+'''if(camera.y<1.15f) {
        float3 dp=camera.xyz-p;
        float gain=dot(dp,dp);
        v0*=gain;v1*=gain;v2*=gain;v3*=gain;v4*=gain;
    }
    '''+s[start:]
    (ev/'scaled.metal').write_text(s)
def withScaled(s,ids):
    scaled()
    s=once(s,'var grids=[String:MTLTexture]()','''let scaledLib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent("scaled.metal"),encoding:.utf8),options:nil)
let scaledPipe=try d.makeComputePipelineState(function:scaledLib.makeFunction(name:"coefficients")!)
var grids=[String:MTLTexture]()''')
    return once(s,'c.setComputePipelineState(','c.setComputePipelineState('+json.dumps(ids)+'.contains(current) ? scaledPipe:')
if __name__=='__main__':
    arms=variants()
    test={k:arms[k] for k in ['S','M','J']}
    test['L']=adjusted(arms['M'])
    poses=['base','low','fp','height0.92','height0.99','height1.1','height1.149','height1.151','high','rack','turn']+['yaw'+str(i) for i in range(9)]+['restore']
    accuracy(test,['M'],poses,['L'])
