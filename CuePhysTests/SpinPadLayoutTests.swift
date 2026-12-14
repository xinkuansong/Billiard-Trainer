import XCTest
import SceneKit
@testable import CuePhys

final class SpinPadLayoutTests: XCTestCase {

    func testPadDiameterCapsAtMaxWhenTableIsWide() {
        let d = SpinPadLayout.padDiameter(tableWidth: 520)
        XCTAssertEqual(d, SpinPadLayout.maxPadDiameter, accuracy: 0.01)
    }

    func testPadDiameterLeavesRoomForKeys() {
        let tableW: CGFloat = 520
        let d = SpinPadLayout.padDiameter(tableWidth: tableW)
        let contentW = tableW - 2 * SpinPadLayout.horizontalPadding
        let occupied = d + 2 * SpinPadLayout.keyHit + 2 * SpinPadLayout.crossGap
        XCTAssertLessThanOrEqual(occupied, contentW + 0.01)
    }

    func testPadDiameterNeverCrowdsKeysOnNarrowTable() {
        let tableW: CGFloat = 200
        let d = SpinPadLayout.padDiameter(tableWidth: tableW)
        let contentW = tableW - 2 * SpinPadLayout.horizontalPadding
        let occupied = d + 2 * SpinPadLayout.keyHit + 2 * SpinPadLayout.crossGap
        XCTAssertLessThanOrEqual(occupied, contentW + 0.01)
        XCTAssertGreaterThan(d, 0)
    }

    func testResolvedTableWidthFallback() {
        XCTAssertEqual(SpinPadLayout.resolvedTableWidth(0), SpinPadLayout.fallbackTableWidth)
        XCTAssertEqual(SpinPadLayout.resolvedTableWidth(480), 480)
    }
    func testRailAnchorFitsEntirePanelSpanOnSlopingRail() {
        let polygon = [CGPoint(x: 0, y: 0), CGPoint(x: 600, y: 0),
                       CGPoint(x: 600, y: 360), CGPoint(x: 0, y: 240)]
        XCTAssertEqual(SpinPadRailAnchor.bottom(polygon: polygon, panelWidth: 200,
            stageSize: CGSize(width: 600, height: 400)), 280, accuracy: 0.01)
    }

    func testRailAnchorUsesInnerEdgeAndFallsBackForInvisibleTable() {
        let size = CGSize(width: 600, height: 400)
        let polygon = [CGPoint(x: 10, y: 10), CGPoint(x: 590, y: 10),
                       CGPoint(x: 590, y: 350), CGPoint(x: 10, y: 350)]
        XCTAssertEqual(SpinPadRailAnchor.bottom(polygon: polygon, panelWidth: 336, stageSize: size), 350)
        XCTAssertEqual(SpinPadRailAnchor.bottom(polygon: [], panelWidth: 336, stageSize: size), 392)
    }
}

extension SpinPadLayoutTests {
    func testNarrowTableProjectionShrinksCardBeforeFindingNearRail() {
        let size = CGSize(width: 400, height: 640)
        let polygon = [CGPoint(x: 100, y: 160), CGPoint(x: 300, y: 160),
                       CGPoint(x: 355, y: 540), CGPoint(x: 45, y: 540)]
        let width = SpinPadRailAnchor.panelWidth(polygon: polygon, stageSize: size)
        XCTAssertLessThan(width, 310)
        XCTAssertGreaterThanOrEqual(width, 220)
        let bottom = SpinPadRailAnchor.bottom(polygon: polygon, panelWidth: width, stageSize: size)
        XCTAssertEqual(bottom, 540, accuracy: 0.001)
        XCTAssertGreaterThan(SpinPadLayout.padDiameter(tableWidth: width), 100)
    }
}


extension SpinPadLayoutTests {
    func testDailyLandscapePlayfieldTracksBothViewportConstraints() {
        for size in [CGSize(width: 535, height: 331), CGSize(width: 638, height: 358),
                     CGSize(width: 1080, height: 700)] {
            let rect = ShotTableLayout.landscapePlayingRect(in: size,
                halfLength: 1.4055, halfWidth: 0.7995)
            XCTAssertEqual(rect.midX, size.width / 2, accuracy: 0.001)
            XCTAssertEqual(rect.midY, size.height / 2, accuracy: 0.001)
            XCTAssertEqual(rect.width / rect.height, 2, accuracy: 0.001)
            XCTAssertGreaterThan(rect.minY, 0)
            XCTAssertLessThan(rect.maxY, size.height)
            XCTAssertLessThan(rect.width, size.width)
        }
    }
}

