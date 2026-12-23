import XCTest
import CoreGraphics
@testable import CuePhys

/// Capacity tests protect visible content and interaction slots. They do not
/// substitute for Menu hit testing, glyph rendering, or system window resizing.
final class DailyLayoutMetricsTests: XCTestCase {
    func testTwoBallFreeScoreClearsBothObjectBallsOnCompactPhone() throws {
        // SE 3, fixed 4 → 8. Compare the text-only readout with the full tappable score.
        let size = CGSize(width: 537, height: 297)
        let scale = try XCTUnwrap(CameraRig.landscapeOrthographicScale(
            viewSize: size, halfLength: 1.4055, halfWidth: 0.7995))
        let balls = try [CGPoint(x: 0.321804, y: -0.409670), CGPoint(x: -0.486486, y: -0.326828),
                         CGPoint(x: 1.073388, y: -0.120375)].map {
            try XCTUnwrap(BTTeachingNoticePlacement.ball(in: size, rotated: false, worldXZ: $0,
                                                         pan: .zero, orthographicScale: scale))
        }
        for width: CGFloat in [138, 153, 176] {
            let label = CGRect(x: (size.width - width) / 2, y: 53.5, width: width, height: 18)
            XCTAssertTrue(label.intersects(balls[0]))
            let dy = BTTeachingNoticePlacement.displacement(text: label, balls: balls, bottom: 106)
            let dx = dy == 0 ? BTTeachingNoticePlacement.horizontalClearance(
                text: label, balls: balls, viewportWidth: 450) : 0
            let placed = label.offsetBy(dx: dx, dy: dy)
            XCTAssertEqual(dx < 0, width == 176)
            XCTAssertLessThanOrEqual(placed.maxY, 106)
            XCTAssertTrue(CGRect(origin: .zero, size: size).contains(placed))
            for ball in balls {
                XCTAssertFalse(placed.intersects(ball.insetBy(dx: -3, dy: -3)))
            }
        }

        // Native SE captures give the scroll content 44 pt even when AX reports 18 pt for its label.
        for width: CGFloat in [139.5, 154.5, 177.5] {
            let button = CGRect(x: (size.width - width) / 2, y: 40.5, width: width, height: 44)
            func place(_ obstacles: [CGRect], top: CGFloat?) -> CGSize {
                BTTeachingNoticePlacement.placement(text: button, balls: obstacles, viewportWidth: 450,
                    bottom: 108, allowsHorizontal: true, top: top)
            }
            XCTAssertEqual(place([], top: 32.5), .zero)
            // Without the spare top inset, Chinese must cross the ball and English has no safe row.
            let original = place(balls, top: nil)
            XCTAssertEqual(original.height, 0)
            XCTAssertEqual(original.width, width == 177.5 ? 0 : (width == 139.5 ? 139 : 146))
            let offset = place(balls, top: 32.5)
            let moved = button.offsetBy(dx: offset.width, dy: offset.height)
            XCTAssertEqual(offset.height, -8)
            XCTAssertTrue((-40..<0).contains(offset.width))
            XCTAssertGreaterThanOrEqual(moved.minY, 32.5)
            XCTAssertLessThanOrEqual(moved.maxY, 108)
            XCTAssertTrue(CGRect(origin: .zero, size: size).contains(moved))
            for ball in balls {
                XCTAssertFalse(moved.intersects(ball.insetBy(dx: -3, dy: -3)))
            }
        }
    }

    func testAngleReadoutAvoidsTwoRowsOfBallsAndKeypadLeavesPocketOpen() {
        // SE ZBK. The cue ball clips the left end. A vertical shift would cover the object ball.
        let text = CGRect(x: 157.5, y: 40.5, width: 222, height: 18)
        let balls = [CGRect(x: 151.63, y: 55, width: 10.79, height: 10.79),
                     CGRect(x: 208.32, y: 83.75, width: 10.79, height: 10.79)]
        XCTAssertEqual(BTTeachingNoticePlacement.displacement(text: text, balls: balls, bottom: 108), 0)
        let dx = BTTeachingNoticePlacement.horizontalClearance(text: text, balls: balls, viewportWidth: 455)
        XCTAssertEqual(dx, 9)
        XCTAssertFalse(balls.contains { $0.insetBy(dx: -3, dy: -3).intersects(text.offsetBy(dx: dx, dy: 0)) })
        XCTAssertEqual(BTTeachingNoticePlacement.horizontalClearance(text: text, balls: balls, viewportWidth: 222), 0)
        let pocket = CGRect(x: 260, y: 260, width: 17, height: 17)
        let panel = AngleKeypadPlacement.resolve(stageWidth: 537, ballFrames: balls, customized: false, pocket: pocket)
        XCTAssertEqual(panel, .init(width: 256, trailingInset: 0))
        let otherBalls = [CGRect(x: 236, y: 198, width: 11, height: 11),
                          CGRect(x: 384, y: 227, width: 11, height: 11)]
        let corner = CGRect(x: 14, y: 260, width: 18, height: 18)
        let fallback = AngleKeypadPlacement.resolve(stageWidth: 537, ballFrames: otherBalls, customized: false, pocket: corner)
        XCTAssertEqual(fallback, .init(width: 232, trailingInset: 305))
    }

    func testAngleKeypadPreservesProjectedBallsAndCustomPositions() {
        // SE landscape 667 × 375 pt, stage starts at (65, 61).
        let balls = [CGRect(x: 242.5, y: 193, width: 11, height: 11),
                     CGRect(x: 288, y: 151, width: 11, height: 11)]
        func placement(_ frames: [CGRect], custom: Bool = false) -> AngleKeypadPlacement {
            .resolve(stageWidth: 537, ballFrames: frames, customized: custom)
        }
        let original = AngleKeypadPlacement(width: 280, trailingInset: 0)
        XCTAssertEqual(placement(balls), .init(width: 234, trailingInset: 0))
        XCTAssertEqual(placement(balls.map { $0.offsetBy(dx: 80, dy: 0) }), .init(width: 280, trailingInset: 257))
        XCTAssertEqual(placement(balls.map { $0.offsetBy(dx: -80, dy: 0) }), original)
        XCTAssertEqual(placement(balls, custom: true), original)
        XCTAssertEqual(placement([]), original)
        XCTAssertEqual(placement([balls[0]]), original)
        XCTAssertEqual(placement([balls[0].offsetBy(dx: -180, dy: 0), balls[1].offsetBy(dx: 150, dy: 0)]), .init(width: 280, trailingInset: 103))
    }

    func testPadPerspectivePaletteUsesHeaderWithoutResizingOrMovingTheTable() throws {
        for size in [CGSize(width: 1133, height: 700), CGSize(width: 1366, height: 980),
                     CGSize(width: 834, height: 1166), CGSize(width: 800, height: 800)] {
            let table = CGRect(x: 72, y: 142, width: size.width - 144, height: 480)
            for count in [1, 15] {
                func palette(_ perspective: Bool) -> DailyLayoutMetrics.Palette {
                    .init(size: size, sideInset: 4, table: table, targetCount: count,
                          chineseEightBall: count == 15, obstacles: [
                            CGRect(x: 4, y: 0, width: 120, height: 44),
                            CGRect(x: size.width - 48, y: 0, width: 44, height: 44)
                          ], padPerspective: perspective)
                }
                let base = palette(false), plan = palette(true)
                XCTAssertTrue(plan.fits)
                XCTAssertEqual(base.bottomY, table.minY)
                XCTAssertEqual(plan.diameter, base.diameter)
                XCTAssertEqual(plan.targetWidth, base.targetWidth)
                let expected = size.width > size.height ? DailyLayoutMetrics.headerHeight / 2 : base.centerY
                XCTAssertEqual(plan.centerY, expected)
                let hit = try XCTUnwrap(plan.controlLayoutProtectionFrames(table: table).first)
                XCTAssertEqual(hit.midY, expected)
                XCTAssertEqual(hit.midX, table.midX)
                XCTAssertEqual(hit.height, 44)
                XCTAssertGreaterThanOrEqual(hit.minY, 0)
            }
        }
    }

