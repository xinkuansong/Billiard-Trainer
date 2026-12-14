import Foundation
import SceneKit

let output = URL(fileURLWithPath: CommandLine.arguments[2])
let samples = try JSONDecoder().decode([TrainingBankBoard].self,
    from: Data(contentsOf: output.appendingPathComponent("boards.json")))
func emit(_ row: [String: Any]) throws {
    var data = try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys]); data.append(10)
    let url = output.appendingPathComponent("results.jsonl")
    if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
    let f = try FileHandle(forWritingTo: url); try f.seekToEnd(); try f.write(contentsOf: data); try f.close()
}
for (index,b) in samples.enumerated() where b.combinationID!.hasSuffix("r2") {
    for (v,sx): (Float,Float) in [(2.5,0),(3,0),(3,-0.25),(3,0.25),(6,0)] {
        try autoreleasepool {
            let input = ShotInput(cueBall: b.cue.vector, targetBall: b.target.vector, pocketIndex: b.pocketIndex,
                velocity: v, spinX: sx, spinY: 0, surfaceY: 0)
            let first = ShotPredictor.predictForPositionSolve(input,maxEvents:2000,maxTime:45)
            let direct = ShotPredictor.isDirectPot(first,pocketIndex:b.pocketIndex)
            var rescue: [String: Any] = [:]
            var trials=0, outcomes:[String:Int]=[:]
            if !direct {
                let base=first.strikeDirection ?? first.aimDirection
                // Full engine only: no analytic screening at initially frozen contact.
                // ±6° sweep, with additional dense ±0.25° samples around the failed seed.
                let degrees=(1...100).map{Float($0)*0.0025}+(6...120).map{Float($0)*0.05}
                scan: for delta in degrees {
                    for sign:Float in [-1,1] {
                        let yaw=sign*delta, dir=base.rotatedY(yaw * .pi/180)
                        let p=ShotPredictor.simulateFree(cueBall:b.cue.vector,aimDir:dir,velocity:v,spinX:sx,spinY:0,surfaceY:0,
                            balls:[.init(name:ShotInput.targetBallName,position:b.target.vector)],maxEvents:2000,maxTime:45,
                            includePresentation:false,recordedStrikeDirection:dir)
                        precondition(p.hasFinalTableState)
                        trials+=1
                        let outcome=AccuracyShotJudgement.evaluate(p,pocketIndex:b.pocketIndex).rawValue
                        outcomes[outcome,default:0]+=1
                        if ShotPredictor.isDirectPot(p,pocketIndex:b.pocketIndex) {
                            rescue=["delta":yaw,"events":p.events.map{["t":$0.time,"kind":String(describing:$0.kind),"cushion":$0.cushionIndex ?? -1]as[String:Any]}]
                            break scan
                        }
                    }
                }
            }
            try emit(["index":index,"board":b.id,"speed":v,"spinX":sx,"direct":direct,"trials":trials,"outcomes":outcomes,"rescue":rescue])
            print("FROZEN \(index) \(v) \(sx) trials=\(trials) rescue=\(!rescue.isEmpty)");fflush(stdout)
        }
    }
}