extension SpinPadLayoutTests {
    func testSpinDragPickupAndClearanceDoNotMoveExistingPoint() {
        let dot = CGPoint(x: 70, y: 90)
        var drag = SpinPadDragSession(start: CGPoint(x: 80, y: 80), initialPoint: dot)
        for point in [CGPoint(x: 80, y: 80), CGPoint(x: 100, y: 80), CGPoint(x: 132, y: 80), CGPoint(x: 134, y: 80)] {
            XCTAssertEqual(drag.sample(point), dot)
        }
        XCTAssertTrue(drag.isFollowing)
        XCTAssertFalse(drag.isTap)
        XCTAssertEqual(drag.sample(CGPoint(x: 144, y: 85)), CGPoint(x: 80, y: 95))
    }

    func testSpinDragReversePreservesFingerGapInsteadOfRearmingDeadZone() {
        let start = CGPoint(x: 80, y: 80)
        var drag = SpinPadDragSession(start: start, initialPoint: start)
        _ = drag.sample(CGPoint(x: 134, y: 80))
        for finger in [CGPoint(x: 154, y: 80), CGPoint(x: 140, y: 85), CGPoint(x: 130, y: 80), start] {
            let dot = drag.sample(finger)
            XCTAssertEqual(finger.x - dot.x, 54, accuracy: 0.001)
            XCTAssertEqual(finger.y - dot.y, 0, accuracy: 0.001)
        }
    }

    func testSpinDragTapSlopAndFreshPickup() {
        var drag = SpinPadDragSession(start: .zero, initialPoint: CGPoint(x: 12, y: 30))
        _ = drag.sample(CGPoint(x: 3, y: 4))
        XCTAssertTrue(drag.isTap)
        _ = drag.sample(CGPoint(x: 30, y: 0))
        _ = drag.sample(.zero)
        XCTAssertFalse(drag.isTap, "Returning a drag to its start must not turn it into a tap")
        XCTAssertFalse(drag.isFollowing)
        var fresh = SpinPadDragSession(start: CGPoint(x: 40, y: 70), initialPoint: CGPoint(x: 12, y: 30))
        XCTAssertEqual(fresh.sample(CGPoint(x: 42, y: 72)), CGPoint(x: 12, y: 30))
        XCTAssertFalse(fresh.isFollowing)
    }

    func testSpinDragConversionPreservesAxesAndLimits() {
        let center = CGPoint(x: 80, y: 80)
        let left = SpinPadMath.contact(at: CGPoint(x: 60, y: 80), center: center, radius: 78, locksSideSpin: false)
        let high = SpinPadMath.contact(at: CGPoint(x: 80, y: 60), center: center, radius: 78, locksSideSpin: false)
        XCTAssertGreaterThan(left.x, 0)
        XCTAssertEqual(left.y, 0)
        XCTAssertGreaterThan(high.y, 0)
        XCTAssertEqual(high.x, 0)
        for x in stride(from: -200, through: 300, by: 25) {
            for y in stride(from: -200, through: 300, by: 25) {
                let point = CGPoint(x: x, y: y)
                let free = SpinPadMath.contact(at: point, center: center, radius: 78, locksSideSpin: false)
                XCTAssertLessThanOrEqual(hypot(free.x, free.y), SpinPadMath.miscueLimit + 1e-9)
                let locked = SpinPadMath.contact(at: point, center: center, radius: 78, locksSideSpin: true)
                XCTAssertEqual(locked.x, 0)
                XCTAssertLessThanOrEqual(abs(locked.y), SpinPadMath.miscueLimit + 1e-9)
            }
        }
    }
}


/// The oracle below is the pre-cache Path's 48-column formula, independent of
/// the production cache helper. These fixtures use SceneKit metres, X-Z level
/// and Y up; 0.8 is the cloth plane and cue.y includes the ball radius.
final class SpinPadAutomaticMaskCacheTests: XCTestCase {
    private func access(cue: SCNVector3 = SCNVector3(0, 0.8 + AngleSceneCalculator.ballRadius, 0),
                        aim: SCNVector3 = SCNVector3(1, 0, 0),
                        obstacles: [SCNVector3] = [SCNVector3(0.7, 0.8 + AngleSceneCalculator.ballRadius, 0.3),
                                                   SCNVector3(-0.7, 0.8 + AngleSceneCalculator.ballRadius, -0.3)],
                        surfaceY: Float = 0.8,
                        profile: [CueSection] = [CueSection(start: 0, end: 0.012, radius: 0.006),
                                                 CueSection(start: 0.012, end: 0.027, radius: 0.007)],
                        fixedElevation: Float? = nil) -> CueStrikeAccess {
        CueStrikeAccess(cue: cue, aim: aim, obstacles: obstacles, surfaceY: surfaceY,
                        profile: profile, fixedElevation: fixedElevation)
    }