    func testPadPerspectivePaletteReservesFullCapacityBelowBusyNavigation() throws {
        let size = CGSize(width: 760, height: 650)
        let table = CGRect(x: 72, y: 148, width: 616, height: 350)
        let title = CGRect(x: 4, y: 0, width: 120, height: 44)
        for count in [1, 15] {
            let plan = DailyLayoutMetrics.Palette(size: size, sideInset: 4, table: table,
                targetCount: count, chineseEightBall: true, obstacles: [title],
                capacityCount: 15, padPerspective: true)
            let hit = try XCTUnwrap(plan.controlLayoutProtectionFrames(table: table).first)
            XCTAssertEqual(hit.minY, title.maxY + Spacing.xs)
            XCTAssertLessThan(plan.bottomY, table.minY)
            XCTAssertEqual(plan.diameter, 36)
        }
    }

    func testTrailingReadoutReservationKeepsTableGapAndPhoneActionPositions() {
        for (width, height, safe) in [(667.0, 375.0, 0.0), (844.0, 390.0, 47.0), (1024.0, 375.0, 0.0)] {
            let size = CGSize(width: width, height: height)
            let original = DailyLayoutMetrics.Foundation(size: size,
                leadingSafeArea: safe, trailingSafeArea: safe, halfLength: 1.405481,
                halfWidth: 0.7775, instrumentHeight: 258)
            for readoutWidth in [70.0, 80.0, 100.0] {
                let layout = DailyLayoutMetrics.Foundation(size: size,
                    leadingSafeArea: safe, trailingSafeArea: safe, halfLength: 1.405481,
                    halfWidth: 0.7775, instrumentHeight: 258, trailingContentWidth: readoutWidth)
                let readoutLeft = layout.right.maxX - readoutWidth
                XCTAssertGreaterThanOrEqual(readoutLeft - layout.table.maxX, 8 - 1e-8,
                    "The actual readout, not a narrower wrapper, must clear the table")
                XCTAssertLessThanOrEqual(layout.right.maxX, width - max(safe, 4) + 1e-8)
                XCTAssertEqual(layout.left.midX, original.left.midX, accuracy: 1e-8)
                XCTAssertEqual(layout.right.midX, original.right.midX, accuracy: 1e-8)
                XCTAssertEqual(layout.right.midY, original.right.midY, accuracy: 1e-8)
                XCTAssertEqual(layout.table.width / layout.table.height,
                    original.table.width / original.table.height, accuracy: 1e-8)
                XCTAssertTrue(layout.fits)
            }
        }
    }

    func testFewerPaletteBallsDoNotGrowOnTheSameTable() {
        let size = CGSize(width: 1180, height: 820)
        for (width, expected): (CGFloat, CGFloat) in [(274, 25), (531, 30), (900, 36)] {
            let table = CGRect(x: (size.width - width) / 2, y: 100, width: width, height: 600)
            let plans = [3, 4, 9, 15].map {
                DailyLayoutMetrics.Palette(size: size, sideInset: 4, table: table,
                    targetCount: $0, chineseEightBall: false, obstacles: [])
            }
            for plan in plans {
                XCTAssertEqual(plan.diameter, expected)
                XCTAssertTrue(plan.fits)
                XCTAssertFalse(plan.twoRows)
            }
            XCTAssertLessThan(plans[0].targetWidth, plans[2].targetWidth)
            XCTAssertLessThan(plans[2].targetWidth, plans[3].targetWidth)
        }
    }

    func testNarrowWindowNineBallPaletteStaysWithinTableWidth() {
        // Reproduces the reported floating iPad window: 36pt faces made the
        // nine-ball strip wider than the actual table despite fitting the window.
        let table = CGRect(x: 130, y: 110, width: 274, height: 490)
        let plan = DailyLayoutMetrics.Palette(size: CGSize(width: 534, height: 640),
            sideInset: 4, table: table, targetCount: 9, chineseEightBall: false, obstacles: [])
        XCTAssertEqual(plan.diameter, 25)
        XCTAssertLessThan(plan.targetWidth, table.width)
        XCTAssertTrue(plan.fits)
        XCTAssertFalse(plan.twoRows)
        XCTAssertGreaterThanOrEqual(plan.rowHeight, 29)
    }

    func testThreeRowStatusFitsCompactPaletteCornerWithoutShrinking() {
        let status = CGRect(x: 582, y: 1.5, width: 32, height: 41)
        let palette = CGRect(x: 84.5, y: 45, width: 498, height: 34)
        XCTAssertTrue(DailyDeviceStatus.fits(status, in: CGRect(x: 0, y: 0, width: 667, height: 375),
                                            obstacles: [palette], clearance: 2))
        XCTAssertFalse(DailyDeviceStatus.fits(status, in: CGRect(x: 0, y: 0, width: 667, height: 375),
                                             obstacles: [palette.offsetBy(dx: 0, dy: -2)], clearance: 2))
    }

    func testDeviceClockRollsOverInLocalTime() {
        let utc = TimeZone(secondsFromGMT: 0)!
        XCTAssertEqual(DailyDeviceStatus.clockText(Date(timeIntervalSince1970: 86399), timeZone: utc), "23:59")
        XCTAssertEqual(DailyDeviceStatus.clockText(Date(timeIntervalSince1970: 86400), timeZone: utc), "00:00")
        XCTAssertEqual(DailyDeviceStatus.clockText(Date(timeIntervalSince1970: 86400), timeZone: TimeZone(secondsFromGMT: 28800)!), "08:00")
    }

    func testDeviceBatteryUnknownDoesNotBecomeFullOrEmpty() {
        XCTAssertNil(DailyDeviceStatus.fraction(level: -1, state: .unknown))
        XCTAssertNil(DailyDeviceStatus.fraction(level: 0.8, state: .unknown))
        for value: Float in [-1, 1.1, .nan, .infinity] {
            XCTAssertNil(DailyDeviceStatus.fraction(level: value, state: .unplugged))
        }
        XCTAssertEqual(DailyDeviceStatus.fraction(level: 0, state: .unplugged), 0)
        XCTAssertEqual(DailyDeviceStatus.fraction(level: 1, state: .full), 1)
        XCTAssertEqual(DailyDeviceStatus.fraction(level: 0.5, state: .charging), 0.5)
    }

    func testDeviceStatusDoesNotOverlapOrResizeOtherContent() {
        let bounds = CGRect(x: 0, y: 0, width: 667, height: 375)
        let status = CGRect(x: 582, y: 7, width: 32, height: 30)
        XCTAssertTrue(DailyDeviceStatus.fits(status, in: bounds,
            obstacles: [CGRect(x: 100, y: 45, width: 500, height: 30)]))
        XCTAssertFalse(DailyDeviceStatus.fits(status, in: bounds,
            obstacles: [CGRect(x: 100, y: 0, width: 500, height: 44)]))
        XCTAssertFalse(DailyDeviceStatus.fits(status, in: CGRect(x: 0, y: 0, width: 600, height: 375), obstacles: []))
    }

