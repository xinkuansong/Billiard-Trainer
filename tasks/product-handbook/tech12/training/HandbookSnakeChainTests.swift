import XCTest
import SceneKit
@testable import CuePhys

final class HandbookSnakeChainTests: XCTestCase {
    // Start at authored first-shot stops. Use production XZ metres and Canvas conversion.
    func testRecordedStopsToTwoThenThree() throws {
        let first = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c042").first { $0.token == "manual01" })
        XCTAssertEqual(first.steps.count, 8)
        let cue = ShotInput.cueBallName, object = ShotInput.targetBallName
        let pockets = try [4,5,0,2,1,3].map { try XCTUnwrap(ShotIntent.pocketId(for: $0)) }
        var report = [String]()
        var hits = 0
        for (i, step) in first.steps.enumerated() {
            let start = step.after
            XCTAssertEqual(Set(start.onTable.keys), Set([PositionPlayBall.cueKey,"_2","_3"]))
            var count = 0
            func play(_ board: BoardSnapshot, _ id: String, _ pocket: String, _ speed: Double, _ spin: Double) -> ShotPrediction? {
                count += 1
                let shot = PlannedShot(targetKey: id, pocket: pocket, velocity: speed, spinY: spin)
                guard let p = PositionPlayShotSolver.solve(before: board, shot: shot, surfaceY: 0.8),
                      p.hasFinalTableState, !p.cuePocketed, p.simObjectPotted, p.objectPocketed,
                      p.pocketedBalls == [object], p.cueCushionsBeforeContact == 0, p.objectCushionCount == 0,
                      !p.hasCombinationRoute else { return nil }
                var pairs = 0, pots = 0
                for e in p.events {
                    switch e.kind {
                    case let .ballBall(a,b):
                        guard Set([a,b]) == Set([cue,object]) else { return nil }
                        pairs += 1
                    case let .pocket(a,_):
                        guard a == object else { return nil }
                        pots += 1
                    default: break
                    }
                }
                return pairs == 1 && pots == 1 ? p : nil
            }
            func point(_ p: SCNVector3) -> CanvasPoint {
                let v = AngleSceneCalculator.sceneToNormalized(position:p)
                return CanvasPoint(x:Double(v.x), y:Double(v.y))
            }
            var result = "no witness in finite grid"
            search: for spin in [0.0,0.25,-0.25] {
                for speed in [1.7,2.1,1.4,2.5,1.2,3.0] {
                    for a in pockets {
                        guard let p = play(start,"_2",a,speed,spin),
                              let c = p.finalPositions[cue], let t = p.finalPositions["_3"] else { continue }
                        let next = BoardSnapshot(onTable:[PositionPlayBall.cueKey:point(c),"_3":point(t)])
                        for b in pockets {
                            for v in [2.0,2.6,1.5] {
                                if let q = play(next,"_3",b,v,0), let end = q.finalPositions[cue] {
                                    result = "2=\(a) speed=\(speed) spinY=\(spin) cue=\(point(c)) three=\(point(t)) 3=\(b) speed=\(v) spinY=0 cue=\(point(end))"
                                    hits += 1
                                    break search
                                }
                            }
                        }
                    }
                }
            }
            let line = "manual01 #\(i+1) calls=\(count) \(result)"
            print(line)
            report.append(line)
        }
        let evidence = XCTAttachment(string:report.joined(separator:"\n"))
        evidence.name = "manual01-chains"
        evidence.lifetime = .keepAlways
        add(evidence)
        XCTAssertEqual(hits,8,report.joined(separator:"\n"))
    }
}