    private func legacyMinimums(_ access: CueStrikeAccess) -> [Double] {
        let miscue = Double(CuePhysics.miscueLimitFraction)
        let columns = 48
        let step = miscue * 2 / Double(columns)
        var result: [Double] = []
        for column in 0..<columns {
            let x = -miscue + (Double(column)+0.5)*step
            let edge = sqrt(max(0,miscue*miscue-x*x))
            let minimum = access.constrained(spinX:x,spinY:-edge,allowSideAdjustment:false)?.y ?? edge
            result.append(minimum)
        }
        return result
    }

    private func rectangles(_ minimums: [Double], size: CGSize) -> [CGRect] {
        let miscue = Double(CuePhysics.miscueLimitFraction)
        let pull = Double(CuePhysics.tipContactPullFactor)
        let ballR = min(size.width, size.height) / 2 - 2
        let cx = size.width / 2, cy = size.height / 2
        let step = miscue * 2 / 48
        return (0..<48).map { column in
            let x = -miscue + (Double(column)+0.5)*step
            let edge = sqrt(max(0,miscue*miscue-x*x))
            let minimum = minimums[column]
            return CGRect(x: cx-CGFloat((x+step/2)/pull)*ballR,
                          y: cy-CGFloat(minimum/pull)*ballR,
                          width: CGFloat(step/pull)*ballR+0.5,
                          height: CGFloat((minimum+edge)/pull)*ballR)
        }
    }

    func testIdenticalInputReusesOneBoundaryAndEvictsThePreviousInput() {
        let cache = SpinPadAutomaticMaskCache()
        let input = access()
        let first = cache.boundary(for: input)
        XCTAssertEqual(first.minimums.count, 48)
        for _ in 0..<100 {
            XCTAssertTrue(cache.boundary(for: input) === first)
        }
        let second = cache.boundary(for: access(aim: SCNVector3(0, 0, 1)))
        XCTAssertFalse(second === first)
        XCTAssertFalse(cache.boundary(for: input) === first, "Only the current entry may remain cached")
        // A second pad must own a separate entry, even with identical geometry.
        XCTAssertFalse(SpinPadAutomaticMaskCache().boundary(for: input) === first)
    }

    func testEveryInputDependencyInvalidatesAndNonfiniteGeometryNeverHits() {
        let base = access()
        var cases: [(String, CueStrikeAccess)] = []
        func changed(_ point: SCNVector3, axis: Int) -> SCNVector3 {
            var result = point
            switch axis { case 0: result.x += 0.001; case 1: result.y += 0.001; default: result.z += 0.001 }
            return result
        }
        for axis in 0..<3 {
            cases.append(("cue[\(axis)]", access(cue: changed(base.cue, axis: axis))))
            cases.append(("raw aim[\(axis)]", access(aim: changed(base.aim, axis: axis))))
            for index in base.obstacles.indices {
                var balls = base.obstacles
                balls[index] = changed(balls[index], axis: axis)
                cases.append(("obstacle[\(index)][\(axis)]", access(obstacles: balls)))
            }
        }
        cases.append(("raw aim magnitude", access(aim: SCNVector3(2, 0, 0))))
        cases.append(("signed zero", access(aim: SCNVector3(1, -Float.zero, 0))))
        cases.append(("surfaceY", access(surfaceY: base.surfaceY + 0.001)))
        cases.append(("obstacle order", access(obstacles: Array(base.obstacles.reversed()))))
        cases.append(("obstacle count", access(obstacles: Array(base.obstacles.dropLast()))))
        cases.append(("profile order", access(profile: Array(base.profile.reversed()))))
        cases.append(("profile count", access(profile: Array(base.profile.dropLast()))))
        cases.append(("fixed elevation mode", access(fixedElevation: 0)))
        cases.append(("fixed elevation value", access(fixedElevation: 0.2)))
        for index in base.profile.indices {
            for component in 0..<3 {
                var profile = base.profile
                let old = profile[index]
                profile[index] = CueSection(start: old.start + (component == 0 ? 0.001 : 0),
                                            end: old.end + (component == 1 ? 0.001 : 0),
                                            radius: old.radius + (component == 2 ? 0.001 : 0))
                cases.append(("profile[\(index)][\(component)]", access(profile: profile)))
            }
        }
        for (name, input) in cases {
            let cache = SpinPadAutomaticMaskCache()
            let before = cache.boundary(for: base)
            let after = cache.boundary(for: input)
            XCTAssertFalse(after === before, name)
            XCTAssertTrue(cache.boundary(for: input) === after, name)
        }
        let fixedCache = SpinPadAutomaticMaskCache()
        let fixedZero = fixedCache.boundary(for: access(fixedElevation: 0))
        XCTAssertFalse(fixedCache.boundary(for: access(fixedElevation: 0.2)) === fixedZero,
                       "Changing a fixed value must invalidate even when its mode stays fixed")
        let invalid: [CueStrikeAccess] = [access(cue: SCNVector3(Float.nan, base.cue.y, 0)),
                       access(aim: SCNVector3(1, Float.infinity, 0)),
                       access(surfaceY: -.infinity),
                       access(obstacles: [SCNVector3(0, Float.nan, 0)]),
                       access(profile: [CueSection(start: 0, end: .infinity, radius: 0.006)]),
                       access(fixedElevation: .nan)]
        for input in invalid {
            let cache = SpinPadAutomaticMaskCache()
            let first = cache.boundary(for: input)
            XCTAssertFalse(cache.boundary(for: input) === first)
            XCTAssertEqual(first.minimums.map(\.bitPattern), legacyMinimums(input).map(\.bitPattern))
        }
    }