    func testC51PaletteCapacityWithoutTableFeedback() {
        for count in [4, 5, 6, 9, 15] {
            for width in stride(from: CGFloat(320), through: 1400, by: 10) {
                for height: CGFloat in [350, 800, 1180] {
                    let size = CGSize(width: width, height: height)
                    let reserved = DailyLayoutMetrics.FoundationReservation(width: width - 8,
                        targetCount: count, chineseEightBall: count == 15,
                        titleWidth: 92, actionWidth: 138,
                        prefersSeparateRow: height > width || height >= 600,
                        separateWidth: width > height && height < 600 ? width - 144 : nil)
                    let f = DailyLayoutMetrics.Foundation(size: size, leadingSafeArea: 0, trailingSafeArea: 0,
                        halfLength: CameraRig.defaultTableOuterHalfLength,
                        halfWidth: CameraRig.defaultTableOuterHalfWidth,
                        instrumentHeight: 259, palette: reserved)
                    let obstacles = [CGRect(x: 4, y: 0, width: 44, height: 44),
                        CGRect(x: 36, y: 13, width: 60, height: 18),
                        CGRect(x: width - 48, y: 0, width: 44, height: 44), f.left, f.right]
                    let p = DailyLayoutMetrics.Palette(size: size, sideInset: 4, table: f.table,
                        targetCount: count, chineseEightBall: count == 15, obstacles: obstacles)
                    XCTAssertLessThanOrEqual(p.diameter, 36)
                    XCTAssertGreaterThanOrEqual(p.diameter, 25)
                    if width >= height { XCTAssertFalse(p.twoRows, "Landscape never wraps") }
                    if p.fits {
                        let grid = CGRect(x: f.table.midX - p.targetWidth / 2, y: f.table.minY - p.height,
                                          width: p.targetWidth, height: p.height)
                        XCTAssertGreaterThanOrEqual(grid.minX, 4)
                        XCTAssertLessThanOrEqual(grid.maxX + (p.wingWidth > 0 ? 4 + p.wingWidth : 0), width - 4)
                        XCTAssertGreaterThanOrEqual(grid.minY, 0)
                        XCTAssertEqual(grid.maxY, f.table.minY, accuracy: 0.001)
                        for obstacle in obstacles { XCTAssertFalse(grid.intersects(obstacle)) }
                    }
                }
            }
        }
    }

    func testC51CompactHeaderUsesGlyphBoundsAndReportsImpossibleLandscape() {
        let table = CGRect(x: 68, y: 79, width: 531, height: 296)
        let obstacles = [CGRect(x: 4, y: 0, width: 44, height: 44),
            CGRect(x: 36, y: 13, width: 60, height: 18),
            CGRect(x: 619, y: 0, width: 44, height: 44),
            CGRect(x: 4, y: 61, width: 60, height: 314),
            CGRect(x: 603, y: 61, width: 60, height: 314)]
        let p = DailyLayoutMetrics.Palette(size: CGSize(width: 667, height: 375), sideInset: 4,
            table: table, targetCount: 15, chineseEightBall: true, obstacles: obstacles)
        XCTAssertEqual(p.diameter, 30)
        XCTAssertFalse(p.twoRows)
        XCTAssertTrue(p.fits)
        let constrained = DailyLayoutMetrics.Palette(size: CGSize(width: 400, height: 350), sideInset: 4,
            table: CGRect(x: 100, y: 44, width: 200, height: 112), targetCount: 15,
            chineseEightBall: true, obstacles: [])
        XCTAssertFalse(constrained.fits)
        XCTAssertFalse(constrained.twoRows)
    }

    func testCameraLaneCentersAllFourControlsOnMeasuredOuterShell() {
        // Readout/type size changes the shell height independently of ruler travel.
        for rulerHeight: CGFloat in [120, 144, 200] {
            for shellHeight: CGFloat in [166, 190, 246, 280] {
                let column = CGRect(x: 600, y: 44, width: 60, height: 360)
                let shell = CGRect(x: 8, y: 70, width: 44, height: shellHeight)
                let lane = DailyLayoutMetrics.CameraLane(column: column,
                    rulerHeight: rulerHeight, powerShell: shell, stackHeight: 188)
                let controls = CGRect(origin: CGPoint(x: lane.offset.width, y: lane.offset.height), size: CGSize(width: 44, height: 188))
                XCTAssertEqual(controls.midY, shell.midY, accuracy: 0.001)
                XCTAssertEqual(controls.maxX, column.width / 2 - 22 - (rulerHeight < 144 ? 4 : 8), accuracy: 0.001)
                XCTAssertLessThan(controls.maxX, shell.minX)
                XCTAssertFalse(lane.isOuter)
            }
        }
    }

    func testPaletteWrapPreservesAllSlotsWithoutReducingBallFaces() {
        for count in [4, 5, 6, 9, 15] {
            for width in stride(from: CGFloat(280), through: 1300, by: 1) {
                let p = DailyLayoutMetrics.FoundationReservation(width: width, targetCount: count,
                    chineseEightBall: count == 15, titleWidth: 92, actionWidth: 138,
                    prefersSeparateRow: true)
                XCTAssertGreaterThanOrEqual(p.diameter, 25)
                if p.fits { XCTAssertLessThanOrEqual(p.totalWidth, width + 1e-8) }
                XCTAssertFalse(p.sharesNavigation)
            }
        }
        let narrow = DailyLayoutMetrics.FoundationReservation(width: 412, targetCount: 15,
            chineseEightBall: true, titleWidth: 92, actionWidth: 138, prefersSeparateRow: true)
        XCTAssertTrue(narrow.twoRows)
        XCTAssertEqual(narrow.targetWidth, 7 * 27 + 8)
        XCTAssertEqual(narrow.height, 62)
        let wide = DailyLayoutMetrics.FoundationReservation(width: 592, targetCount: 15,
            chineseEightBall: true, titleWidth: 92, actionWidth: 138, prefersSeparateRow: true)
        XCTAssertFalse(wide.twoRows)
    }

    func testDailyCardUsesAvailableInnerSpaceAndLeavesSharedDefaultUnchanged() {
        for width in stride(from: CGFloat(210), through: 650, by: 3) {
            let rect = CGRect(x: 10, y: 20, width: width, height: 700)
            let pad = DailyLayoutMetrics.SpinPad(playingRect: rect, displayScale: 2, maximumExtent: 310)
            XCTAssertTrue(pad.fits)
            XCTAssertLessThanOrEqual(pad.extent, min(width, 310))
            XCTAssertGreaterThanOrEqual(pad.extent - 2 * SpinPadLayout.keyHit - 16, 104)
            let original = DailyLayoutMetrics.SpinPad(playingRect: rect, displayScale: 2)
            XCTAssertLessThanOrEqual(original.extent, 264)
        }
    }

