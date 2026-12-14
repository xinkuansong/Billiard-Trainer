import Foundation
import SceneKit
let output=URL(fileURLWithPath:CommandLine.arguments[2])
func emit(_ row:[String:Any]) throws {
 var data=try JSONSerialization.data(withJSONObject:row,options:[.sortedKeys]);data.append(10)
 let url=output.appendingPathComponent("results.jsonl")
 if !FileManager.default.fileExists(atPath:url.path){FileManager.default.createFile(atPath:url.path,contents:nil)}
 let f=try FileHandle(forWritingTo:url);try f.seekToEnd();try f.write(contentsOf:data);try f.close()
}
let r=BallPhysics.radius
for e:Float in [0.75,0.70,0.60] {
 var geometry=TableGeometry.chineseEightBallQiuJi(surfaceY:0)
 for i in 0..<8 {geometry.circularCushions[i].restitution=e}
 for gap:Float in [0,0.001,0.003,0.01] {
  for speed:Float in [0.6,1,1.4,1.8,2.4,3] {
   for spin:Float in [-20,0,20] {
    for step in -10...10 {
     let angle=Float(step)*0.05 * .pi/180
     let v=SCNVector3(speed*cos(angle),0,speed*sin(angle))
     var omega=SCNVector3(0,1,0).cross(v)*(1/r);omega.y=spin
     let engine=EventDrivenEngine(tableGeometry:geometry)
     engine.setBall(BallState(position:SCNVector3(0.6,r,0.635-r-gap),velocity:v,angularVelocity:omega,state:.rolling,name:"object"))
     let termination=engine.simulate(maxEvents:2000,maxTime:45,highFidelityBounds:true)
     var pocket="",cushions:[Int]=[],events:[[String:Any]]=[]
     for (ev,t) in zip(engine.resolvedEvents,engine.resolvedEventTimes) {
      switch ev {
      case let .pocket(_,id):pocket=id;events.append(["t":t,"pocket":id])
      case let .ballCushion(_,idx,n):cushions.append(idx);events.append(["t":t,"cushion":idx,"normal":[n.x,n.z]])
      default:break
      }
     }
     var row:[String:Any]=["kind":"single","e":e,"gap":gap,"speed":speed,"spin":spin,"angle":Float(step)*0.05,"pocket":pocket,"cushions":cushions,"termination":String(describing:termination)]
     if gap==0 && spin==0 && step==0 {
      row["events"]=events
      row["frames"]=engine.getTrajectoryRecorder().framesByBallName["object"]?.map{["t":$0.time,"p":[$0.position.x,$0.position.z],"v":[$0.velocity.x,$0.velocity.z]] as [String:Any]} ?? []
     }
     try emit(row)
    }
   }
  }
 }
 print("SINGLE e=\(e) COMPLETE");fflush(stdout)
}
let samples=try JSONDecoder().decode([TrainingBankBoard].self,from:Data(contentsOf:output.appendingPathComponent("boards.json")))
for (i,b) in samples.enumerated() where b.combinationID!.hasSuffix("r2") {
 let params:[(Float,Float)]=[Float(1),1.5,2,2.5,3,4,6].map{($0,0)}+[Float(2),3].flatMap{v in [Float(-0.5),-0.25,0.25,0.5].map{(v,$0)}}
 for (v,sx) in params {
  let p=ShotPredictor.predictForPositionSolve(ShotInput(cueBall:b.cue.vector,targetBall:b.target.vector,pocketIndex:b.pocketIndex,velocity:v,spinX:sx,spinY:0,surfaceY:0),maxEvents:2000,maxTime:45)
  try emit(["kind":"bank","index":i,"board":b.id,"speed":v,"spinX":sx,"direct":ShotPredictor.isDirectPot(p,pocketIndex:b.pocketIndex),"outcome":AccuracyShotJudgement.evaluate(p,pocketIndex:b.pocketIndex).rawValue,"events":p.events.map{["t":$0.time,"kind":String(describing:$0.kind),"cushion":$0.cushionIndex ?? -1]}])
 }
}