    func testCachedColumnsAndResizedRectanglesMatchTheOriginalFormulaExactly() {
        let y: Float = 0.8 + AngleSceneCalculator.ballRadius
        let fixtures = [access(),
                        access(cue: SCNVector3(-1.21, y, 0.2), obstacles: [], profile: CueSection.fallback),
                        access(cue: SCNVector3(-1.225, y, 0.2), obstacles: [], profile: CueSection.fallback),
                        access(obstacles: [SCNVector3(-0.07, y, 0)], profile: CueSection.fallback),
                        access(cue: SCNVector3(0.2, y, -0.58), aim: SCNVector3(0.6, 0.15, 0.8),
                               obstacles: [SCNVector3(-0.1, y, -0.4)], profile: CueSection.fallback)]
        let cache = SpinPadAutomaticMaskCache()
        for (index, input) in fixtures.enumerated() {
            let expected = legacyMinimums(input)
            let boundary = cache.boundary(for: input)
            XCTAssertEqual(boundary.minimums.map(\.bitPattern), expected.map(\.bitPattern), "fixture \(index)")
            for size in [CGSize(width: 96, height: 96), CGSize(width: 160, height: 160), CGSize(width: 210, height: 140)] {
                XCTAssertTrue(cache.boundary(for: input) === boundary)
                XCTAssertEqual(rectangles(boundary.minimums, size: size), rectangles(expected, size: size))
            }
        }
    }
}

/// Wave 3 compares the current availability/resolution entry points with the
/// complete pre-change CueStrikeAccess below. X-Z is horizontal, Y is up, metres.
final class CueStrikeAccessReuseEquivalenceTests: XCTestCase {
    private let surface: Float = 0.8

    private func access(x: Float = 0, z: Float = 0,
                        aim: SCNVector3 = SCNVector3(1, 0, 0),
                        obstacles: [SCNVector3] = [],
                        profile: [CueSection] = CueSection.fallback,
                        fixedElevation: Float? = nil) -> CueStrikeAccess {
        CueStrikeAccess(cue: SCNVector3(x, surface + AngleSceneCalculator.ballRadius, z),
                        aim: aim, obstacles: obstacles, surfaceY: surface,
                        profile: profile, fixedElevation: fixedElevation)
    }

    private func frozen(_ value: CueStrikeAccess) -> FrozenCueStrikeAccessWave3 {
        FrozenCueStrikeAccessWave3(cue: value.cue, aim: value.aim,
                                  obstacles: value.obstacles, surfaceY: value.surfaceY,
                                  profile: value.profile, fixedElevation: value.fixedElevation)
    }

    private func bits(_ pose: CueStrikeAccess.Pose?) -> [UInt32]? {
        pose.map { [$0.pivot.x, $0.pivot.y, $0.pivot.z, $0.elevation, $0.inset,
                    $0.contact.x, $0.contact.y, $0.contact.z].map(\.bitPattern) }
    }

    private func bits(_ pose: FrozenCueStrikeAccessWave3.Pose?) -> [UInt32]? {
        pose.map { [$0.pivot.x, $0.pivot.y, $0.pivot.z, $0.elevation, $0.inset,
                    $0.contact.x, $0.contact.y, $0.contact.z].map(\.bitPattern) }
    }

    private func pointBits(_ value: (x: Double, y: Double)?) -> [UInt64]? {
        value.map { [$0.x.bitPattern, $0.y.bitPattern] }
    }