    func testFoundationKeepsRealRatioSymmetricLanesAndBoundedControls() {
        for width in stride(from: CGFloat(360), through: 1400, by: 23) {
            for height in stride(from: CGFloat(300), through: 1400, by: 29) {
                let f = DailyLayoutMetrics.Foundation(size: .init(width: width, height: height),
                    leadingSafeArea: 0, trailingSafeArea: 0, halfLength: 1.405481, halfWidth: 0.7775,
                    instrumentHeight: 258)
                XCTAssertEqual(f.table.width / f.table.height,
                    f.rotated ? 0.7775 / 1.405481 : 1.405481 / 0.7775, accuracy: 1e-9)
                XCTAssertEqual(f.table.minX - f.left.midX, f.right.midX - f.table.maxX, accuracy: 1e-9)
                XCTAssertEqual(f.left.minY, f.right.minY)
                XCTAssertEqual(f.stage.midX, f.table.midX)
                XCTAssertEqual(f.stage.midY, f.table.midY)
                XCTAssertEqual(f.table.width * CGFloat(CameraRig.rotatedFitMargin), f.stage.width, accuracy: 1e-9)
                XCTAssertTrue([120, 144].contains(f.rulerLength))
                if f.fits {
                    XCTAssertGreaterThanOrEqual(f.left.minX, 4 - 1e-8)
                    XCTAssertLessThanOrEqual(f.right.maxX, width - 4 + 1e-8)
                    XCTAssertLessThanOrEqual(f.left.maxY, height + 1e-8)
                    XCTAssertGreaterThanOrEqual(f.table.minY, 44)
                    XCTAssertLessThanOrEqual(f.table.maxY, height + 1e-8)
                }
            }
        }
    }

    func testFoundationReferenceCapacitiesAndSafeArea() {
        for (w,h,safe) in [(667.0,375.0,0.0),(874,382,62),(956,420,62),(1210,809,0),(834,1153,0),(1024,719,0),(760,735,0)] {
            let f = DailyLayoutMetrics.Foundation(size: .init(width:w,height:h),
                leadingSafeArea:safe,trailingSafeArea:safe,halfLength:1.405481,halfWidth:0.7775,instrumentHeight:258)
            XCTAssertTrue(f.fits, "\(w)x\(h)")
            XCTAssertGreaterThanOrEqual(f.left.minX, safe - 1e-8)
            XCTAssertLessThanOrEqual(f.right.maxX,w-safe+1e-8)
            if h > w { XCTAssertEqual(f.left.midY, f.table.midY, accuracy: 0.5) }
            if h == 375 { XCTAssertEqual(f.rulerLength,120); XCTAssertFalse(f.horizontalActions) }
            if w == 874 { XCTAssertEqual(f.rulerLength,144); XCTAssertEqual(f.topDiameter,48) }
            if w == 956 { XCTAssertEqual(f.rulerLength,144); XCTAssertEqual(f.topDiameter,56) }
        }
    }

    func testSpaceProtectsReferenceAndUsesDockOnlyForLargerProportionalTable() {
        func space(_ width: CGFloat, _ height: CGFloat, safe: CGFloat = 0) -> DailyLayoutMetrics.Space {
            DailyLayoutMetrics.Space(size: CGSize(width: width, height: height), trailingSafeArea: safe,
                halfLength: 1.4055, halfWidth: 0.7995, instrumentHeight: 258, displayScale: 3)
        }
        let pro = space(750, 402, safe: 62)
        XCTAssertFalse(pro.docked)
        XCTAssertEqual(pro.stage, CGRect(x: 68, y: 36, width: 614, height: 358))
        XCTAssertEqual(pro.topDiameter, 48)
        XCTAssertEqual(pro.auxiliarySize, 44)
        // Loaded USDZ has a narrower outer Z extent than the bootstrap fallback.
        let loadedPro = DailyLayoutMetrics.Space(size: CGSize(width: 750, height: 402), trailingSafeArea: 62,
            halfLength: 1.4055, halfWidth: 0.7775, instrumentHeight: 257.6667, displayScale: 3)
        XCTAssertEqual(loadedPro.left.minY, 44)
        XCTAssertFalse(loadedPro.controls.horizontalActions)
        XCTAssertTrue(space(320, 800).isLimited, "Tall height cannot compensate for an unusably narrow playfield")
        XCTAssertTrue(space(600, 300).isLimited, "A short container cannot clip the instruments")
        for (width, height, safe) in [(CGFloat(750), CGFloat(402), CGFloat(62)), (667, 375, 0),
                                      (832, 440, 62), (1210, 834, 0), (760, 760, 0)] {
            XCTAssertFalse(space(width, height, safe: safe).isLimited)
        }
        let square = space(760, 760)
        XCTAssertTrue(square.docked)
        XCTAssertEqual(square.strikeSize, 72)
        XCTAssertEqual(square.columnWidth, 60)
        XCTAssertGreaterThan(square.dockTableWidth, square.sideTableWidth)
        XCTAssertGreaterThanOrEqual(square.left.minY, square.stage.maxY + 16)
        XCTAssertGreaterThanOrEqual(square.right.minX, square.left.maxX + 8)
        XCTAssertLessThanOrEqual(square.right.maxX + 48, 760)
        let maxPhone = space(832, 440, safe: 62)
        XCTAssertFalse(maxPhone.docked)
        XCTAssertEqual(maxPhone.stage.width, 696, "Button growth cannot steal stage width")
        XCTAssertGreaterThan(maxPhone.topDiameter, pro.topDiameter)
        XCTAssertLessThan(maxPhone.topDiameter, maxPhone.strikeSize)
        XCTAssertEqual(DailyLayoutMetrics.rulerHeight, 144)
        for width in stride(from: CGFloat(480), through: 1400, by: 20) {
            for height in stride(from: CGFloat(375), through: 1100, by: 25) {
                let candidate = space(width, height)
                if candidate.docked {
                    XCTAssertGreaterThan(candidate.dockTableWidth, candidate.sideTableWidth)
                    XCTAssertLessThanOrEqual(candidate.stage.maxY + 16, candidate.left.minY + 0.001)
                    XCTAssertLessThanOrEqual(candidate.right.maxY, height + 0.001)
                }
                XCTAssertLessThanOrEqual(candidate.topDiameter, 56)
                XCTAssertLessThanOrEqual(candidate.auxiliarySize, 48)
            }
        }
    }

    func testDailySpinCardFitsInnerRailsAndStopsGrowingAtReferenceSize() {
        for scale in [CGFloat(2), 3] {
            for height in stride(from: CGFloat(148), through: 900, by: 0.5) {
                let inner = CGRect(x: 23, y: 61, width: height * 2, height: height)
                let card = DailyLayoutMetrics.SpinPad(playingRect: inner, displayScale: scale)
                XCTAssertTrue(card.fits)
                XCTAssertLessThanOrEqual(card.extent, inner.height)
                XCTAssertLessThanOrEqual(card.extent, 264)
                XCTAssertGreaterThanOrEqual(card.extent - 104, 44)
                if height >= 264 { XCTAssertEqual(card.extent, 264) }

            }
            for delta in [-1 / scale, CGFloat(0), 1 / scale] {
                let inner = CGRect(x: 0, y: 0, width: 600, height: 264 + delta)
                let fit = DailyLayoutMetrics.SpinPad(playingRect: inner, displayScale: scale)
                XCTAssertEqual(fit.extent, min(264, 264 + delta), accuracy: 1e-10)
            }
        }
        XCTAssertFalse(DailyLayoutMetrics.SpinPad(playingRect: .zero, displayScale: 3).fits)
        XCTAssertFalse(DailyLayoutMetrics.SpinPad(playingRect: CGRect(x: 0, y: 0, width: 200, height: 147), displayScale: 3).fits)
    }

