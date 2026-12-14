// Isolate the scalar operations of the free-aim path. No physics simulation and no guessed cue geometry.
// swiftc -O axis.swift -o <scratch>/axis && <scratch>/axis <motion.json>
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
FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject:evidence,options:[.sortedKeys,.prettyPrinted]))