    func testAutomaticPosesRemainBitExactAcrossRailsObstaclesAndProfiles() {
        let y = surface + AngleSceneCalculator.ballRadius
        let shortProfile = [CueSection(start: 0, end: 0.012, radius: 0.006),
                            CueSection(start: 0.012, end: 0.027, radius: 0.007)]
        let fixtures = [access(), access(x: -1.17, z: 0.2), access(x: -1.225, z: 0.2),
                        access(x: 1.225, z: -0.2, aim: SCNVector3(-1, 0, 0)),
                        access(z: -0.58, aim: SCNVector3(0, 0, 1)),
                        access(obstacles: [SCNVector3(-0.07, y, 0)]),
                        access(obstacles: [SCNVector3(-0.07, y, 0.043)]),
                        access(x: -0.4, z: 0.1, aim: SCNVector3(0.6, 0.1, 0.8),
                               obstacles: [SCNVector3(-0.7, y, -0.2)], profile: shortProfile),
                        access(aim: SCNVector3Zero), access(profile: []),
                        access(profile: Array(CueSection.fallback.reversed()))]
        let offsets: [Double] = [-0.5, -0.25, 0, 0.25, 0.5]
        var atMinimum = 0, raised = 0, unavailable = 0
        var oldClearanceChecks = 0, sourceDerivedRemovedChecks = 0
        for (index, input) in fixtures.enumerated() {
            for x in offsets { for y in offsets {
                var old = frozen(input)
                let available = old.isAvailable(spinX: x, spinY: y)
                XCTAssertEqual(input.isAvailable(spinX: x, spinY: y), available, "fixture \(index), \(x), \(y)")
                var checks = 0
                old.didCheckClearance = { checks += 1 }
                let expected = old.resolvedPose(spinX: x, spinY: y)
                let actual = input.resolvedPose(spinX: x, spinY: y)
                XCTAssertEqual(bits(actual), bits(expected), "fixture \(index), \(x), \(y)")
                oldClearanceChecks += checks
                if available {
                    // The old implementation repeats minimum clearance once
                    // after availability succeeds. This is a source count,
                    // not an instrumented count or timing of the new version.
                    XCTAssertGreaterThanOrEqual(checks, 2)
                    sourceDerivedRemovedChecks += 1
                }
                if let pose = expected {
                    if pose.elevation == CueStick.minElevationRadians { atMinimum += 1 }
                    else { raised += 1 }
                } else { unavailable += 1 }
            } }
        }
        XCTAssertGreaterThan(atMinimum, 0)
        XCTAssertGreaterThan(raised, 0)
        XCTAssertGreaterThan(unavailable, 0)
        XCTAssertGreaterThan(sourceDerivedRemovedChecks, 0)
        print("[CueAccessReuse] pairs=\(fixtures.count * offsets.count * offsets.count), minimum=\(atMinimum), raised=\(raised), unavailable=\(unavailable), measuredOldClears=\(oldClearanceChecks), sourceDerivedRemovedMinimumClears=\(sourceDerivedRemovedChecks)")
    }

    func testFixedAndNonfiniteInputsKeepTheOriginalAvailabilityAndPose() {
        let fixed: [Float?] = [nil, 0, CueStick.minElevationRadians, 0.3, Float.pi / 2,
                              -0.1, Float.pi, Float.nan, Float.infinity, -Float.infinity]
        let points: [(Double, Double)] = [(0, 0), (0.25, -0.25), (0, 0.5),
                                          (0.5, 0.5), (-Double.zero, 0),
                                          (Double.nan, 0), (0, Double.infinity),
                                          (-Double.infinity, 0), (0, 1)]
        for angle in fixed {
            for input in [access(fixedElevation: angle), access(x: -1.225, z: 0.2, fixedElevation: angle)] {
                let old = frozen(input)
                for (x, y) in points {
                    XCTAssertEqual(input.isAvailable(spinX: x, spinY: y), old.isAvailable(spinX: x, spinY: y))
                    XCTAssertEqual(bits(input.resolvedPose(spinX: x, spinY: y)), bits(old.resolvedPose(spinX: x, spinY: y)))
                }
            }
        }
        let nonfiniteGeometry: [CueStrikeAccess] = [
            access(x: Float.nan), access(aim: SCNVector3(Float.infinity, 0, 0)),
            access(obstacles: [SCNVector3(0, Float.nan, 0)]),
            access(profile: [CueSection(start: 0, end: Float.infinity, radius: Float.nan)])]
        for input in nonfiniteGeometry {
            let old = frozen(input)
            XCTAssertEqual(input.isAvailable(spinX: 0, spinY: 0), old.isAvailable(spinX: 0, spinY: 0))
            XCTAssertEqual(bits(input.resolvedPose(spinX: 0, spinY: 0)), bits(old.resolvedPose(spinX: 0, spinY: 0)))
        }
    }