    func testControlCapacityPreservesProAndFitsSEWithoutShorteningRulers() {
        let pro = DailyLayoutMetrics.Controls(stageHeight: 358, instrumentHeight: 257.9167, displayScale: 3)
        XCTAssertEqual(pro.verticalPadding, 8)
        XCTAssertFalse(pro.horizontalActions)
        XCTAssertEqual(pro.minimumRequiredHeight, 340)
        let se = DailyLayoutMetrics.Controls(stageHeight: 331, instrumentHeight: 258.25, displayScale: 2)
        XCTAssertTrue(se.horizontalActions)
        XCTAssertEqual(se.minimumRequiredHeight, 322.25)
        XCTAssertEqual(se.verticalPadding, 4)
        XCTAssertTrue(se.fitsWithoutPadding)
        XCTAssertLessThanOrEqual(se.minimumRequiredHeight + 2 * se.verticalPadding, 331)
        let bootstrap = DailyLayoutMetrics.Controls(stageHeight: 331, instrumentHeight: 259, displayScale: 2)
        XCTAssertEqual(bootstrap.verticalPadding, se.verticalPadding)
        XCTAssertEqual(DailyLayoutMetrics.rulerHeight, 144)
        let max = DailyLayoutMetrics.Controls(stageHeight: 396, instrumentHeight: 257.9167, displayScale: 3)
        XCTAssertEqual(max.verticalPadding, 8)
        XCTAssertFalse(max.horizontalActions)
    }

    func testControlPaddingNeverSpendsMoreHeightThanAvailableAcrossDisplayPixels() {
        for scale in [CGFloat(1), 2, 3] {
            // Right column: independent 258.25 + 4 gap + 60 strike = 322.25.
            for extra in [CGFloat(-1), 0, 1 / scale, 8.75, 16, 100] {
                let available = 322.25 + extra
                let result = DailyLayoutMetrics.Controls(stageHeight: available,
                    instrumentHeight: 258.25, displayScale: scale)
                XCTAssertGreaterThanOrEqual(result.verticalPadding, 0)
                XCTAssertLessThanOrEqual(result.verticalPadding, 8)
                XCTAssertEqual(result.verticalPadding * scale, floor(result.verticalPadding * scale))
                XCTAssertEqual(result.fitsWithoutPadding, extra >= 0)
                if result.fitsWithoutPadding {
                    XCTAssertLessThanOrEqual(result.minimumRequiredHeight + 2 * result.verticalPadding, available)
                }
            }
        }
        let below = DailyLayoutMetrics.Controls(stageHeight: 357.999, instrumentHeight: 258.25, displayScale: 3)
        let at = DailyLayoutMetrics.Controls(stageHeight: 358, instrumentHeight: 258.25, displayScale: 3)
        XCTAssertTrue(below.horizontalActions)
        XCTAssertFalse(at.horizontalActions)
        XCTAssertEqual(at.minimumRequiredHeight, 340, "Both columns, including stacked left actions, must fit")
    }

    func testInvalidControlProposalsRemainFiniteAndReportInsufficientCapacity() {
        for height in [CGFloat(-1), 0, .nan, .infinity] {
            for instrument in [CGFloat(-1), 0, .nan, .infinity] {
                for scale in [CGFloat(0), -1, .nan, .infinity] {
                    let result = DailyLayoutMetrics.Controls(stageHeight: height, instrumentHeight: instrument, displayScale: scale)
                    XCTAssertTrue(result.minimumRequiredHeight.isFinite)
                    XCTAssertEqual(result.verticalPadding, 0)
                    XCTAssertFalse(result.fitsWithoutPadding)
                }
            }
        }
    }

    func testSettingsAnchorAndCapacityKeepSpinCardCentred() {
        for width in stride(from: CGFloat(320), through: 1366, by: 7) {
            for safe in [CGFloat(0), 44, 62] {
                for y in [CGFloat(70), 450] {
                    let card = CGRect(x: width / 2 - 121, y: y, width: 242, height: 242)
                    let panel = DailyLayoutMetrics.Panels(pageWidth: width, trailingSafeArea: safe, spinFrame: card)
                    XCTAssertEqual(panel.settingsLeading + panel.settingsWidth, width - max(4, safe), accuracy: 0.001)
                    XCTAssertGreaterThanOrEqual(panel.settingsLeading, max(4, safe))
                    XCTAssertGreaterThanOrEqual(panel.settingsWidth, 44)
                    XCTAssertLessThanOrEqual(panel.settingsWidth, 252)
                    if y == 450 { XCTAssertEqual(panel.settingsWidth, min(252, width - 2 * max(4, safe))) }
                }
            }
        }
        let se = DailyLayoutMetrics.Panels(pageWidth: 667, trailingSafeArea: 0,
            spinFrame: CGRect(x: 212.5, y: 80, width: 242, height: 242))
        XCTAssertEqual(se.settingsWidth, 202)
        XCTAssertEqual(se.settingsLeading, 461)
        XCTAssertEqual(DailyLayoutMetrics.Panels.top, 44 + 2)
    }

    func testSettingsViewportRespectsMeasuredStrikeWithoutMovingNaturalContent() {
        let plan = DailyLayoutMetrics.Panels(pageWidth: 667, trailingSafeArea: 0,
            spinFrame: CGRect(x: 212.5, y: 80, width: 242, height: 242))
        for y in stride(from: CGFloat(160), through: 500, by: 0.5) {
            let strike = CGRect(x: 610, y: y, width: 44, height: 44)
            let available = plan.settingsHeight(pageHeight: 375, strikeFrame: strike)
            XCTAssertLessThanOrEqual(46 + available + 8, min(y, 375))
            XCTAssertGreaterThanOrEqual(available, 0)
        }
        XCTAssertEqual(plan.settingsHeight(pageHeight: 375, strikeFrame: .null), 321)
        XCTAssertEqual(plan.settingsHeight(pageHeight: 375, strikeFrame: CGRect(x: 0, y: 100, width: 44, height: 44)), 321)
    }

    private typealias Header = DailyLayoutMetrics.Header
    private let regularTitle: CGFloat = 60
    private let compactTitle: CGFloat = 52

    private func plan(_ width: CGFloat, balls: Int = 15, leading: CGFloat = 62,
                      trailing: CGFloat = 24) -> Header {
        Header(width: width, targetCount: balls, separators: balls == 15 ? 10 : 0,
               regularTitleWidth: regularTitle, compactTitleWidth: compactTitle,
               leadingAllowance: leading, trailingExtension: trailing)
    }

    private func threshold(_ style: Header.Style, balls: Int = 15,
                           leading: CGFloat, trailing: CGFloat) -> CGFloat {
        Header.minimumWidth(targetCount: balls, separators: balls == 15 ? 10 : 0,
                            style: style, titleWidth: style == .regular ? regularTitle : compactTitle,
                            leadingAllowance: leading, trailingExtension: trailing)
    }

    func testQualifiedProAndUninsetSmallPhonePreserveDesignIntent() {
        let pro = plan(750)
        XCTAssertEqual(pro.presentation, .fullRow)
        XCTAssertEqual(pro.style, .regular)
        XCTAssertEqual(pro.paletteWidth, 586, accuracy: 0.001)
        XCTAssertEqual(pro.titleShift, 12)
        let small = plan(667, leading: 0, trailing: 0)
        XCTAssertEqual(small.presentation, .fullRow)
        XCTAssertEqual(small.style, .compact)
        XCTAssertEqual(small.titleShift, 0, "An uninset back button must not shift outside the window")
    }

