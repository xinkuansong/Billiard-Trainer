import Foundation
import SceneKit

let output=URL(fileURLWithPath:CommandLine.arguments[2])
let radius=BallPhysics.radius
let position=SCNVector3(0.5,radius,0.635-radius)
let geometry=TableGeometry.chineseEightBallQiuJi(surfaceY:0)
var rows:[[String:Any]]=[]
let angles:[Float]=[0]+(1...40).flatMap{[Float($0)*0.025,-Float($0)*0.025]}
for speed:Float in [0.6,0.8,1,1.2,1.4,1.6,1.8,2,2.5,3,4,6] {
 for angle in angles {
  let radians=angle * .pi/180
  let direction=SCNVector3(cos(radians),0,sin(radians))
  let strike=CueBallStrike.executeStrike(aimDirection:direction,velocity:speed,spinX:0,spinY:0,elevation:0)
  let engine=EventDrivenEngine(tableGeometry:geometry)
  engine.setBall(BallState(position:position,velocity:strike.velocity,angularVelocity:strike.angularVelocity,state:.sliding,name:"object"))
  let termination=engine.simulate(maxEvents:2000,maxTime:45,highFidelityBounds:true)
  precondition(termination == .settled)
  var pocket="",cushions:[Int]=[],events:[[String:Any]]=[]
  for (event,time) in zip(engine.resolvedEvents,engine.resolvedEventTimes) {
   switch event {
   case let .pocket(ball,id):
    precondition(ball=="object");pocket=id;events.append(["t":time,"pocket":id])
   case let .ballCushion(ball,index,normal):
    precondition(ball=="object");cushions.append(index);events.append(["t":time,"cushion":index,"normal":[normal.x,normal.z]])
   case .ballBall: preconditionFailure("single ball must not produce a ball-ball contact")
   default:break
   }
  }
  var row:[String:Any]=["cueSpeed":speed,"angleDegrees":angle,"initialBallSpeed":hypot(strike.velocity.x,strike.velocity.z),
    "initialOmega":[strike.angularVelocity.x,strike.angularVelocity.y,strike.angularVelocity.z],
    "pocket":pocket,"cushions":cushions,"settled":true]
  if angle==0 {
   row["events"]=events
   row["frames"]=engine.getTrajectoryRecorder().framesByBallName["object"]?.map{["t":$0.time,"p":[$0.position.x,$0.position.z],"v":[$0.velocity.x,$0.velocity.z]] as [String:Any]} ?? []
   print("DIRECT cueSpeed=\(speed) ballSpeed=\(hypot(strike.velocity.x,strike.velocity.z)) pocket=\(pocket) cushions=\(cushions)");fflush(stdout)
  }
  rows.append(row)
 }
}
let result:[String:Any]=["target":[position.x,position.y,position.z],"pocketIndex":3,"spinX":0,"spinY":0,
    "elevation":0,"pocketNoseRestitution":TablePhysics.pocketNoseRestitution,"rows":rows]
try JSONSerialization.data(withJSONObject:result,options:[.sortedKeys]).write(to:output.appendingPathComponent("direct.json"))
print("COMPLETE \(rows.count) single-target strikes")