    func testProjectionAndAutomaticCorrectionRetainBothCoordinatesExactly() {
        let y = surface + AngleSceneCalculator.ballRadius
        let fixtures: [(CueStrikeAccess, Double, Double, Bool)] = [
            (access(), 0, 0, true),
            (access(x: -1.225, z: 0.2), 0, -0.5, true),
            (access(x: -1.225, z: 0.2), 0.25, -0.4, false),
            (access(obstacles: [SCNVector3(-0.07, y, 0)]), 0, -0.5, true),
            (access(x: -1.225, z: 0.2, fixedElevation: 0.3), 0, -0.5, false),
            (access(), Double.nan, 0, true)]
        for (input, x, y, side) in fixtures {
            let old = frozen(input)
            XCTAssertEqual(pointBits(input.constrained(spinX: x, spinY: y, allowSideAdjustment: side)),
                           pointBits(old.constrained(spinX: x, spinY: y, allowSideAdjustment: side)))
            XCTAssertEqual(pointBits(input.automaticPoint(spinX: x, spinY: y, allowSideAdjustment: side)),
                           pointBits(old.automaticPoint(spinX: x, spinY: y, allowSideAdjustment: side)))
        }
    }
}

// Frozen from CueStick.swift before wave 3; see output cue-oracle-metadata.json.
private struct FrozenCueStrikeAccessWave3 {
    var didCheckClearance: (() -> Void)? = nil
    static let maximumElevation: Float = .pi / 6
    /// Explicit surface gap, additional to the measured mesh envelope. 0.5 mm
    /// avoids contact/z-fighting without adding the old 2 mm ball-obstacle margin.
    static let railSurfaceGap: Float = 0.0005
    static let unavailableMessage = "当前打点受库边或球遮挡，请调整打点或方向"
    let cue: SCNVector3
    let aim: SCNVector3
    let obstacles: [SCNVector3]
    let surfaceY: Float
    var profile: [CueSection] = CueSection.fallback
    /// Opt-in fixed angle. Nil preserves legacy automatic elevation.
    var fixedElevation: Float? = nil

    var geometryKey: [Float] {
        [cue.x,cue.y,cue.z,aim.x,aim.y,aim.z,surfaceY] + obstacles.flatMap { [$0.x,$0.y,$0.z] }
            + (fixedElevation.map { [$0] + profile.flatMap { [$0.start,$0.end,$0.radius] } } ?? [])
    }

    struct Pose {
        let pivot: SCNVector3
        let elevation: Float
        let inset: Float
        let contact: SCNVector3
    }

    /// a/b are offsets in the cue-normal plane, matching CueBallStrike. The
    /// common sphere normal rotates with the cue; the pole is NOT the contact.
    func pose(spinX: Double, spinY: Double, elevation: Float) -> Pose {
        let flat=CueClearance.normalizeFlat(aim)
        let r=AngleSceneCalculator.ballRadius, rho=CuePhysics.tipCurvatureRadius
        let point=CueBallStrike.contactCoordinates(spinX:Float(spinX),spinY:Float(spinY),elevation:elevation)
        let back=SCNVector3(-flat.x*cosf(elevation),sinf(elevation),-flat.z*cosf(elevation))
        let normal=SCNVector3(-flat.x*point.back+flat.z*point.side,point.up,-flat.z*point.back-flat.x*point.side)
        let contact=SCNVector3(cue.x+r*normal.x,cue.y+r*normal.y,cue.z+r*normal.z)
        let pole=SCNVector3(cue.x+(r+rho)*normal.x-rho*back.x,
            cue.y+(r+rho)*normal.y-rho*back.y,cue.z+(r+rho)*normal.z-rho*back.z)
        // A 0.1mm axial standoff avoids z-fighting at the ideal tangent. Inset is
        // zero: the full spherical contact translation is already in the pivot.
        let offset=CueClearance.tipOffset-0.0001
        return Pose(pivot:SCNVector3(pole.x-back.x*offset,pole.y-back.y*offset,pole.z-back.z*offset),
            elevation:elevation,inset:0,contact:contact)
    }

    func isAvailable(spinX: Double, spinY: Double) -> Bool {
        guard spinX.isFinite, spinY.isFinite,
              spinX*spinX+spinY*spinY <= Double(CuePhysics.miscueLimitFraction*CuePhysics.miscueLimitFraction)+1e-6 else { return false }
        // Contact must lie on the finite crown, not beyond its rim.
        guard Float(spinX*spinX+spinY*spinY) <= powf(CuePhysics.tipContactRadius/CuePhysics.tipCurvatureRadius,2) else { return false }
        if let fixedElevation {
            guard fixedElevation.isFinite, (0...Float.pi/2).contains(fixedElevation) else { return false }
            return clears(pose(spinX:spinX,spinY:spinY,elevation:fixedElevation))
        }
        if clears(pose(spinX:spinX,spinY:spinY,elevation:CueStick.minElevationRadians)) { return true }
        if clears(pose(spinX:spinX,spinY:spinY,elevation:Self.maximumElevation)) { return true }
        for i in 1..<16 {
            let angle=CueStick.minElevationRadians+(Self.maximumElevation-CueStick.minElevationRadians)*Float(i)/16
            if clears(pose(spinX:spinX,spinY:spinY,elevation:angle)) { return true }
        }
        return false
    }

