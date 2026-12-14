import Foundation
import SceneKit
let output=URL(fileURLWithPath:CommandLine.arguments[2])
let r=BallPhysics.radius
let target=SCNVector3(0.5,r,0.635-r)
let aim=AngleSceneCalculator.effectivePocketAimPoint(targetBall:target,pocketIndex:3,surfaceY:0)
let ghost=AngleSceneCalculator.ghostBallPosition(targetBall:target,pocket:aim,ballRadius:r)
let d=(target-ghost).normalized()
let incoming=d.rotatedY(-15 * .pi/180)
// Select the inward cue position using a numeric boundary check.
let a=ghost-incoming*0.6
let cue=abs(a.z)<0.635-r ? a : ghost-d.rotatedY(15 * .pi/180)*0.6
var rows:[[String:Any]]=[]
for speed:Float in [0.6,0.8,1,1.2,1.4,1.6,1.8,2,2.5,3,4,6] {
 let input=ShotInput(cueBall:cue,targetBall:target,pocketIndex:3,velocity:speed,spinX:0,spinY:0,surfaceY:0)
 let p=ShotPredictor.predictForPositionSolve(input,maxEvents:2000,maxTime:45)
 precondition(p.hasFinalTableState)
 let frames=p.recorder?.framesByBallName["object"] ?? []
 let row:[String:Any]=["speed":speed,"cut":p.cutAngleDeg ?? -1,"offsetDegrees":(p.aimOffsetUsed ?? 0)*180/Float.pi,
  "outcome":AccuracyShotJudgement.evaluate(p,pocketIndex:3).rawValue,"direct":ShotPredictor.isDirectPot(p,pocketIndex:3),
  "events":p.events.map{["t":$0.time,"kind":String(describing:$0.kind),"cushion":$0.cushionIndex ?? -1]},
  "frames":frames.map{["t":$0.time,"p":[$0.position.x,$0.position.z],"v":[$0.velocity.x,$0.velocity.z]] as [String:Any]}]
 rows.append(row)
 print("15DEG speed=\(speed) cut=\(p.cutAngleDeg ?? -1) direct=\(ShotPredictor.isDirectPot(p,pocketIndex:3))");fflush(stdout)
}
let data:[String:Any]=["cue":[cue.x,cue.z],"target":[target.x,target.z],"ghost":[ghost.x,ghost.z],"aim":[aim.x,aim.z],"cueToGhost":0.6,"rows":rows]
try JSONSerialization.data(withJSONObject:data,options:[.sortedKeys,.prettyPrinted]).write(to:output.appendingPathComponent("fifteen.json"))
