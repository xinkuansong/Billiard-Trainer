// Model only the selection fixture, centre spin, minimum elevation and one constant horizontal setback.
// Fit the unrecorded setback on earlier immediate positions only. Reject if any training pair fails.
// The final immediate and settled X/Z plus the final aim are never used to fit this parameter.
// swiftc -O holdout.swift -o <scratch>/axis && <scratch>/axis <motion.json>
import Foundation
import simd
let raw = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath:CommandLine.arguments[1]))) as! [String:Any]
let inputs=(raw["events"] as! [[String:Any]]).filter { $0["k"] as? String == "input" }
let bits=(inputs.last!["aim"] as! [NSNumber]).map { $0.uint32Value }
let initial=SIMD3<Float>(Float(bitPattern:bits[0]),0,Float(bitPattern:bits[2]))
func norm(_ a: SIMD3<Float>) -> SIMD3<Float> {
    let length=sqrtf(a.x*a.x + a.z*a.z)
    precondition(length>1e-5)
    return SIMD3(a.x/length,0,a.z/length)
}
// PositionPlayShotSolver.canvasDirection / sceneDirection
let canvas=norm(initial)
let x=Double(canvas.x), z=Double(canvas.z)
let length=(x*x+z*z).squareRoot()
let scene=SIMD3<Float>(Float(x/length),0,Float(z/length))
// ShotPredictor.simulateFree / ShotPrediction.cueStrikeDirection
let shaft=norm(scene)
let scale=hypotf(shaft.x,shaft.z)
let resolved=SIMD3<Float>(shaft.x/scale,0,shaft.z/scale)
func pair(_ a: SIMD3<Float>) -> [UInt32] { [a.x.bitPattern,a.z.bitPattern] }
let evidence=["input":pair(initial),"canvas":pair(canvas),"scene":pair(scene),"strike":pair(shaft),"resolved":pair(resolved),
    "immediateAxis":pair(simd_normalize(initial)),"resolvedAxis":pair(simd_normalize(resolved))]
// DailyClearanceController selection fixture and AngleSceneCalculator.normalizedToScene
let cue=SIMD3<Float>(Float(0.3)*2.54-2.54/2,0,Float(0.2)*2*1.27-1.27/2)
func vector(_ r:[String:Any])->SIMD3<Float> {
    let v=(r["aim"] as! [NSNumber]).map { Float(bitPattern:$0.uint32Value) }
    return SIMD3(v[0],0,v[2])
}
func position(_ r:[String:Any])->SIMD3<Float> {
    let p=(r["pose"] as! [NSNumber]).map { Float(bitPattern:$0.uint32Value) }
    return SIMD3(p[12],0,p[14])
}
// CueStrikeAccess.pose projected onto XZ. Centre hit gives side=0 and back=cos(0.05).
func pivot(_ a:SIMD3<Float>) -> SIMD3<Float> {
    let r:Float=0.028575,rho:Float=0.0105
    let c=cosf(0.05)
    // PhysicsTrigonometry.cos small argument branch in CueBallStrike.swift.
    let x=Double(Float(0.05)), x2=x*x, x4=x2*x2
    let c2 = -0x1.6c087e89a359dp-10 + x2 * 0x1.99343027bf8c3p-16
    let c1 = 1.0 + x2 * -0x1.ffffffd0c621cp-2
    precondition(Float((c1 + x4 * 0x1.55553e1068f19p-5) + x4*x2*c2) == c)
    let back = -norm(a)*c
    let pole=cue+(r+rho)*back-rho*back
    return pole-back*(r+0.001-0.0001)
}
let train=inputs.dropLast()
let first=train.first!
let estimate=(pivot(vector(first)).x-position(first).x)/simd_normalize(vector(first)).x
let range=(estimate.bitPattern-2)...(estimate.bitPattern+2)
func eye(_ a: SIMD3<Float>, _ h:Float) -> SIMD3<Float> { pivot(a)-simd_normalize(a)*h }
let counts=range.map { k in train.filter { eye(vector($0),Float(bitPattern:k)) == position($0) }.count }
let accepted=zip(range,counts).filter {$0.1 == train.count}
precondition(train.count>1 && accepted.count==1)
let h=Float(bitPattern:accepted[0].0)
let ends=(raw["events"] as! [[String:Any]]).filter { $0["k"] as? String == "after" }
precondition(ends.count==1)
let ip=pair(eye(initial,h)), sp=pair(eye(resolved,h))
let result:[String:Any]=["model":"selection, centre spin, elevation 0.05, one fitted horizontal setback, XZ only",
    "training":train.count,"candidates":Array(range),"matched":counts,"setbackBits":h.bitPattern,"axis":evidence,
    "inputPrediction":ip,"inputObserved":pair(position(inputs.last!)),"settledPrediction":sp,"settledObserved":pair(position(ends[0])),
    "inputEqualsSettled":pair(position(inputs.last!))==pair(position(ends[0]))]
FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject:result,options:[.sortedKeys,.prettyPrinted]))
precondition(ip==pair(position(inputs.last!)) && sp==pair(position(ends[0])))