    /// Continuous sweep of finite cue sections, from follow-through to backswing.
    /// Rail solids use the table's measured top / inner-boundary contract. The
    /// half-space beyond each rail is conservative at pocket openings.
    func clears(_ pose: Pose) -> Bool {
        didCheckClearance?()
        let flat=CueClearance.normalizeFlat(aim)
        let back=SCNVector3(-flat.x*cosf(pose.elevation),sinf(pose.elevation),-flat.z*cosf(pose.elevation))
        let follow=CueStroke.clampedFollowThroughPull(cueBallPosition:pose.pivot,aimDirection:aim,
            obstacleCenters:obstacles,elevation:pose.elevation,tipInset:pose.inset,surfaceY:surfaceY,profile:profile)
        // At larger pulls the section moves upward; extending the upper endpoint
        // indefinitely also covers every speed and withdrawal without a speed cap.
        let tip=SCNVector3(pose.pivot.x+back.x*(CueClearance.tipOffset-pose.inset),
            pose.pivot.y+back.y*(CueClearance.tipOffset-pose.inset),pose.pivot.z+back.z*(CueClearance.tipOffset-pose.inset))
        let rails: [(Float,Float)] = [(AngleSceneCalculator.innerLength/2-tip.x,-back.x),
            (AngleSceneCalculator.innerLength/2+tip.x,back.x),
            (AngleSceneCalculator.innerWidth/2-tip.z,-back.z),
            (AngleSceneCalculator.innerWidth/2+tip.z,back.z)]
        for section in profile {
            let start=section.start+follow
            let end=fixedElevation == nil ? Float.infinity : section.end+CueStroke.maximumPullBack
            func clamp(_ t:Float)->Float { min(end,max(start,t)) }
            let radius=section.radius+Self.railSurfaceGap
            if tip.y+back.y*start-radius < surfaceY { return false }
            for (gap,inward) in rails {
                let h=tip.y-surfaceY-BTTablePhysics.cushionHeight
                if h+back.y*start >= radius { continue }
                // Squared distance to the solid quadrant. Its minimum on an
                // axis ray occurs at an endpoint, a boundary crossing, or the
                // corner's perpendicular projection. No frame sampling needed.
                func distance(_ t: Float) -> Float {
                    hypotf(max(0,gap+inward*t),max(0,h+back.y*t))
                }
                var nearest=distance(start)
                if abs(inward)>1e-7 { nearest=min(nearest,distance(clamp(-gap/inward))) }
                if back.y != 0 { nearest=min(nearest,distance(clamp(-h/back.y))) }
                let denominator=inward*inward+back.y*back.y
                if denominator != 0 { nearest=min(nearest,distance(clamp(-(gap*inward+h*back.y)/denominator))) }
                if nearest < radius { return false }
            }
            for ball in obstacles {
                if tip.y+back.y*start-section.radius-CueClearance.ballClearance >= ball.y+AngleSceneCalculator.ballRadius { continue }
                let delta=SCNVector3(ball.x-tip.x,ball.y-tip.y,ball.z-tip.z)
                let t=clamp(delta.x*back.x+delta.y*back.y+delta.z*back.z)
                let dx=delta.x-back.x*t,dy=delta.y-back.y*t,dz=delta.z-back.z*t
                if sqrtf(dx*dx+dy*dy+dz*dz) < section.radius+CueClearance.ballClearance+AngleSceneCalculator.ballRadius { return false }
            }
        }
        return true
    }

    func resolvedPose(spinX: Double, spinY: Double) -> Pose? {
        guard isAvailable(spinX:spinX,spinY:spinY) else { return nil }
        if let fixedElevation { return pose(spinX:spinX,spinY:spinY,elevation:fixedElevation) }
        var low=CueStick.minElevationRadians
        let minimum=pose(spinX:spinX,spinY:spinY,elevation:low)
        if clears(minimum) { return minimum }
        // Find the first feasible bracket, not just feasibility at the 30° cap.
        for i in 1...32 {
            var high=CueStick.minElevationRadians+(Self.maximumElevation-CueStick.minElevationRadians)*Float(i)/32
            if clears(pose(spinX:spinX,spinY:spinY,elevation:high)) {
                for _ in 0..<16 {
                    let middle=(low+high)/2
                    if clears(pose(spinX:spinX,spinY:spinY,elevation:middle)) { high=middle } else { low=middle }
                }
                return pose(spinX:spinX,spinY:spinY,elevation:high)
            }
            low=high
        }
        return nil
    }