    func testBothStyleCapacityBoundariesRespectTMinusOneTAndTPlusOne() {
        for leading in [CGFloat(0), 62] {
            for trailing in [CGFloat(0), 24] {
                let regularT = threshold(.regular, leading: leading, trailing: trailing)
                XCTAssertEqual(plan(regularT - 1, leading: leading, trailing: trailing).style, .compact)
                for width in [regularT, regularT + 1] {
                    let result = plan(width, leading: leading, trailing: trailing)
                    XCTAssertEqual(result.style, .regular)
                    XCTAssertEqual(result.presentation, .fullRow)
                }
                let compactT = threshold(.compact, leading: leading, trailing: trailing)
                XCTAssertNotEqual(plan(compactT - 1, leading: leading, trailing: trailing).presentation, .fullRow)
                for width in [compactT, compactT + 1] {
                    XCTAssertEqual(plan(width, leading: leading, trailing: trailing).presentation, .fullRow)
                }
            }
        }
    }

    func testFullRowsKeepVisibleTitleAndActualBallHitsClearOfActions() {
        for balls in [4, 5, 6, 9, 15] {
            for leading in [CGFloat(0), 62] {
                for trailing in [CGFloat(0), 24] {
                    for width in [CGFloat(400), 600, 667, 739, 740, 750, 900] {
                        let result = plan(width, balls: balls, leading: leading, trailing: trailing)
                        guard result.presentation == .fullRow else { continue }
                        let paletteStart = (width - result.paletteWidth) / 2
                        let hitWidth = result.style.diameter + 2
                        let cueHitStart = paletteStart + 4
                        let titleWidth = result.style == .regular ? regularTitle : compactTitle
                        let allowedExistingFit: CGFloat = result.style == .regular ? 2 : 0
                        let titleVisibleEnd = -result.titleShift + 44 - 12 + titleWidth - allowedExistingFit
                        XCTAssertGreaterThanOrEqual(cueHitStart - titleVisibleEnd, 2 - 0.001)
                        XCTAssertGreaterThanOrEqual(-result.titleShift, -leading)
                        let lastBallHitEnd = paletteStart + result.paletteWidth - hitWidth - 16
                        // The 1pt outline is part of the measured mode envelope.
                        let actionsStart = width + trailing - (2 * result.style.modeSegmentWidth + 6 + 44 + 1)
                        XCTAssertGreaterThanOrEqual(actionsStart - lastBallHitEnd, 2 - 0.001)
                        XCTAssertGreaterThanOrEqual(cueHitStart, 0)
                        XCTAssertLessThanOrEqual(lastBallHitEnd, width + trailing)
                    }
                }
            }
        }
    }

    func testFewerBallsAndMoreSafeSpaceNeverDemandMoreWidth() {
        for style in [Header.Style.regular, .compact] {
            var previous: CGFloat = 0
            for balls in [4, 5, 6, 9, 15] {
                let current = threshold(style, balls: balls, leading: 0, trailing: 0)
                XCTAssertGreaterThan(current, previous, "Adding roster slots must consume capacity")
                previous = current
                XCTAssertLessThanOrEqual(threshold(style, balls: balls, leading: 62, trailing: 24), current)
            }
        }
        XCTAssertEqual(plan(600, balls: 4).style, .regular,
                       "Short rosters can retain normal faces without a device-width classification")
        XCTAssertNotEqual(plan(600, balls: 15).presentation, .fullRow)
    }

    func testOverflowReservesFixedActionsAndACompleteTargetSlot() {
        var scrollingCases = 0
        for trailing in [CGFloat(0), 24] {
            for width in stride(from: CGFloat(0), through: CGFloat(650), by: CGFloat(1)) {
                let result = plan(width, leading: 0, trailing: trailing)
                guard result.presentation == .scrolling else { continue }
                scrollingCases += 1
                XCTAssertGreaterThanOrEqual(result.leadingWidth, 44, "Return remains a full interaction slot")
                XCTAssertGreaterThanOrEqual(result.targetViewportWidth, 52,
                                           "One 44pt target plus both shell insets must be revealable")
                let cueStart = result.leadingWidth + 4
                let targetStart = cueStart + 52 + 4
                let targetEnd = targetStart + result.targetViewportWidth
                let modeStart = targetEnd + 4
                let actionsEnd = modeStart + 66 + 44
                XCTAssertLessThanOrEqual(actionsEnd, width + trailing + 0.001)
                XCTAssertGreaterThanOrEqual(modeStart - targetEnd, 4,
                                           "A 1pt outline must not consume the whole inter-group gap")
                XCTAssertEqual(Header.overflowSlotWidth, 44,
                               "Overflow must reserve separate standard interaction slots")
            }
        }
        XCTAssertGreaterThan(scrollingCases, 0, "This test must exercise the actual overflow presentation")
    }

    func testWidthRoundTripHasNoHistoryAndTinyWidthsStayFinite() {
        let original = plan(750)
        for width in [CGFloat(667), 300, 44, 0, -1, CGFloat.leastNormalMagnitude, CGFloat.nan, CGFloat.infinity] {
            let result = plan(width, leading: 0, trailing: 0)
            XCTAssertTrue(result.paletteWidth.isFinite)
            XCTAssertTrue(result.leadingWidth.isFinite)
            XCTAssertTrue(result.targetViewportWidth.isFinite)
            XCTAssertGreaterThanOrEqual(result.targetViewportWidth, 0)
            if width < 44 { XCTAssertEqual(result.presentation, .limited) }
            let restored = plan(750)
            XCTAssertEqual(restored.style, original.style)
            XCTAssertEqual(restored.presentation, original.presentation)
            XCTAssertEqual(restored.paletteWidth, original.paletteWidth)
            XCTAssertEqual(restored.titleShift, original.titleShift)
        }
    }
}

extension DailyLayoutMetricsTests {
    func testTeachingInformationUsesUnzoomedInnerFrameAcrossWindowShapes() {
        for size in [CGSize(width: 874, height: 402), CGSize(width: 667, height: 375),
                     CGSize(width: 1180, height: 820), CGSize(width: 820, height: 1180)] {
            let halfLength = CameraRig.defaultTableOuterHalfLength
            let halfWidth = CameraRig.defaultTableOuterHalfWidth
            let foundation = DailyLayoutMetrics.Foundation(size: size, leadingSafeArea: 0, trailingSafeArea: 0,
                halfLength: halfLength, halfWidth: halfWidth,
                instrumentHeight: DailyLayoutMetrics.Controls.initialInstrumentHeight)
            let instruments = BTTeachingInstrumentLayout(foundation: foundation)
            let points = foundation.table.height / CGFloat(2 * (foundation.rotated ? halfLength : halfWidth))
            let layout = BTTeachingPageLayout(stageSize: foundation.stage.size, rotated: foundation.rotated,
                pointsPerMetre: points, instruments: instruments, spinPadPresented: false)
            // Independently use the same orthographic fit used by the native 2D camera.
            let scale = CameraRig.landscapeOrthographicScale(viewSize: foundation.stage.size,
                halfLength: foundation.rotated ? halfWidth : halfLength,
                halfWidth: foundation.rotated ? halfLength : halfWidth)!
            let nativePoints = foundation.stage.height / CGFloat(2 * scale)
            let innerHeight = CGFloat(foundation.rotated ? AngleSceneCalculator.innerLength : AngleSceneCalculator.innerWidth) * nativePoints
            XCTAssertEqual(layout.informationTop, (foundation.stage.height - innerHeight) / 2 + Spacing.md, accuracy: 0.001)
            XCTAssertEqual(layout.innerRect.midX, foundation.stage.width / 2, accuracy: 0.001)
            XCTAssertEqual(layout.innerRect.midY, foundation.stage.height / 2, accuracy: 0.001)
            XCTAssertGreaterThan(layout.informationTop, layout.innerRect.minY)
            XCTAssertEqual(instruments.rulerLength, foundation.rulerLength)
            XCTAssertEqual(instruments.rulerWidth, 32)
            XCTAssertEqual(instruments.topDiameter, foundation.topDiameter)
            XCTAssertEqual(instruments.strikeDiameter, 60)
        }
    }

