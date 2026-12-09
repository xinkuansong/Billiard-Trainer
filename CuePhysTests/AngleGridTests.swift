import XCTest
import SceneKit
@testable import CuePhys

final class AngleGridTests: XCTestCase {
    func testProductionCandidatesAndRailContacts() {
        let geometry = TableGeometry.chineseEightBallCuePhys(surfaceY:0)
        for density in AngleGridDensity.allCases {
            let grid = AngleGrid(density:density,surfaceY:0)
            XCTAssertEqual(grid.nodes.count,density == .coarse ? 39 : 147)
            XCTAssertEqual(grid.rejected.count,6)
            XCTAssertTrue(grid.rejected.allSatisfy { $0.reason == "pocket-anchor" })
            XCTAssertEqual(Set(grid.nodes.map(\.id)).count,grid.nodes.count)
            for n in grid.nodes {
                XCTAssertNil(AngleGrid.rejection(at:n.position,rail:n.rail,geometry:geometry))
                XCTAssertEqual(n.position.y,AngleSceneCalculator.ballRadius,accuracy:0.000001)
                if n.rail {
                    let gap = min(AngleSceneCalculator.innerLength/2-abs(n.position.x),
                                  AngleSceneCalculator.innerWidth/2-abs(n.position.z))
                    XCTAssertEqual(gap,AngleSceneCalculator.ballRadius,accuracy:AngleGrid.tolerance)
                }
                XCTAssertFalse(geometry.pockets.contains { $0.containsCapture(n.position) })
            }
            for a in grid.nodes { for b in grid.nodes where a.id != b.id {
                XCTAssertGreaterThan(sqrt(AngleGrid.squaredDistance(a.position,b.position)),Double(AngleGrid.separation))
            } }
            print("ANGLE_GRID_LEDGER \(density.title): accepted=\(grid.nodes.count), rail=\(grid.nodes.filter(\.rail).count), rejected=\(grid.rejected.map { "\($0.id.column),\($0.id.row):\($0.reason)" })")
        }
        XCTAssertEqual(AngleGrid.rejection(at:SCNVector3(0,0,0.606425),rail:true,geometry:geometry),"no-finite-main-rail")
        XCTAssertNotNil(AngleGrid.rejection(at:SCNVector3(1.269,0,0),rail:false,geometry:geometry))
        // A changed physical obstacle must filter nodes instead of trusting nominal counts.
        var changed = geometry
        changed.linearCushions.append(.init(start:SCNVector3(-0.1,0,0),end:SCNVector3(0.1,0,0),normal:SCNVector3(0,0,1)))
        let filtered = AngleGrid(density:.coarse,surfaceY:0,geometry:changed)
        XCTAssertEqual(filtered.nodes.count,38)
        XCTAssertTrue(filtered.rejected.contains { $0.reason.hasPrefix("linear-cushion") })
    }
    func testNestedStableIDsAndIdempotentAssignment() throws {
        let coarse = AngleGrid(density:.coarse,surfaceY:0), fine = AngleGrid(density:.fine,surfaceY:0)
        for node in coarse.nodes {
            let finer = try XCTUnwrap(fine.nodes.first { $0.id == node.id })
            XCTAssertEqual(AngleGrid.squaredDistance(node.position,finer.position),0)
        }
        let balls = Dictionary(uniqueKeysWithValues:coarse.nodes.prefix(16).enumerated().map { ("ball\($0.offset)",$0.element.position) })
        let result = try XCTUnwrap(fine.assign(balls))
        for key in balls.keys { XCTAssertEqual(AngleGrid.squaredDistance(result[key]!,balls[key]!),0) }
        let again = try XCTUnwrap(coarse.assign(result))
        for key in balls.keys { XCTAssertEqual(AngleGrid.squaredDistance(again[key]!,balls[key]!),0) }
    }
    func testAssignmentConflictStableOrderAndOptimalCost() throws {
        let grid = AngleGrid(density:.coarse,surfaceY:0)
        let p = SCNVector3(0.11,0,0.12), q = SCNVector3(0.12,0,0.13)
        let assigned = try XCTUnwrap(grid.assign(["b":q,"a":p]))
        let reversed = try XCTUnwrap(grid.assign(["a":p,"b":q]))
        for key in assigned.keys { XCTAssertEqual(AngleGrid.squaredDistance(assigned[key]!,reversed[key]!),0) }
        let cost = AngleGrid.squaredDistance(p,assigned["a"]!)+AngleGrid.squaredDistance(q,assigned["b"]!)
        var minimum = Double.infinity
        for a in grid.nodes { for b in grid.nodes where a.id != b.id {
            minimum = min(minimum,AngleGrid.squaredDistance(p,a.position)+AngleGrid.squaredDistance(q,b.position))
        } }
        XCTAssertEqual(cost,minimum,accuracy:1e-10)
        let sixteen = Dictionary(uniqueKeysWithValues:(0..<16).map { ("b\($0)",p) })
        let full = try XCTUnwrap(grid.assign(sixteen))
        XCTAssertEqual(Set(full.values.compactMap { grid.node(at:$0)?.id }).count,16)
        XCTAssertNil(grid.assign(Dictionary(uniqueKeysWithValues:(0..<40).map { ("b\($0)",p) })))
    }
    func testLocalOccupancyHysteresisAndFastCrossing() throws {
        let grid = AngleGrid(density:.fine,surfaceY:0)
        let center = try XCTUnwrap(grid.node(at:SCNVector3(0,0,0)))
        let step = grid.density.step
        let small = SCNVector3(step*0.52,0,0), clear = SCNVector3(step*0.56,0,0)
        XCTAssertEqual(grid.candidate(at:small,obstacles:[],previous:center.id)?.id,center.id)
        XCTAssertNotEqual(grid.candidate(at:clear,obstacles:[],previous:center.id)?.id,center.id)
        let far = SCNVector3(step*5,0,step*2)
        XCTAssertEqual(grid.candidate(at:far,obstacles:[],previous:center.id)?.id,grid.node(at:far)?.id)
        XCTAssertNotEqual(grid.candidate(at:center.position,obstacles:[center.position],previous:nil)?.id,center.id)
        // Every local node blocked; an empty far-away node must not be selected.
        let obstacles = grid.nodes.filter { abs($0.position.x) < step*3 && abs($0.position.z) < step*3 }.map(\.position)
        XCTAssertNil(grid.candidate(at:center.position,obstacles:obstacles,previous:nil))
        // Off-grid legacy balls still occupy physical space.
        XCTAssertNotEqual(grid.candidate(at:center.position,obstacles:[SCNVector3(0.01,0,0)],previous:nil)?.id,center.id)
    }
}