    /// Automatic correction balances displacement on the spin disc and elevation,
    /// each normalized by its usable range. Explicit valid user points are never
    /// changed. Drag/nudge clamping continues to use the nearest feasible boundary.
    func automaticPoint(spinX: Double, spinY: Double, allowSideAdjustment: Bool = true) -> (x: Double, y: Double)? {
        if isAvailable(spinX:spinX,spinY:spinY) { return (spinX,spinY) }
        guard let nearest=constrained(spinX:spinX,spinY:spinY,allowSideAdjustment:allowSideAdjustment) else { return nil }
        if fixedElevation != nil { return nearest }
        let limit=Double(CuePhysics.miscueLimitFraction)
        let edge=sqrt(max(0,limit*limit-nearest.x*nearest.x))
        var best=nearest, bestScore=Double.infinity
        func consider(_ y: Double) {
            guard y >= nearest.y, y <= edge,
                  let pose=resolvedPose(spinX:nearest.x,spinY:y) else { return }
            let score=(pow(nearest.x-spinX,2)+pow(y-spinY,2))/(limit*limit)
                + pow(Double(pose.elevation/Self.maximumElevation),2)
            if score < bestScore { best=(nearest.x,y);bestScore=score }
        }
        for i in 0...24 { consider(nearest.y+(edge-nearest.y)*Double(i)/24) }
        var step=(edge-nearest.y)/24
        for _ in 0..<8 {
            let center=best.y
            consider(center-step/2);consider(center+step/2);step /= 2
        }
        return best
    }

    /// Keep valid selections; otherwise find the nearest feasible point on the disc.
    /// Column-only projection is reserved for the mask and locked-side-spin controls.
    func constrained(spinX: Double, spinY: Double, allowSideAdjustment: Bool = true) -> (x: Double, y: Double)? {
        if isAvailable(spinX:spinX,spinY:spinY) { return (spinX,spinY) }
        guard spinX.isFinite, spinY.isFinite else { return nil }
        if fixedElevation != nil { return fixedPoint(spinX:spinX,spinY:spinY,allowSideAdjustment:allowSideAdjustment) }
        let limit = Double(CuePhysics.miscueLimitFraction)
        func column(_ x: Double) -> (x: Double, y: Double)? {
            guard abs(x) <= limit else { return nil }
            let edge = sqrt(max(0,limit*limit-x*x))
            let requested = max(-edge,min(edge,spinY))
            if isAvailable(spinX:x,spinY:requested) { return (x,requested) }
            guard isAvailable(spinX:x,spinY:edge) else { return nil }
            var low = requested, high = edge
            for _ in 0..<22 {
                let middle = (low+high)/2
                if isAvailable(spinX:x,spinY:middle) { high=middle } else { low=middle }
            }
            // A small interior reserve avoids Float reconstruction flipping the
            // boundary back to invalid (0.01mm of ball-surface displacement).
            return (x,min(edge,high+0.00035))
        }
        guard allowSideAdjustment else { return column(spinX) }
        // Preserve the chosen side spin when its column has a solution. Search
        // other columns only when that entire column is obstructed.
        if let sameSide=column(spinX) { return sameSide }
        var best: (x:Double,y:Double)?
        func score(_ point: (x: Double, y: Double)) -> Double {
            pow(point.x-spinX,2)+pow(point.y-spinY,2)
        }
        func consider(_ x: Double) {
            guard let point = column(x) else { return }
            if best == nil || score(point) < score(best!) { best=point }
        }
        // Search all columns, then refine locally. A blocked side-spin column
        // must not be mistaken for an entirely blocked spin disc.
        for i in 0...128 { consider(-limit+2*limit*Double(i)/128) }
        var step = 2*limit/128
        for _ in 0..<8 {
            guard let center = best?.x else { break }
            consider(center-step/2); consider(center+step/2)
            step /= 2
        }
        return best
    }

    private func fixedPoint(spinX:Double,spinY:Double,allowSideAdjustment:Bool)->(x:Double,y:Double)? {
        let limit=Double(CuePhysics.miscueLimitFraction)
        var best:(x:Double,y:Double)?,distance=Double.infinity
        func consider(_ x:Double,_ y:Double) {
            let d=pow(x-spinX,2)+pow(y-spinY,2)
            guard d<distance,isAvailable(spinX:x,spinY:y) else { return }
            best=(x,y);distance=d
        }
        if allowSideAdjustment {
            for row in 0...32 { for column in 0...32 {
                consider(-limit+2*limit*Double(column)/32,-limit+2*limit*Double(row)/32)
            } }
        } else {
            for row in 0...64 { consider(spinX,-limit+2*limit*Double(row)/64) }
        }
        var step=limit/16
        for _ in 0..<10 {
            guard let center=best else { return nil }
            for dy in -1...1 { for dx in (allowSideAdjustment ? -1 : 0)...(allowSideAdjustment ? 1 : 0) {
                consider(center.x+Double(dx)*step,center.y+Double(dy)*step)
            } }
            step /= 2
        }
        return best
    }

}
