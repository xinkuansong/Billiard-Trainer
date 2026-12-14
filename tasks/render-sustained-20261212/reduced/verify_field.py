"""Compare full-resolution per-fragment raw S and active SIMD membership. No timing."""
from final_field import *
src=(here/'inspect_field.py').read_text()
src=src[src.index('def accuracy('):src.index('def adjusted(')]
src=once(src,'withScaled(program(test,warped,[]),scaleNames)','makeProgram(test,[])')
src=once(src,'    validate(s,names)','''    s=once(s,'if pose.hasPrefix("height")',\'''if pose.hasPrefix("angle") {
            let q=simd_quatf(angle:Float(pose.dropFirst(5))!,axis:SIMD3<Float>(0,1,0))
            s.eye.simdTransform=simd_mul(simd_float4x4(q),State("edge",0).camera)
        } else if pose.hasPrefix("height")\''')
    validate(s,names)''')
exec(src)
test={k:v for k,v in makeArms().items() if k in ['F','J','L','H']}
poses=['base','low','fp','height0.92','height0.97','height0.99','height1.04','height1.1','height1.149','height1.151','height1.18','height1.19','high','rack','turn']+['yaw'+str(i) for i in range(9)]+['angle'+str(a) for a in [-.22,-.1,.18,.31,.64,1.15,1.57]]+['restore']
accuracy(test,[],poses,[])