    func testTeachingSpinEditorSuppressesOnlyOrdinaryInformation() {
        let notice = BTTeachingInformation(text: "已恢复上一杆")
        let readout = BTTeachingInformation(text: "①球：1号球", kind: .readout)
        XCTAssertTrue(notice.isVisible(spinPadPresented: false))
        XCTAssertFalse(notice.isVisible(spinPadPresented: true))
        XCTAssertTrue(readout.isVisible(spinPadPresented: true))
        XCTAssertFalse(BTTeachingInformation(text: " \n").isVisible(spinPadPresented: false))
        XCTAssertEqual(notice.effectiveSymbol, "info.circle")
        XCTAssertNil(readout.effectiveSymbol)
        XCTAssertEqual(BTTeachingInformation(text: "完成", symbol: "checkmark.circle").effectiveSymbol, "checkmark.circle")
    }

    func testTeachingTemporaryViewCannotEnablePrimaryOrParameterActions() {
        for hostEnabled in [false, true] {
            XCTAssertFalse(BTTeachingInstrumentLayout.effectiveEnabled(hostEnabled, temporaryTopDownActive: true))
            XCTAssertEqual(BTTeachingInstrumentLayout.effectiveEnabled(hostEnabled, temporaryTopDownActive: false), hostEnabled)
        }
    }

    func testTitleCapacityPolicyKeepsFullOrUnknownInventoryOnLegacyLayout() {
        for maximum in [nil, 15, 16] as [Int?] {
            XCTAssertNil(BTTablePageTitleLayout.singleLineLimit(maximumBallCount: maximum))
            XCTAssertEqual(BTTablePageTitleLayout.capacityWidth("六字球形练习", maximumBallCount: maximum,
                legacyWidth: 60, availableWidth: 200), 60)
        }
        for maximum in [1, 3, 9, 14] {
            XCTAssertEqual(BTTablePageTitleLayout.singleLineLimit(maximumBallCount: maximum), 6)
            let width = BTTablePageTitleLayout.capacityWidth("六字球形练习", maximumBallCount: maximum,
                legacyWidth: 60, availableWidth: 200)
            XCTAssertGreaterThan(width, 60)
            XCTAssertNil(BTTablePageTitleLayout("六字球形练习", width: width, maximumSingleLineUnits: 6).lower)
        }
    }

    func testCapacityTitlesRespectSixUnitsAndAvailableWidth() {
        for text in ["六字球形练习", "2D五字球形练"] {
            XCTAssertEqual(BTTablePageTitleLayout.displayUnits(text).count, 6)
            let width = BTTablePageTitleLayout.capacityWidth(text, maximumBallCount: 3,
                legacyWidth: 60, availableWidth: 200)
            XCTAssertNil(BTTablePageTitleLayout(text, width: width, maximumSingleLineUnits: 6).lower)
            XCTAssertNotNil(BTTablePageTitleLayout(text, width: 40, maximumSingleLineUnits: 6).lower)
            XCTAssertEqual(BTTablePageTitleLayout.capacityWidth(text, maximumBallCount: 3,
                legacyWidth: 60, availableWidth: 40), 40)
        }
        let seven = BTTablePageTitleLayout("七字球形练习页", width: 300, maximumSingleLineUnits: 6)
        XCTAssertNotNil(seven.lower)
        XCTAssertEqual(seven.middle, "形")
        XCTAssertNil(BTTablePageTitleLayout(TrainingProject.aimPoint.title, width: 80, maximumSingleLineUnits: 6).lower)
        XCTAssertNotNil(BTTablePageTitleLayout(TrainingProject.aimPoint.title, width: 40, maximumSingleLineUnits: 6).lower)
        XCTAssertEqual(BTTablePageTitleLayout.capacityWidth(TrainingProject.aimPoint.title, maximumBallCount: 1,
            legacyWidth: 80, availableWidth: 40), 40)
        XCTAssertEqual(BTTablePageTitleLayout("4443球形", width: 300, preferredLineBreak: 4,
            maximumSingleLineUnits: 6).lower, "球形")
    }

    func testPaletteCapacityReservesReachableInventoryWithoutRenderingEmptySlots() {
        for size in [CGSize(width: 667, height: 375), CGSize(width: 844, height: 390), CGSize(width: 820, height: 1180)] {
            let table = CGRect(x: 100, y: 30, width: size.width - 200, height: size.height - 80)
            let full = DailyLayoutMetrics.Palette(size: size, sideInset: 4, table: table,
                targetCount: 11, chineseEightBall: false, obstacles: [], capacityCount: 11)
            for actual in [0, 4, 8, 11] {
                let plan = DailyLayoutMetrics.Palette(size: size, sideInset: 4, table: table,
                    targetCount: actual, chineseEightBall: false, obstacles: [], capacityCount: 11)
                XCTAssertEqual(plan.diameter, full.diameter)
                XCTAssertEqual(plan.twoRows, full.twoRows)
                XCTAssertEqual(plan.capacityWidth, full.capacityWidth)
                XCTAssertLessThanOrEqual(plan.targetWidth, plan.capacityWidth)
                XCTAssertEqual(DailyLayoutMetrics.titleAvailableWidth(size: size, side: 4, windowInsets: .zero,
                    table: table, palette: plan), DailyLayoutMetrics.titleAvailableWidth(size: size, side: 4,
                    windowInsets: .zero, table: table, palette: full))
            }
        }
    }

    func testTeachingEnglishTitlesWrapOnWordsWithinTheExistingReservation() {
        for compact in [false, true] {
            for title in ["Two-ball position play", "Three-ball position play", "Multi-ball position play",
                          "Cue ball target practice", "2D angle practice", "3D angle practice"] {
                for width: CGFloat in [40, 60, 80] {
                    let layout = BTTablePageTitleLayout(title, width: width, compact: compact, maximumSingleLineUnits: 6)
                    XCTAssertEqual(layout.upper + " " + (layout.lower ?? ""), title)
                    XCTAssertNil(layout.middle)
                    XCTAssertEqual(layout.width, width)
                    if title.hasSuffix("position play") { XCTAssertEqual(layout.lower, "position play") }
                }
            }
        }
        XCTAssertNil(BTTablePageTitleLayout("Bank shot", width: 200).lower)
        XCTAssertEqual(BTTablePageTitleLayout("Bank shot practice", preferredLineBreak: 4).upper, "Bank")
    }

    func testTeachingTitleKeepsShortTrainingNameOnOneLineAndSplitsLongTextEvenly() {
        let four = BTTablePageTitleLayout("2D\n角度")
        XCTAssertEqual(four.upper, "2D角度")
        XCTAssertNil(four.lower)
        XCTAssertEqual(four.fontSize, 15)
        let six = BTTablePageTitleLayout("打一走二想三")
        XCTAssertEqual(six.upper, "打一走")
        XCTAssertEqual(six.lower, "二想三")
        XCTAssertNil(six.middle)
        XCTAssertEqual(six.fontSize, 13)
        XCTAssertEqual(six.width, four.width, "Wrapping cannot enlarge the title reservation or push the palette")
    }

