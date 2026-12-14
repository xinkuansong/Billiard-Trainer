"""Generate the no-asset-change probe. The original version always receives 256 bytes."""
from build import *
raw,guarded=generate()
ir=Path('output/local-test-runs/af0bab45c0ce4d6a99bc67f30cfac2b0/evidence')
for route,label in [('W30',875),('B3',886)]:
    for k in ['base','guarded']:
        f=route+'-'+k+'.surface'
        assert sha(ev/f)==sha(ir/f)
    ll=(ir/(route+'-guarded.ll')).read_text()
    segment=ll.split('i64 0, i32 1\n')
    branches=[z.split('\n'+str(label)+':')[0] for z in segment if z.count('label %'+str(label)+',')>=2]
    assert len(branches)==1 and branches[0].count('@air.dot.v2f32')==32
check='#include <metal_stdlib>\nusing namespace metal;\n'
for key,body,extra,ret in [('original',raw,'',''),('candidate',guarded,'float4 supportRect;','+2u*uint(skipSupport)')]:
    check+='struct '+key+'U {float4 contactBalls[16];'+extra+'};\n'
    check+='kernel void '+key+'(device const float2 *pts [[buffer(0)]],constant '+key+'U &contactUniforms [[buffer(1)]],device uint *out [[buffer(2)]],uint i [[thread_position_in_grid]]) {\nfloat3 p=float3(pts[i].x,0.8,pts[i].y);\n'
    check+=''.join(f'float4 contactBall{i} = contactUniforms.contactBalls[{i}];\n' for i in range(16))
    check+=body+'out[i]=uint(shadowPossible)'+ret+';\n}\n'
(ev/'check.metal').write_text(check)
src=(old/'native.swift').read_text()
main=src[:src.index('func state(')]+'''func ballsAt(_ k:Int)->[V] {
'''+src[src.index('    var balls = capturedBalls'):src.index('    default: preconditionFailure()',src.index('func state('))]+'''
    case 9,10,11,12:
        balls = Array(repeating:.zero,count:16)
        balls[k==9 ? 0:15] = k==11 ? SIMD4(1.5,-0.75,0.03125,0.4) :
            SIMD4(0,0,k==12 ? Float(0.03125).nextUp : 0.028575,0.85)
    default: preconditionFailure()
    }
    return balls
}
'''+src[src.index('func variant('):src.index('var reports = [[String:Any]]()')]
main+=(here/'probe.swift').read_text()+(here/'scene.swift').read_text()
main+=src[src.index('final class AngleTrainingScene'):]
(ev/'native.swift').write_text(main)
sources=[here/f for f in ['PLAN.md','build.py','run.py','probe.swift','scene.swift']]+list(ev.glob('*.surface'))+[ev/f for f in ['native.swift','camera.bin','balls.bin','check.metal']]+list(ir.glob('*.ll'))
(ev/'inputs.json').write_text(json.dumps({str(p):sha(p) for p in sources},indent=2))
with (ev/'build.log').open('w') as out:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'native.swift','-o',work/'scene'],stderr=out,check=True)
subprocess.run([work/'scene','output/render-lowdim-20261113/native-scene-guardcombo-package-r2',ev,'2360','180'],check=True)