    func testExplicitFormationTitleBreakPreservesNumberAndWidth() {
        for compact in [false, true] {
            let title = BTTablePageTitleLayout("4443球形", compact: compact, preferredLineBreak: 4)
            XCTAssertEqual(title.upper, "4443")
            XCTAssertEqual(title.lower, "球形")
            XCTAssertNil(title.middle)
            XCTAssertEqual(title.width, 60)
            XCTAssertEqual(BTTablePageTitleLayout("L型球形", compact: compact).upper, "L型球形")
        }
    }

    func testLegacyAimTitleKeepsItsCompositionWithoutCapacityPolicy() {
        for width in [CGFloat(50), 60, 80, 120] {
            for compact in [false, true] {
                let title = BTTablePageTitleLayout(TrainingProject.aimPoint.title, width: width, compact: compact)
                XCTAssertEqual(title.upper, "瞄准")
                XCTAssertEqual(title.lower, "练习")
                XCTAssertEqual(title.middle, "点")
            }
        }
    }

    func testTeachingOddTitleHasSeparateVerticallyCentredMiddleCharacter() {
        let five = BTTablePageTitleLayout("旋转与加塞")
        XCTAssertEqual(five.upper, "旋转")
        XCTAssertEqual(five.lower, "加塞")
        XCTAssertEqual(five.middle, "与")
        let compact = BTTablePageTitleLayout("旋转与加塞", width: 60, compact: true)
        XCTAssertEqual(compact.fontSize, 12)
        XCTAssertEqual(BTTablePageTitleLayout("防守", compact: true).fontSize, 13)
    }

    func testTableTitlesCountModeAsOneIndivisibleUnit() {
        for mode in ["2D", "3D"] {
            for compact in [false, true] {
                let title = BTTablePageTitleLayout(mode + "瞄准点", width: 50, compact: compact)
                XCTAssertEqual(title.upper, mode + "瞄")
                XCTAssertEqual(title.lower, "准点")
                XCTAssertNil(title.middle, "The mode is one unit; 瞄 must not become a side column")
                for suffix in ["角度", "准度"] {
                    let short = BTTablePageTitleLayout(mode + suffix, compact: compact)
                    XCTAssertEqual(short.upper, mode + suffix)
                    XCTAssertNil(short.lower)
                    XCTAssertNil(short.middle)
                }
            }
        }
        let atlas = BTTablePageTitleLayout("分离角图谱")
        XCTAssertEqual(atlas.upper, "分离")
        XCTAssertEqual(atlas.lower, "图谱")
        XCTAssertEqual(atlas.middle, "角", "Keep the approved odd-count Chinese title design")
    }
}

extension DailyLayoutMetricsTests {
    func testKBallFittedNoticeTracksRotationZoomAndPan() throws {
        let centre = CGPoint(x: 0.15, y: -0.35)
        let pan = CGPoint(x: 0.05, y: 0.05)
        let size = CGSize(width: 537, height: 297)
        let landscape = try XCTUnwrap(BTTeachingNoticePlacement.ball(
            in: size, rotated: false, worldXZ: centre, pan: pan, orthographicScale: 0.75))
        XCTAssertEqual(landscape.midX, 268.5 + 19.8, accuracy: 0.01)
        XCTAssertEqual(landscape.midY, 148.5 - 79.2, accuracy: 0.01)
        let portrait = try XCTUnwrap(BTTeachingNoticePlacement.ball(
            in: CGSize(width: 297, height: 537), rotated: true, worldXZ: centre, pan: pan,
            orthographicScale: 537.0 / 396.0))
        XCTAssertEqual(portrait.midX, 148.5 - 79.2, accuracy: 0.01)
        XCTAssertEqual(portrait.midY, 268.5 - 19.8, accuracy: 0.01)
        let zoomed = try XCTUnwrap(BTTeachingNoticePlacement.ball(
            in: size, rotated: false, worldXZ: centre, pan: pan, orthographicScale: 0.375))
        XCTAssertEqual(zoomed.width, 2 * landscape.width, accuracy: 0.01)
        XCTAssertEqual(zoomed.midY, 148.5 - 158.4, accuracy: 0.01)
    }

    func testSmallPhoneRailPromptClearsFirstBallAfterRotation() {
        // SE 3 landscape. Convert captured window positions into local stage points.
        let text = CGRect(x: 153 - 65, y: 101.5 - 61, width: 363, height: 18)
        let radius: CGFloat = 5.393013
        let center = CGPoint(x: 202.34439 - 65, y: 103.71785 - 61)
        let first = CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)
        XCTAssertTrue(text.contains(center))
        for height: CGFloat in [18, 38] {
            let prompt = CGRect(origin: text.origin, size: CGSize(width: text.width, height: height))
            let dy = BTTeachingNoticePlacement.displacement(text: prompt, balls: [first], bottom: 108)
            XCTAssertGreaterThanOrEqual(prompt.minY + dy - first.maxY, 3)
            XCTAssertLessThanOrEqual(prompt.maxY + dy, 108)
        }
    }

    func testKBallResultClearsAllThreeBallsInStageCoordinates() {
        // SE 3: stage origin (65, 61) in the window. Fixture uses local points.
        let centers = [CGPoint(x: 282.5, y: 53.5), CGPoint(x: 307, y: 114), CGPoint(x: 367.5, y: 257)]
        let radius: CGFloat = 5.39300537109375
        let labels = [CGRect(x: 166, y: 40.5, width: 207, height: 18),
                      CGRect(x: 142, y: 40.5, width: 254.5, height: 18),
                      CGRect(x: 71, y: 40.5, width: 396.5, height: 18)]
        for scale: CGFloat in [1, 1.25] {
            let r = radius * scale
            let balls = centers.map { CGRect(x: $0.x - r, y: $0.y - r, width: 2 * r, height: 2 * r) }
            for label in labels {
                let shift = BTTeachingNoticePlacement.displacement(text: label, balls: balls, bottom: 108.5)
                XCTAssertEqual(shift, scale == 1 ? 22.5 : 24.5)
                let moved = label.offsetBy(dx: 0, dy: shift)
                XCTAssertLessThanOrEqual(moved.maxY, 108.5)
                for center in centers {
                    let dx = max(0, moved.minX - center.x, center.x - moved.maxX)
                    let dy = max(0, moved.minY - center.y, center.y - moved.maxY)
                    XCTAssertGreaterThanOrEqual(hypot(dx, dy) - r, 3)
                }
            }
        }
    }

    func testNoticeClearsProjectedBallsWithoutCrossingTheReservedStrip() {
        let kick = CGRect(x: 183, y: 87, width: 509, height: 38)
        let one = CGRect(x: 280, y: 85, width: 12.5, height: 12.5)
        let nine = CGRect(x: 518, y: 88, width: 12, height: 12)
        func shift(_ frame: CGRect, _ obstacles: [CGRect], bottom: CGFloat = 160) -> CGFloat {
            BTTeachingNoticePlacement.displacement(text: frame, balls: obstacles, bottom: bottom)
        }
        XCTAssertEqual(shift(kick, [one]), 15)
        XCTAssertEqual(shift(CGRect(x: 327, y: 87, width: 221, height: 18), [nine]), 17)
        XCTAssertEqual(shift(CGRect(x: 300, y: 87, width: 275, height: 18), [one]), 0)
        XCTAssertEqual(shift(kick, []), 0)
        XCTAssertEqual(shift(kick, [one], bottom: 138), 0)
        let next = one.offsetBy(dx: 12, dy: 17)
        XCTAssertEqual(shift(kick, [next, one], bottom: 170), 32)
        XCTAssertEqual(shift(kick, [one, next], bottom: 170), 32)
        XCTAssertEqual(shift(kick, [next, one], bottom: 150), 0)
    }
}
