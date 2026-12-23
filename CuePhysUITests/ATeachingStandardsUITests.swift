import XCTest

/// Production-entry regression for the remaining daily-template adoption gaps.
final class RemainingTeachingAdoptionUITests: XCTestCase {
    private var app: XCUIApplication!
    private var pageOrientation: UIDeviceOrientation = .landscapeLeft
    private var closeupIn3D = false
    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate() }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }
    private func ready(_ item: XCUIElement, timeout: TimeInterval = 90) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND enabled == true"), object: item)],
            timeout: timeout), .completed)
    }
    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = (pageOrientation == .portrait ? "portrait-" : "") + (closeupIn3D ? "3D-" : "") + name
        image.lifetime = .keepAlways; add(image)
    }
    private func launch(_ page: String, extraArgs: [String] = []) {
        app?.terminate()
        XCUIDevice.shared.orientation = pageOrientation
        let deep = ["silu": "silu", "planthree": "planThree"]
        var args = ["-forcePremium", "-v50.inMemoryStore", "-3dDrag.probe", "-v51.followSystemAppearance", "-appearanceMode", "system"]
        if let route = deep[page] { args += ["-deeplink." + route] }
        if page == "planthree" { args += ["-planThree.twoBall"] }
        app = XCUIApplication.launchClean(extraArgs: args + extraArgs)
        if deep[page] == nil {
            app.switchTab(.angle)
            ready(app.buttons["angleHomeTab_进阶"]); app.buttons["angleHomeTab_进阶"].tap()
            let card = app.buttons[page == "bankshot" ? "翻袋" : "颗星解球"]
            ready(card); card.tap()
        }
        XCTAssertTrue(element(page + ".template").waitForExistence(timeout: 30))
        if UIDevice.current.userInterfaceIdiom == .pad {
            let orientation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                let frame = self.app.windows.firstMatch.frame
                return self.pageOrientation.isLandscape ? frame.width > frame.height : frame.height > frame.width
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [orientation], timeout: 8), .completed,
                           "The native window must actually reach the requested iPad orientation")
        }
    }

    func testV81ContinuousPredictionAcrossIndependentSolvers() {
        verifyV81ContinuousPrediction(pages: ["bankshot", "reflection", "silu", "planthree"])
    }
    func testV81PlanThreeContinuousPrediction() { verifyV81ContinuousPrediction(pages: ["planthree"]) }
    private func verifyV81ContinuousPrediction(pages: [String]) {
        continueAfterFailure = false
        for page in pages {
            launch(page, extraArgs: ["-freeLayout.ephemeral"])
            defer { app.terminate() }
            openMore(page)
            let camera = app.buttons[page + ".cameraMode"]; ready(camera)
            if camera.value as? String != "2D" { camera.tap() }
            app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
            let free = page == "bankshot" || page == "reflection"
            if free {
                let mode = app.buttons["solver.mode"]; ready(mode)
                if mode.value as? String != "自由" { mode.tap() }
            } else {
                prepareSolution(page)
                ready(app.buttons[page + ".strike"])
                XCTAssertEqual(app.buttons[page + ".strike"].label, "击球")
            }
            for detail in (page == "planthree" ? ["current"] : ["2", "0"]) {
                if detail != "current" {
                openMore(page)
                let trajectory = element(page + ".trajectory")
                for _ in 0..<5 where !trajectory.isHittable { app.scrollViews["dailyClearance.menuScroll"].swipeUp() }
                ready(trajectory); trajectory.tap()
                let choice = app.buttons[page + ".trajectory." + detail]; ready(choice); choice.tap()
                app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
                }
                capture("v81-" + page + "-detail" + detail + "-before")
                let power = element("shotStage.powerBar"); ready(power)
                let before = power.value as? String
                let start = power.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.65))
                start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 0, dy: -24)),
                    withVelocity: XCUIGestureVelocity(rawValue: 12), thenHoldForDuration: 0)
                XCTAssertNotEqual(power.value as? String, before)
                if free {
                    let aim = element("shotStage.aimWheel"); ready(aim)
                    let origin = aim.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
                    for offset: CGFloat in [24, -24] {
                        origin.press(forDuration: 0.1, thenDragTo: origin.withOffset(.init(dx: 0, dy: offset)),
                            withVelocity: XCUIGestureVelocity(rawValue: offset > 0 ? 12 : 150), thenHoldForDuration: 0.3)
                    }
                }
                capture("v81-" + page + "-detail" + detail + "-after")
            }
            app.buttons["shotStage.spinEntry"].tap()
            let disc = element("spinPad.disc"); ready(disc)
            let centre = disc.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
            centre.press(forDuration: 0.1, thenDragTo: centre.withOffset(.init(dx: 75, dy: -10)),
                withVelocity: XCUIGestureVelocity(rawValue: 24), thenHoldForDuration: 0)
            capture("v81-" + page + "-spin")
            app.buttons["关闭打点"].tap()
            openMore(page); app.buttons[page + ".cameraMode"].tap()
            app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
            capture("v81-" + page + "-3d")
        }
    }

    func testTransparencyShowsDiscAcrossFivePages() {
        for page in ["silu", "planthree", "bankshot", "reflection"] {
            launch(page)
            for mode in ["2D", "3D"] {
                let more = app.buttons[page + ".more"]
                ready(more)
                more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                let camera = app.buttons[page + ".cameraMode"]
                ready(camera)
                if camera.value as? String != mode { camera.tap() }
                let item = app.buttons[page + ".transparency"]
                ready(item); item.tap()
                let disc = element("spinPad.disc")
                XCTAssertTrue(disc.exists, "Transparency must show the actual disc on " + page)
                let slider = app.sliders["dailyClearance.spinTransparencySlider"]
                ready(slider)
                for value in [0.0, 0.5, 1.0] {
                    slider.adjust(toNormalizedSliderPosition: value)
                    func displayedPercent() -> Double {
                        Double(app.staticTexts["dailyClearance.spinTransparencyPercent"].label
                            .replacingOccurrences(of: "%", with: "")) ?? -1
                    }
                    var percent = displayedPercent()
                    // Always make a full-length drag from a known endpoint. Tiny
                    // corrective drags can remain below the native pan threshold.
                    // Read visible percentages to calibrate the touch destination;
                    // UIKit thumb insets differ between OS versions and presentations.
                    let native = UISlider(frame: CGRect(origin: .zero, size: slider.frame.size))
                    let track = native.trackRect(forBounds: native.bounds)
                    let origin = slider.coordinate(withNormalizedOffset: .zero)
                    func drag(from current: Double, to x: CGFloat) {
                        let thumb = native.thumbRect(forBounds: native.bounds, trackRect: track,
                                                     value: Float(current / 100))
                        origin.withOffset(CGVector(dx: thumb.midX, dy: thumb.midY))
                            .press(forDuration: 0.1, thenDragTo: origin.withOffset(
                                CGVector(dx: x, dy: thumb.midY)),
                                withVelocity: .slow, thenHoldForDuration: 0.2)
                    }
                    if value == 0 || value == 1 {
                        if percent != value * 100 {
                            drag(from: percent, to: value == 0 ? -native.bounds.width / 2
                                 : native.bounds.width * 1.5)
                            percent = displayedPercent()
                        }
                    } else {
                        var lower: CGFloat = 0, upper = native.bounds.width
                        var observations: [String] = []
                        for _ in 0..<8 where abs(percent - 50) > 1 {
                            drag(from: percent, to: -native.bounds.width / 2)
                            XCTAssertEqual(displayedPercent(), 0, "Calibration starts at the real opaque endpoint")
                            let destination = (lower + upper) / 2
                            drag(from: 0, to: destination)
                            percent = displayedPercent()
                            observations.append("destination=\(destination), displayed=\(percent)")
                            if percent < 50 { lower = destination } else { upper = destination }
                        }
                        let calibration = XCTAttachment(string: observations.joined(separator: "\n"))
                        calibration.name = page + "-" + mode + "-slider-calibration"
                        calibration.lifetime = .keepAlways; add(calibration)
                    }
                    if abs(percent - value * 100) > 1 { capture(page + "-slider-target-missed") }
                    XCTAssertEqual(percent, value * 100, accuracy: 1)
                    capture(page + "-" + mode + "-transparency-" + String(Int(value * 100)))
                }
                app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
                XCTAssertTrue(disc.exists, "Closing settings retains the disc")
                ready(app.buttons["关闭打点"]); app.buttons["关闭打点"].tap()
            }
            // A new process must retain this page's last setting and show its real disc.
            launch(page); openMore(page)
            ready(app.buttons[page + ".transparency"]); app.buttons[page + ".transparency"].tap()
            XCTAssertTrue(element("spinPad.disc").exists)
            XCTAssertEqual(app.staticTexts["dailyClearance.spinTransparencyPercent"].label, "100%")
            capture(page + "-transparency-reentered")
        }
    }

    private func prepareSolution(_ page: String) {
        if page == "silu" {
            app.buttons["silu.tool"].tap(); app.buttons["silu.tool.region"].tap()
            let table = element("table.scene")
            let information = app.scrollViews.containing(.any, identifier: "silu.status").firstMatch
            let frame = table.frame
            // Start on exposed cloth, not on the scrollable information overlay.
            let cloth = CGRect(x: frame.minX + frame.width * 0.25, y: frame.minY + frame.height * 0.3,
                               width: frame.width * 0.55, height: frame.height * 0.45)
            let obstacle = information.exists ? information.frame.intersection(cloth) : CGRect.null
            let candidates = obstacle.isNull ? [cloth] : [
                CGRect(x: cloth.minX, y: cloth.minY, width: max(0, obstacle.minX - cloth.minX), height: cloth.height),
                CGRect(x: obstacle.maxX, y: cloth.minY, width: max(0, cloth.maxX - obstacle.maxX), height: cloth.height),
                CGRect(x: cloth.minX, y: cloth.minY, width: cloth.width, height: max(0, obstacle.minY - cloth.minY)),
                CGRect(x: cloth.minX, y: obstacle.maxY, width: cloth.width, height: max(0, cloth.maxY - obstacle.maxY))]
            let clear = candidates.max { $0.width * $0.height < $1.width * $1.height }!
            XCTAssertGreaterThan(clear.width, 20); XCTAssertGreaterThan(clear.height, 20)
            let start = table.coordinate(withNormalizedOffset: CGVector(
                dx: (clear.minX + clear.width * 0.15 - frame.minX) / frame.width,
                dy: (clear.minY + clear.height * 0.15 - frame.minY) / frame.height))
            let end = table.coordinate(withNormalizedOffset: CGVector(
                dx: (clear.maxX - clear.width * 0.15 - frame.minX) / frame.width,
                dy: (clear.maxY - clear.height * 0.15 - frame.minY) / frame.height))
            start.press(forDuration: 0.1, thenDragTo: end)
        }
    }
    private func openMore(_ page: String) {
        let more = app.buttons[page + ".more"]; ready(more)
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }
    private func revealMenuItem(_ id: String) -> XCUIElement {
        let item = app.buttons[id], scroll = element("dailyClearance.menuScroll")
        XCTAssertTrue(scroll.waitForExistence(timeout: 5))
        for _ in 0..<16 where !item.exists || !scroll.frame.contains(item.frame) {
            let above = item.exists && item.frame.minY < scroll.frame.minY
            scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: above ? 0.35 : 0.65))
                .press(forDuration: 0.1, thenDragTo: scroll.coordinate(
                    withNormalizedOffset: CGVector(dx: 0.4, dy: above ? 0.65 : 0.35)))
        }
        XCTAssertTrue(item.exists && scroll.frame.contains(item.frame), "Menu item must be visible: " + id)
        XCTAssertTrue(item.isHittable)
        return item
    }
    private func holdAimRulerForNativeCapture(_ label: String) {
        let wheel = element("shotStage.aimWheel"); ready(wheel)
        let name = (closeupIn3D ? "3D-" : "2D-") + label
        FileHandle.standardOutput.write(Data("CLOSEUP_HOLD \(name)\n".utf8))
        let start = wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1,
                    thenDragTo: start.withOffset(CGVector(dx: 0, dy: 2)),
                    withVelocity: .slow, thenHoldForDuration: 8)
    }

    func testSolvedCloseupsAndBackgroundRecovery() {
        for page in ["silu", "planthree"] {
            launch(page); prepareSolution(page)
            ready(app.buttons[page + ".strike"])
            openMore(page)
            let camera = app.buttons[page + ".cameraMode"]; ready(camera)
            let expectedCamera = closeupIn3D ? "3D" : "2D"
            if camera.value as? String != expectedCamera { camera.tap() }
            XCTAssertEqual(camera.value as? String, expectedCamera)
            let closeup = revealMenuItem("menu.aimCloseup"); ready(closeup)
            if closeup.value as? String == "已选" { closeup.tap() }
            app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
            let hud = element("aimCloseup.hud")
            XCTAssertFalse(hud.exists, "Disabled closeup must not appear at rest")
            capture(page + "-closeup-off")
            openMore(page); revealMenuItem("menu.aimCloseup").tap()
            app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
            XCTAssertFalse(hud.exists, "Enabling the preference must not show a persistent loupe")
            capture(page + "-enabled-idle")
            XCTAssertFalse(element("shotStage.aimWheel").exists,
                           "Ordinary planning has no direction ruler; solving is not an aiming gesture")
            app.buttons["shotStage.spinEntry"].tap()
            let disc = element("spinPad.disc"); ready(disc)
            disc.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.4)).tap()
            XCTAssertFalse(hud.exists, "Spin adjustment must not reveal an aim closeup")
            app.buttons["关闭打点"].tap()
            ready(app.buttons[page + ".strike"])
            XCTAssertFalse(hud.exists, "An updated solution must not reveal an aim closeup")
            capture(page + "-spin-updated-idle")
            let notice = element(page + ".status")
            if notice.exists {
                let viewport = app.scrollViews.containing(.any, identifier: page + ".status").firstMatch
                XCTAssertTrue(viewport.exists)
                XCTAssertTrue(element("table.scene").frame.contains(viewport.frame))
            }
            XCTAssertFalse(element("planthree.rolesSummary").exists)
            if page == "planthree" {
                XCTAssertFalse((app.buttons["paletteBall__1"].value as? String ?? "").isEmpty)
            }
            capture(page + "-closeup-on")
            XCUIDevice.shared.press(.home); app.activate()
            ready(app.buttons[page + ".strike"])
            openMore(page); _ = revealMenuItem("menu.aimCloseup"); ready(closeup)
            XCTAssertEqual(closeup.value as? String, "已选")
            app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
            XCTAssertFalse(hud.exists, "Returning to the foreground must not revive a released loupe")
            capture(page + "-foreground-closeup")
        }
    }
    func testThreeDimensionalCloseups() {
        closeupIn3D = true
        testSolvedCloseupsAndBackgroundRecovery()
    }

    func testIPadPortraitCloseupInformation() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Portrait contract applies to iPad")
        pageOrientation = .portrait
        testSolvedCloseupsAndBackgroundRecovery()
        testThreeDimensionalCloseups()
    }

    func testIPadPortraitAdoption() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Portrait contract applies to iPad")
        pageOrientation = .portrait
        testTransparencyShowsDiscAcrossFivePages()
        testSolvedCloseupsAndBackgroundRecovery()
        testThreeDimensionalCloseups()
        testFreePreviewDragStrikeUndoAndBackground()
    }

    func testFreeCloseupOnlyWhileDirectionRulerIsHeld() {
        for page in ["bankshot", "reflection"] {
            launch(page)
            ready(app.buttons["solver.mode"]); app.buttons["solver.mode"].tap()
            for mode in ["2D", "3D"] {
                closeupIn3D = mode == "3D"
                openMore(page)
                let camera = app.buttons[page + ".cameraMode"]; ready(camera)
                if camera.value as? String != mode { camera.tap() }
                if page == "reflection" {
                    // Kick solving deliberately has no direct-contact closeup.
                    // Preserve that page contract instead of demanding a removed setting.
                    XCTAssertFalse(app.buttons["menu.aimCloseup"].exists)
                    app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
                    holdAimRulerForNativeCapture(page + "-no-closeup")
                    XCTAssertFalse(element("aimCloseup.hud").exists)
                    continue
                }
                let toggle = revealMenuItem("menu.aimCloseup")
                if toggle.value as? String == "已选" { toggle.tap() }
                app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
                let hud = element("aimCloseup.hud")
                XCTAssertFalse(hud.exists)
                holdAimRulerForNativeCapture(page + "-disabled-drag")
                XCTAssertFalse(hud.exists)
                openMore(page); revealMenuItem("menu.aimCloseup").tap()
                app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
                XCTAssertFalse(hud.exists, "Preference alone must not show the loupe")
                capture(page + "-free-enabled-idle")
                holdAimRulerForNativeCapture(page + "-enabled-drag")
                XCTAssertFalse(hud.exists, "Release must immediately remove the loupe")
                capture(page + "-free-released")
                XCUIDevice.shared.press(.home); app.activate()
                XCTAssertFalse(hud.exists, "Foreground must not revive the loupe")
            }
        }
    }

    func testFreePreviewDragStrikeUndoAndBackground() {
        for page in ["bankshot", "reflection"] {
            launch(page)
            ready(app.buttons["solver.mode"]); app.buttons["solver.mode"].tap()
            let wheel = element("shotStage.aimWheel"); ready(wheel)
            for _ in 0..<3 {
                wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65))
                    .press(forDuration: 0.1, thenDragTo: wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)), withVelocity: .slow, thenHoldForDuration: 0.1)
            }
            ready(app.buttons[page + ".strike"])
            capture(page + "-free-full-preview")
            app.buttons[page + ".strike"].tap()
            ready(app.buttons["solver.undo"], timeout: 90)
            capture(page + "-free-settled")
            app.buttons["solver.undo"].tap()
            ready(app.buttons[page + ".strike"])
            XCUIDevice.shared.press(.home); app.activate()
            ready(app.buttons[page + ".strike"])
            capture(page + "-free-restored")
            app.buttons["solver.mode"].tap()
            XCTAssertEqual(app.buttons["solver.mode"].value as? String, "求解")
        }
    }

    func testAutomaticSolverLayoutAndToolChoices() {
        for page in ["silu", "planthree", "bankshot", "reflection"] {
            launch(page)
            for mode in ["2D", "3D"] {
                openMore(page)
                let camera = app.buttons[page + ".cameraMode"]; ready(camera)
                if camera.value as? String != mode { camera.tap() }
                app.buttons[page + ".dismissMenu"].tap()
                let undo = app.buttons[page == "silu" ? "silu.undo" : page == "planthree" ? "planthree.undo" : "solver.undo"]
                let replay = app.buttons[page == "silu" ? "silu.replay" : page == "planthree" ? "planthree.replay" : "solver.replay"]
                let next = app.buttons["solver.nextSolution"]
                XCTAssertTrue(next.exists)
                XCTAssertLessThanOrEqual(next.frame.maxY, undo.frame.minY + 1)
                XCTAssertLessThanOrEqual(undo.frame.minY - next.frame.maxY, 8)
                XCTAssertEqual(next.frame.midX, undo.frame.midX, accuracy: 1)
                XCTAssertTrue(app.windows.firstMatch.frame.contains(replay.frame), "Window \(app.windows.firstMatch.frame), replay \(replay.frame)")
                XCTAssertFalse(app.buttons["solver.solve"].exists)
                if page == "silu" {
                    XCTAssertLessThan(app.buttons["silu.tool"].frame.maxY, app.buttons["silu.clearConstraint"].frame.minY)
                    XCTAssertLessThan(app.buttons["silu.clearConstraint"].frame.maxY, next.frame.minY)
                    ready(app.buttons["silu.tool"]); app.buttons["silu.tool"].tap()
                    XCTAssertFalse(app.buttons["silu.tool.place"].exists)
                    let ids = ["region", "restPoint", "passPoint"]
                    for i in ids.indices {
                        let option = app.buttons["silu.tool." + ids[i]]
                        XCTAssertTrue(option.isHittable)
                        XCTAssertLessThan(option.frame.width, 180)
                        if i > 0 { XCTAssertLessThan(app.buttons["silu.tool." + ids[i-1]].frame.minY, option.frame.minY) }
                    }
                    XCTAssertGreaterThan(app.buttons["silu.tool.region"].frame.minY, app.buttons["paletteBall__1"].frame.maxY, "Tool choices must open below the ball palette")
                    capture(page + "-auto-tools-" + mode)
                    app.buttons["silu.tool.region"].tap()
                } else {
                    ready(app.buttons[page + ".strike"])
                    XCTAssertEqual(app.buttons[page + ".strike"].label, "击球")
                }
                capture(page + "-auto-layout-" + mode)
            }
            if UIDevice.current.userInterfaceIdiom == .pad {
                XCUIDevice.shared.orientation = .portrait
                XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    self.app.windows.firstMatch.frame.height > self.app.windows.firstMatch.frame.width
                }, object: nil)], timeout: 10), .completed)
                capture(page + "-auto-portrait")
                XCUIDevice.shared.orientation = .landscapeLeft
            }
        }
    }

    func testPlanningAutomaticSolveAndMissingSelectionFeedback() {
        launch("silu")
        openMore("silu")
        let camera = app.buttons["silu.cameraMode"]; ready(camera)
        if camera.value as? String != "2D" { camera.tap() }
        app.buttons["silu.dismissMenu"].tap()
        XCTAssertFalse(app.buttons["silu.strike"].isEnabled)
        prepareSolution("silu")
        ready(app.buttons["silu.strike"])
        XCTAssertEqual(app.buttons["silu.strike"].label, "击球")
        capture("silu-auto-drawn-solved")
        app.buttons["silu.clearConstraint"].tap()
        XCTAssertFalse(app.buttons["silu.strike"].isEnabled)
        XCTAssertEqual(app.buttons["solver.nextSolution"].label, "解")
        capture("silu-auto-cleared")
        launch("planthree")
        ready(app.buttons["planthree.strike"])
        XCTAssertEqual(app.buttons["planthree.strike"].label, "击球")
        ready(app.buttons["planthree.undo"]); app.buttons["planthree.undo"].tap()
        ready(app.buttons["planthree.strike"])
        XCTAssertEqual(app.buttons["solver.nextSolution"].label, "解")
        app.buttons["planthree.strike"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.app.staticTexts.allElementsBoundByIndex.contains { $0.label.contains("请选择") }
        }, object: nil)], timeout: 5), .completed)
        capture("planthree-auto-incomplete-feedback")
    }

    func testBankTargetSelectionIn2DAnd3D() throws {
        launch("bankshot", extraArgs: ["-dailyLayout.probe"])
        ready(app.buttons["solver.mode"]); app.buttons["solver.mode"].tap()
        func targetIs(_ key: String) {
            let state = element("bankshot.layoutState")
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "value CONTAINS %@", "target=" + key + " "), object: state)], timeout: 5), .completed)
        }
        func tapTableBall(_ key: String) throws {
            let table = element("table.scene")
            let raw = try XCTUnwrap(table.value as? String)
            let data = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
            let balls = try XCTUnwrap(data["balls"] as? [[String: Any]])
            let ball = try XCTUnwrap(balls.first { $0["key"] as? String == key })
            let point = try XCTUnwrap(ball["screen"] as? [Double])
            table.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point[0], dy: point[1])).tap()
        }
        targetIs("_8")
        ready(app.buttons["paletteBall__1"]); app.buttons["paletteBall__1"].tap()
        targetIs("_8")
        capture("bank-target-before-selection")
        for mode in ["2D", "3D"] {
            openMore("bankshot")
            let camera = app.buttons["bankshot.cameraMode"]; ready(camera)
            if camera.value as? String != mode { camera.tap() }
            app.buttons["bankshot.dismissMenu"].tap()
            if mode == "3D" {
                ready(app.buttons["shotCamera.thirdPerson"])
                app.buttons["shotCamera.thirdPerson"].tap()
            }
            Thread.sleep(forTimeInterval: 1)
            try tapTableBall("_1"); targetIs("_1")
            capture("bank-target-" + mode + "-table-1")
            app.buttons["paletteBall__8"].tap(); targetIs("_8")
            app.buttons["paletteBall__1"].tap(); targetIs("_1")
            capture("bank-target-" + mode + "-palette-1")
            app.buttons["paletteBall__8"].tap(); targetIs("_8")
        }
        app.buttons["paletteBall__1"].tap(); targetIs("_1")
        app.buttons["solver.mode"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label != %@", "计算中"), object: app.buttons["bankshot.strike"])], timeout: 90), .completed)
        targetIs("_1")
        capture("bank-target-auto-solved-or-no-solution")
    }

    func testBankKickSolverDraftStrikeRestoreIn2DAnd3D() {
        func dismissSpinPad() {
            // The dismissal layer spans the stage; its center is covered by the disc.
            // Tap the exposed left edge, then prove the pad actually closed.
            app.buttons["关闭打点"].coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
            XCTAssertTrue(element("spinPad.disc").waitForNonExistence(timeout: 5))
        }
        for page in ["bankshot", "reflection"] {
            launch(page)
            let primary = app.buttons[page + ".strike"]
            ready(primary)
            XCTAssertEqual(primary.label, "击球")
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "label == %@ AND enabled == true", "击球"), object: primary)], timeout: 90), .completed)
            for mode in ["2D", "3D"] {
                ready(app.buttons[page + ".strike"])
                openMore(page)
                let camera = app.buttons[page + ".cameraMode"]; ready(camera)
                if camera.value as? String != mode { camera.tap() }
                app.buttons[page + ".dismissMenu"].tap()
                ready(app.buttons["shotStage.spinEntry"]); app.buttons["shotStage.spinEntry"].tap()
                let disc = element("spinPad.disc"); ready(disc)
                app.buttons["回中"].tap()
                ready(app.buttons[page + ".strike"])
                dismissSpinPad()
                // Open a fresh disc and use the documented one-point selection.
                app.buttons["shotStage.spinEntry"].tap(); ready(disc)
                disc.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.44)).tap()
                ready(app.buttons[page + ".strike"])
                let value = disc.value as? String
                XCTAssertNotEqual(value, "中心球")
                dismissSpinPad()
                capture(page + "-solver-" + mode + "-draft")
                app.buttons[page + ".strike"].tap()
                ready(app.buttons["solver.undo"], timeout: 90)
                app.buttons["solver.undo"].tap()
                ready(app.buttons[page + ".strike"])
                app.buttons["shotStage.spinEntry"].tap(); ready(disc)
                XCTAssertEqual(disc.value as? String, value, "Undo must restore the struck draft")
                dismissSpinPad()
                capture(page + "-solver-" + mode + "-restored")
            }
        }
    }

    func testPairedSpinOnPlanningAndSolverPages() throws {
        for page in ["silu", "planthree", "bankshot", "reflection"] {
            launch(page)
            prepareSolution(page)
            ready(app.buttons["shotStage.spinEntry"])
            app.buttons["shotStage.spinEntry"].tap()
            let disc = element("spinPad.disc"); ready(disc)
            // Physical contact uses both axes; a mirrored second point cannot
            // accidentally pass by retaining a catalog's existing spin.
            var firstPoint = true
            for (dx, dy, xLabel, yLabel) in [(0.38, 0.38, "左", "高"), (0.62, 0.38, "右", "高"),
                                                (0.38, 0.62, "左", "低"), (0.62, 0.62, "右", "低")] {
                let point = CGVector(dx: dx, dy: dy)
                if firstPoint {
                    disc.coordinate(withNormalizedOffset: point).tap()
                    firstPoint = false
                } else {
                    app.buttons["回中"].tap()
                    XCTAssertEqual(disc.value as? String, "中心球")
                    // The documented gesture first moves the finger 52pt clear,
                    // then adjusts relatively. A short in-disc drag intentionally does nothing.
                    let dx = point.dx - 0.5, dy = point.dy - 0.5
                    let length = hypot(dx, dy)
                    let travel = 52 + min(disc.frame.width, disc.frame.height) / 2
                    let start = disc.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                    start.press(forDuration: 0.1,
                        thenDragTo: start.withOffset(CGVector(dx: dx / length * travel, dy: dy / length * travel)),
                        withVelocity: .slow, thenHoldForDuration: 0.1)
                }
                let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    let value = disc.value as? String ?? ""
                    return value.contains(xLabel) && value.contains(yLabel)
                }, object: nil)
                XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 30), .completed,
                               page + " must accept both axes from one point")
                capture(page + "-paired-" + xLabel + yLabel)
            }
            // Use the exact-zero control; a rounded screen coordinate can be off-centre on SE.
            app.buttons["回中"].tap()
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "value == '中心球'"), object: disc)], timeout: 30), .completed)
        }
    }
}

/// W1-A native evidence. The audit case intentionally records the baseline
/// before a repair; acceptance assertions live in separate cases.
final class ATeachingStandardsUITests: XCTestCase {
    private var trainingTitle = ""
    private var app: XCUIApplication!
    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate() }

    private func launch(_ args: [String] = []) {
        app?.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-v62.fixture", "-3dDrag.probe", "-appearanceMode", "system"] + args)
    }
    private func capture(_ name: String) {
        usleep(name.contains("temporary") || name.contains("3D-one-track") ? 1_000_000 : 350_000) // Allow camera and label transitions to settle.
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func geometry(_ ids: [String], name: String) throws {
        var values: [String: [String: Any]] = [:]
        for id in ids {
            let e = app.descendants(matching: .any).matching(identifier: id).firstMatch
            XCTAssertTrue(e.exists, id)
            values[id] = ["frame": [e.frame.minX,e.frame.minY,e.frame.width,e.frame.height],
                          "label": e.label, "value": String(describing: e.value), "hittable": e.isHittable]
        }
        let data = try JSONSerialization.data(withJSONObject: values, options: [.prettyPrinted, .sortedKeys])
        let a = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        a.name = name; a.lifetime = .keepAlways; add(a)
    }
    func testAtlasCushionLimits() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        for (page, prefix, hook) in [("separation", "separationAngleAtlas", "y3"), ("cushion", "cushionEnglishAtlas", "w2")] {
            launch(["-dailyInteraction.sharedPage=\(page)", "-dailyLayout.probe"])
            var entry: XCUIElement { app.buttons[prefix + ".cushions"] }
            XCTAssertTrue(entry.waitForExistence(timeout: 30))
            func state() -> String {
                app.descendants(matching: .any).matching(identifier: prefix + ".layoutState").firstMatch.value as? String ?? ""
            }
            func waitForResult(_ expected: String? = nil) {
                let ready = NSPredicate { _, _ in
                    state().contains("computing=false") && (expected == nil || state().contains(expected!))
                }
                XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ready, object: nil)], timeout: 20), .completed, state())
            }
            func maxRails() throws -> Int {
                let token = try XCTUnwrap(state().split(separator: " ").first { $0.hasPrefix("maxRails=") })
                return try XCTUnwrap(Int(token.dropFirst("maxRails=".count)))
            }
            func inspectMenu(_ name: String, alignToTable: Bool = true) throws {
                entry.tap()
                let panel = app.descendants(matching: .any).matching(identifier: prefix + ".cushions.menu").firstMatch
                XCTAssertTrue(panel.waitForExistence(timeout: 3))
                let maximum = try maxRails()
                for count in 1...4 {
                    let option = app.buttons[prefix + ".cushions.\(count)"]
                    XCTAssertTrue(option.exists)
                    XCTAssertEqual(option.isEnabled, count <= maximum)
                }
                XCTAssertFalse(app.buttons[prefix + ".cushions.0"].exists)
                XCTAssertFalse(app.buttons[prefix + ".cushions.5"].exists)
                XCTAssertTrue(app.windows.firstMatch.frame.contains(panel.frame))
                if alignToTable {
                    let scene = app.descendants(matching: .any).matching(identifier: "table.scene").firstMatch
                    let data = Data(try XCTUnwrap(scene.value as? String).utf8)
                    let probe = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
                    let table = try XCTUnwrap(probe["displayedTable"] as? [Double])
                    XCTAssertEqual(panel.frame.maxX, table[2], accuracy: 2, "Menu must align with the actual table right edge")
                }
                try geometry([prefix + ".cushions", prefix + ".cushions.menu", "shotStage.powerShell"], name: page + "-" + name + "-frames")
                capture(page + "-" + name)
            }
            waitForResult("rails=1 ")
            let power = app.descendants(matching: .any).matching(identifier: "shotStage.powerShell").firstMatch
            XCTAssertGreaterThanOrEqual(entry.frame.minY, power.frame.maxY)
            capture(page + "-cushions-default")
            try inspectMenu("cushions-default-menu")
            app.buttons[prefix + ".cushions.dismissOutside"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
            XCTAssertFalse(app.buttons[prefix + ".cushions.1"].exists)

            if UIDevice.current.userInterfaceIdiom == .pad {
                XCUIDevice.shared.orientation = .portrait
                usleep(600_000)
                XCTAssertGreaterThan(app.windows.firstMatch.frame.height, app.windows.firstMatch.frame.width)
                try inspectMenu("cushions-portrait-menu")
                app.buttons[prefix + ".cushions.1"].tap()
                XCUIDevice.shared.orientation = .landscapeLeft
                usleep(600_000)
            }

            // Existing parameter hooks exercise the same public bindings/onChange
            // as the ruler; final uninstrumented screenshots are captured above.
            launch(["-dailyInteraction.sharedPage=\(page)", "-dailyLayout.probe", "-\(hook).uiHooks"])
            XCTAssertTrue(app.buttons[hook + ".bumpPower"].waitForExistence(timeout: 30))
            app.buttons[hook + ".bumpPower"].tap()
            waitForResult("velocity=5.5")
            XCTAssertFalse(app.staticTexts["部分轨迹模拟未完成，请调整击球参数后重试"].exists)
            let maximum = try maxRails()
            XCTAssertGreaterThan(maximum, 1)
            try inspectMenu("cushions-high-menu")
            app.buttons[prefix + ".cushions.\(maximum)"].tap()
            XCTAssertEqual(entry.value as? String, "\(maximum)库")
            for index in 0..<7 { app.buttons[prefix + ".spinLegend.\(index)"].tap() }
            XCTAssertEqual(try maxRails(), maximum, "Hidden tracks still determine the maximum")
            capture(page + "-cushions-maximum-one-track")
            for index in 0..<7 { app.buttons[prefix + ".spinLegend.\(index)"].tap() }
            app.buttons[hook + ".minimumPower"].tap()
            waitForResult("maxRails=0 ")
            XCTAssertTrue(state().contains("rails=1 "))
            try inspectMenu("cushions-zero-menu")
            app.buttons[prefix + ".cushions.dismissOutside"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
            app.buttons[hook + ".bumpPower"].tap()
            waitForResult("velocity=5.5")
            XCTAssertEqual(entry.value as? String, "1库")
            entry.tap(); app.buttons[prefix + ".cushions.2"].tap()
            app.buttons[prefix + ".more"].tap()
            app.buttons[prefix + ".cameraMode"].tap()
            app.buttons[prefix + ".dismissMenu"].tap()
            XCTAssertEqual(entry.value as? String, "2库")
            try inspectMenu("cushions-3D-menu", alignToTable: false)
            app.buttons[prefix + ".cushions.2"].tap()
            let top = app.buttons["shotCamera.temporaryTopDown"]
            XCTAssertTrue(top.waitForExistence(timeout: 5)); top.tap()
            capture(page + "-cushions-temporary")
            XCTAssertEqual(entry.value as? String, "2库")
            top.tap()
        }
    }

    func testAuditAtlasTargetsAndTeachingNotice() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        for (page,prefix) in [("separation","separationAngleAtlas"),("cushion","cushionEnglishAtlas")] {
            launch(["-dailyInteraction.sharedPage=\(page)"])
            XCTAssertTrue(app.buttons[prefix + ".more"].waitForExistence(timeout: 25))
            let ids = (0..<8).map { prefix + ".spinLegend.\($0)" }
            try geometry(ids + [prefix + ".metrics",prefix + ".trackCount"], name: page + "-baseline-frames")
            capture(page + "-baseline-eight")
            for i in 0..<8 {
                let item = app.buttons[ids[i]]
                XCTAssertTrue(item.isHittable); item.tap(); XCTAssertEqual(item.value as? String, "未选")
                item.tap(); XCTAssertEqual(item.value as? String, "已选")
            }
        }
        launch(["-dailyInteraction.sharedPage=angleDynamic", "-angleDynamic.hasDraggedOnce", "NO"])
        XCTAssertTrue(app.buttons["angleDynamic.more"].waitForExistence(timeout: 25))
        XCTAssertTrue(app.staticTexts["母球和目标球都可以拖动，指标实时联动"].waitForExistence(timeout: 5))
        capture("ad01-baseline-first-drag-notice")
    }
    func testAuditMissingTargetNotices() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        for (page,prefix) in [("separation","separationAngleAtlas"),("cushion","cushionEnglishAtlas")] {
            launch(["-dailyInteraction.sharedPage=\(page)"])
            XCTAssertTrue(app.buttons[prefix + ".more"].waitForExistence(timeout: 25))
            app.buttons["paletteBall__8"].tap()
            XCTAssertTrue(app.staticTexts["请摆好母球与目标球"].waitForExistence(timeout: 10))
            capture(page + "-baseline-missing-target")
        }
    }

    private func openTraining(_ title: String) {
        XCUIDevice.shared.orientation = .portrait
        launch()
        app.switchTab(.angle)
        let practice = app.buttons["angleHomeTab_准度"]
        XCTAssertTrue(practice.waitForExistence(timeout: 8)); practice.tap()
        trainingTitle = title
        let card = app.buttons[XCUIApplication.trainingCardTitle(title)]
        if card.waitForExistence(timeout: 5) { card.tap() }
        else { app.staticTexts[XCUIApplication.trainingCardTitle(title)].tap() }
    }

    func testAngleTrainingBothModes() throws {
        for mode in ["2D", "3D"] {
            openTraining(mode + "角度")
            let start = app.buttons["angleTraining.start"]
            XCTAssertTrue(start.waitForExistence(timeout: 10))
            capture(mode + "-settings-system")
            start.tap(); app.selectTrainingView(trainingTitle)
            let action = app.buttons["angleTraining.primaryAction"]
            XCTAssertTrue(action.waitForExistence(timeout: 10))
            let assist = app.buttons["angleTraining.assist"]
            XCTAssertEqual(assist.frame.width, assist.frame.height, accuracy: 1)
            XCTAssertGreaterThanOrEqual(assist.frame.width, 44)
            capture(mode + "-actions-neutral")
            assist.tap(); capture(mode + "-assist-enabled")
            action.tap()
            let submit = app.buttons["提交"]
            XCTAssertTrue(submit.waitForExistence(timeout: 5))
            XCTAssertFalse(submit.isEnabled)
            capture(mode + "-keypad-empty-system")
            app.buttons["4"].tap(); app.buttons["5"].tap()
            XCTAssertTrue(submit.isEnabled)
            capture(mode + "-keypad-value-system")
            app.buttons["取消"].tap()
            XCTAssertTrue(action.waitForExistence(timeout: 5)); action.tap()
            app.buttons["4"].tap(); app.buttons["5"].tap(); app.buttons["提交"].tap()
            XCTAssertTrue(app.buttons["下一题"].waitForExistence(timeout: 8))
            capture(mode + "-next-neutral")
            app.buttons["下一题"].tap()
            XCTAssertTrue(app.buttons["答题"].waitForExistence(timeout: 8))
            app.buttons["angleTraining.settings"].tap()
            let display = app.staticTexts["显示"].firstMatch
            let settings = app.buttons["angleTraining.trainingSettings"]
            XCTAssertTrue(settings.waitForExistence(timeout: 5))
            XCTAssertLessThan(display.frame.minY, settings.frame.minY)
            capture(mode + "-display-first-menu")
            settings.tap()
            XCTAssertTrue(app.buttons["training.settingsCancel"].waitForExistence(timeout: 5))
            capture(mode + "-settings-sheet-system")
        }
    }

    func testAimPointBothModes() throws {
        for mode in ["2D", "3D"] {
            openTraining(mode + "瞄准点")
            app.buttons["aimPointTraining.start"].tap(); app.selectTrainingView(trainingTitle)
            let submit = app.buttons["aimPointTraining.submit"]
            XCTAssertTrue(submit.waitForExistence(timeout: 15))
            let ruler = app.descendants(matching: .any).matching(identifier: "aimPointTraining.aimWheel").firstMatch
            try geometry(["aimPointTraining.aimWheel", "aimPointTraining.questionInfo", "aimPointTraining.submit"], name: mode + "-ruler-frames")
            capture(mode + "-ruler-and-submit")
            if mode == "3D" {
                let top = app.buttons["shotCamera.temporaryTopDown"]
                top.tap(); capture(mode + "-temporary-top")
                top.tap(); capture(mode + "-temporary-return")
            }
            ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
                .press(forDuration: 0.1, thenDragTo: ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65)))
            submit.tap()
            let next = app.buttons["aimPointTraining.next"]
            XCTAssertTrue(next.waitForExistence(timeout: 5))
            capture(mode + "-static-result")
            sleep(3)
            XCTAssertFalse(submit.exists)
            next.tap()
            XCTAssertTrue(submit.waitForExistence(timeout: 10))
            capture(mode + "-next-question")
        }
    }

    func testAtlasSingleColumnAndNotices() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        for (page,prefix) in [("separation","separationAngleAtlas"),("cushion","cushionEnglishAtlas")] {
            launch(["-dailyInteraction.sharedPage=\(page)"])
            XCTAssertTrue(app.buttons[prefix + ".more"].waitForExistence(timeout: 25))
            let ids = (0..<8).map { prefix + ".spinLegend.\($0)" }
            try geometry(ids + [prefix + ".trackCount"], name: page + "-final-eight-frames")
            capture(page + "-final-eight")
            for i in 0..<8 {
                let item = app.buttons[ids[i]]
                XCTAssertTrue(item.isHittable); XCTAssertFalse(item.label.isEmpty)
                XCTAssertTrue(app.windows.firstMatch.frame.contains(item.frame))
                if i > 0 { XCTAssertLessThanOrEqual(app.buttons[ids[i-1]].frame.maxY, item.frame.minY) }
                item.tap(); XCTAssertEqual(item.value as? String, "未选")
                item.tap(); XCTAssertEqual(item.value as? String, "已选")
            }
            for i in 0..<7 { app.buttons[ids[i]].tap() }
            app.buttons[ids[7]].tap()
            XCTAssertEqual(app.buttons[ids[7]].value as? String, "已选")
            XCTAssertEqual(app.staticTexts[prefix + ".trackCount"].label, "1/8")
            capture(page + "-one-track-retained")
            app.buttons[prefix + ".more"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            app.buttons[prefix + ".cameraMode"].tap()
            app.buttons[prefix + ".dismissMenu"].tap()
            let top = app.buttons["shotCamera.temporaryTopDown"]
            XCTAssertTrue(top.waitForExistence(timeout: 8))
            capture(page + "-3D-one-track")
            top.tap()
            let scene = app.descendants(matching: .any).matching(identifier: "table.scene").firstMatch
            func snapshot() throws -> [String: Any] {
                try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(scene.value as? String).utf8)) as? [String: Any])
            }
            var previous = try snapshot()
            var stable = false
            for _ in 0..<8 {
                usleep(250_000)
                let current = try snapshot()
                if current["diagramSurface"] as? String == "temporaryTopDown",
                   (current["camera"] as? [Double]) == (previous["camera"] as? [Double]),
                   (current["displayedTable"] as? [Double]) == (previous["displayedTable"] as? [Double]) {
                    stable = true; break
                }
                previous = current
            }
            XCTAssertTrue(stable, "Temporary overlay and camera/table projection must settle")
            XCTAssertEqual(try snapshot()["standardTemporaryTable"] as? Bool, true, "P01 atlases use the shared temporary top-down projection")
            try geometry(["table.scene"], name: page + "-temporary-stable-probe")
            capture(page + "-temporary-one-track")
            top.tap()
            XCTAssertEqual(app.buttons[ids[7]].value as? String, "已选")
            app.buttons[prefix + ".more"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            app.buttons[prefix + ".cameraMode"].tap()
            app.buttons[prefix + ".dismissMenu"].tap()
            app.buttons["paletteBall__8"].tap()
            let notice = app.descendants(matching: .any).matching(identifier: prefix + ".status").firstMatch
            XCTAssertTrue(notice.waitForExistence(timeout: 10))
            XCTAssertLessThan(notice.frame.midY, app.windows.firstMatch.frame.midY)
            capture(page + "-missing-target-top")
        }
    }

    func testCueOnlyPaletteHintFollowsTableContents() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(["-dailyInteraction.sharedPage=angleDynamic"])
        let ball = app.buttons["paletteBall__8"]
        XCTAssertTrue(ball.waitForExistence(timeout: 25))
        let hint = app.descendants(matching: .any).matching(identifier: "palette.placementHint").firstMatch
        XCTAssertFalse(hint.exists)
        ball.tap()
        XCTAssertTrue(hint.waitForExistence(timeout: 5))
        XCTAssertTrue(hint.label.contains("点击球库中的球，或将球拖到桌上。"))
        capture("cue-only-palette-hint")
        let retired = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: hint)
        XCTAssertEqual(XCTWaiter.wait(for: [retired], timeout: 4), .completed)
        XCTAssertEqual(ball.value as? String, "未在桌上")
        ball.tap()
        XCTAssertFalse(hint.exists)
        ball.tap()
        XCTAssertTrue(hint.waitForExistence(timeout: 5))

        let table = app.descendants(matching: .any).matching(identifier: "table.scene").firstMatch
        let value = try XCTUnwrap(table.value as? String)
        let probe = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any])
        let rect = try XCTUnwrap(probe["displayedTable"] as? [Double])
        XCTAssertEqual(rect.count, 4)
        let destination = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: (rect[0] + rect[2]) / 2, dy: (rect[1] + rect[3]) / 2))
        ball.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.2, thenDragTo: destination, withVelocity: 150, thenHoldForDuration: 0.3)
        XCTAssertEqual(ball.value as? String, "在桌上")
        XCTAssertFalse(hint.exists)
    }

    func testComposerClearShowsPaletteHintUntilFirstBallIsAdded() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(["-dailyInteraction.sharedPage=composer"])
        let more = app.buttons["freeplay.moreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 25))
        more.tap()
        let clear = app.buttons["composer.clear"]
        let menu = app.descendants(matching: .any).matching(identifier: "dailyClearance.menuPanel").firstMatch
        for _ in 0..<5 where !clear.isHittable {
            menu.swipeUp()
        }
        clear.tap()
        app.buttons["清空桌面"].tap()
        let hint = app.descendants(matching: .any).matching(identifier: "palette.placementHint").firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5))
        capture("composer-cue-only-palette-hint")
        app.buttons["paletteBall__1"].tap()
        XCTAssertFalse(hint.exists)
    }

    func testAngleDynamicNoticeAtTop() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(["-dailyInteraction.sharedPage=angleDynamic", "-angleDynamic.hasDraggedOnce", "NO"])
        XCTAssertTrue(app.buttons["angleDynamic.more"].waitForExistence(timeout: 25))
        let notice = app.descendants(matching: .any).matching(identifier: "angleDynamic.status").firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        XCTAssertLessThan(notice.frame.midY, app.windows.firstMatch.frame.midY)
        capture("ad01-first-drag-notice-top")
        let table = app.descendants(matching: .any).matching(identifier: "table.scene").firstMatch
        let metrics = app.descendants(matching: .any).matching(identifier: "angleDynamic.metrics").firstMatch
        let before = metrics.label
        let probe = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(try XCTUnwrap(table.value as? String).utf8)) as? [String: Any])
        let balls = try XCTUnwrap(probe["balls"] as? [[String: Any]])
        let ball = try XCTUnwrap(balls.first { $0["key"] as? String == "_8" })
        let point = try XCTUnwrap(ball["screen"] as? [Double])
        let origin = table.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: point[0], dy: point[1])).press(forDuration: 0.2,
            thenDragTo: origin.withOffset(CGVector(dx: point[0] + 110, dy: point[1] + 40)),
            withVelocity: XCUIGestureVelocity(rawValue: 150), thenHoldForDuration: 0.2)
        XCTAssertNotEqual(metrics.label, before)
        // NSArgumentDomain's NO override is intentionally fixed during this
        // launch. Drop it on relaunch to verify the drag persisted completion.
        launch(["-dailyInteraction.sharedPage=angleDynamic"])
        XCTAssertTrue(app.buttons["angleDynamic.more"].waitForExistence(timeout: 25))
        let restoredNotice = app.descendants(matching: .any).matching(identifier: "angleDynamic.status").firstMatch
        XCTAssertFalse(restoredNotice.exists && restoredNotice.label.contains("母球和目标球都可以拖动"))
        capture("ad01-after-drag-relaunch-guidance-cleared")
    }

    func testAimPointFreeReadoutCapacity() throws {
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication.launchClean(extraArgs: ["-w7.forceDailyLimitNear", "-v50.inMemoryStore", "-v62.fixture", "-appearanceMode", "system"])
        app.switchTab(.angle); app.buttons["angleHomeTab_准度"].tap()
        trainingTitle = "2D瞄准点"
        let card = app.buttons["瞄准点"]
        XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
        XCTAssertTrue(app.buttons["aimPointTraining.start"].waitForExistence(timeout: 15))
        app.buttons["aimPointTraining.start"].tap(); app.selectTrainingView(trainingTitle)
        XCTAssertTrue(app.buttons["aimPointTraining.submit"].waitForExistence(timeout: 40))
        XCTAssertFalse(app.staticTexts["aimPointTraining.remaining"].exists)
        let answer = app.descendants(matching: .any).matching(identifier: "aimPointTraining.answerInfo").firstMatch
        XCTAssertTrue(answer.exists)
        XCTAssertTrue(answer.label.contains("作答")); XCTAssertTrue(answer.label.contains("均差"))
        XCTAssertTrue(app.windows.firstMatch.frame.contains(answer.frame))
        let question = app.descendants(matching: .any).matching(identifier: "aimPointTraining.questionInfo").firstMatch
        let track = app.descendants(matching: .any).matching(identifier: "aimPointTraining.aimWheel").firstMatch
        XCTAssertTrue(track.exists)
        XCTAssertEqual(track.frame.width, 44, accuracy: 1)
        XCTAssertLessThanOrEqual(question.frame.maxY, track.frame.minY)
        XCTAssertLessThanOrEqual(track.frame.maxY, answer.frame.minY)
        try geometry(["aimPointTraining.questionInfo", "aimPointTraining.answerInfo", "aimPointTraining.aimWheel"], name: "2D-free-capacity-44-hit")
        capture("2D-free-answer-status-and-ruler")
    }

}

/// Information hierarchy evidence uses identical boards before and after migration.
final class PlanningInformationUITests: XCTestCase {
    private var app: XCUIApplication!
    private var phase = "before"
    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate() }
    private func item(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func ready(_ element: XCUIElement, timeout: TimeInterval = 90) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true"), object: element)], timeout: timeout), .completed)
    }
    private func snap(_ name: String) throws {
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "pad" : (app.windows.firstMatch.frame.height < 390 ? "compact" : "phone")
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("output/information-simplification-20261014/\(phase)/\(device)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        usleep(350_000)
        let screenshot = XCUIScreen.main.screenshot()
        if !["help", "details", "-plan", "guide-reopened"].contains(where: name.contains) {
            XCTAssertGreaterThan(tableGreenFraction(screenshot.image), 0.02,
                "The rendered table must remain visible even with no notice: " + name)
        }
        try screenshot.pngRepresentation.write(to: root.appendingPathComponent(name + ".png"))
        try app.debugDescription.write(to: root.appendingPathComponent(name + ".txt"), atomically: true, encoding: .utf8)
        let attachment = XCTAttachment(screenshot: screenshot); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func tableGreenFraction(_ image: UIImage) -> Double {
        guard let image = image.cgImage else { return 0 }
        var pixels = [UInt8](repeating: 0, count: 64 * 64 * 4)
        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: 64, height: 64, bitsPerComponent: 8,
                bytesPerRow: 256, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: 64, height: 64))
        }
        var greenPixelCount = 0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let green = Double(pixels[index + 1])
            let other = max(Double(pixels[index]), Double(pixels[index + 2]))
            if green > other * 1.3 && green > 45 {
                greenPixelCount += 1
            }
        }
        return Double(greenPixelCount) / 4096
    }
    private func launch(_ page: String, scenario: String = "full", extraArgs: [String] = [], learned: Bool? = true) {
        app?.terminate(); XCUIDevice.shared.orientation = .landscapeLeft
        var args = ["-forcePremium", "-v50.inMemoryStore", "-v51.followSystemAppearance", "-appearanceMode", "system",
                    "-deeplink." + (page == "planthree" ? "planThree" : page)]
        if let learned { args += ["-\(page).informationLearned", learned ? "YES" : "NO"] }
        if page == "planthree" { args += ["-planThree.twoBall"] }
        app = XCUIApplication.launchClean(extraArgs: args + extraArgs)
        XCTAssertTrue(item(page + ".template").waitForExistence(timeout: 45))
        usleep(500_000)
        mode(page, "2D")
    }
    private func mode(_ page: String, _ mode: String) {
        ready(app.buttons[page + ".more"]); app.buttons[page + ".more"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let camera = app.buttons[page + ".cameraMode"]; ready(camera)
        if camera.value as? String != mode { camera.tap() }
        app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
    }
    private func solve(_ page: String) {
        if page == "silu" {
            app.buttons["silu.tool"].tap(); app.buttons["silu.tool.region"].tap()
            let table = item("table.scene")
            table.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.4)).press(forDuration: 0.1,
                thenDragTo: table.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.77)))
        }
        ready(app.buttons[page + ".strike"])
    }
    func testBefore() throws { try capturePages() }
    func testAfter() throws { phase = "after"; try capturePages() }
    private func capturePages() throws {
        for page in ["planthree", "silu"] {
            launch(page); try snap(page + "-initial")
            solve(page); try snap(page + "-solved")
            if page == "planthree" {
                try snap(page + "-plan")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.85)).tap()
            }
            if phase == "after" {
                XCTAssertFalse(item("planthree.rolesSummary").exists)
                let solution = app.buttons["solver.nextSolution"]
                XCTAssertTrue(solution.exists)
                XCTAssertTrue(solution.label.hasPrefix("解"))
                XCTAssertFalse(app.buttons["当前方案详情"].exists)
            }
            app.buttons["shotStage.spinEntry"].tap(); XCTAssertTrue(item("spinPad.disc").waitForExistence(timeout: 5))
            try snap(page + "-spin"); app.buttons["关闭打点"].tap()
            mode(page, "3D"); try snap(page + "-3d")
            if phase == "after" {
                app.buttons[page + ".strike"].tap(); ready(app.buttons[page + ".undo"])
                try snap(page + "-settled")
                app.buttons[page + ".undo"].tap(); ready(app.buttons[page + ".strike"])
                try snap(page + "-undo")
            }
        }
    }

    private func openHelp(_ page: String) {
        app.buttons[page + ".more"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let help = app.buttons[page + ".help"]
        let scroll = item("dailyClearance.menuScroll")
        XCTAssertTrue(scroll.waitForExistence(timeout: 5))
        for _ in 0..<16 where !help.exists || !scroll.frame.contains(help.frame) {
            let above = help.exists && help.frame.minY < scroll.frame.minY
            scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: above ? 0.35 : 0.65))
                .press(forDuration: 0.1, thenDragTo: scroll.coordinate(
                    withNormalizedOffset: CGVector(dx: 0.4, dy: above ? 0.65 : 0.35)))
        }
        XCTAssertTrue(help.exists && scroll.frame.contains(help.frame))
        ready(help); help.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(item("planning.help").waitForExistence(timeout: 5))
    }
    func testAdaptiveHelpAndSelection() throws {
        phase = "after"
        for page in ["planthree", "silu"] {
            launch(page, extraArgs: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            if UIDevice.current.userInterfaceIdiom == .pad {
                XCUIDevice.shared.orientation = .portrait
                XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    self.app.windows.firstMatch.frame.height > self.app.windows.firstMatch.frame.width
                }, object: nil)], timeout: 10), .completed)
            }
            try snap(page + "-maximum-type")
            openHelp(page); try snap(page + "-help-maximum-type")
            item("planning.help").swipeUp(); try snap(page + "-help-scrolled")
            app.buttons["planning.close"].tap()
            XCTAssertTrue(item(page + ".template").exists)
            if page == "planthree" {
                app.buttons["paletteBall__1"].tap()
                XCTAssertTrue((app.buttons["paletteBall__1"].value as? String ?? "").contains("当前击打球"))
                try snap("planthree-select-step")
            }
            mode(page, "3D")
            app.buttons["shotCamera.temporaryTopDown"].tap()
            try snap(page + "-temporary-maximum-type")
            app.buttons["shotCamera.temporaryTopDown"].tap()
        }
    }
    func testFailurePersistsAndFineTuningIsMarked() throws {
        phase = "r2/after"
        launch("silu"); solve("silu")
        app.buttons["shotStage.spinEntry"].tap()
        item("spinPad.disc").coordinate(withNormalizedOffset: CGVector(dx: 0.58, dy: 0.42)).tap()
        app.buttons["关闭打点"].tap(); ready(app.buttons["silu.strike"])
        XCTAssertTrue((app.buttons["solver.nextSolution"].value as? String ?? "").contains("微调"))
        try snap("silu-adjusted")
    }

    func testFirstGuideDismissalIsRememberedAndHelpCanReopen() throws {
        phase = "after"
        launch("silu", learned: false)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: item("silu.status"))], timeout: 6), .completed)
        try snap("silu-first-guide-expired")
        launch("silu", learned: nil)
        XCTAssertFalse(item("silu.status").exists)
        openHelp("silu"); try snap("silu-guide-reopened")
        app.buttons["planning.close"].tap()
    }


}

/// User-approved second pass: one visible solution count, no secondary solution menu.
final class InformationConsistencyUITests: XCTestCase {
    private var app: XCUIApplication!
    private var phase = "before"
    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate() }
    private func item(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func ready(_ e: XCUIElement, timeout: TimeInterval = 90) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true"), object: e)], timeout: timeout), .completed)
    }
    private func launch(_ page: String, maximum: Bool = false, scenario: String = "twoBall") {
        app?.terminate(); XCUIDevice.shared.orientation = .landscapeLeft
        var args = ["-forcePremium", "-v50.inMemoryStore", "-v51.followSystemAppearance", "-appearanceMode", "system", "-3dDrag.probe",
                    "-planthree.informationLearned", "YES", "-silu.informationLearned", "YES"]
        if maximum { args += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        switch page {
        case "planthree": args += ["-deeplink.planThree", "-planThree." + scenario]
        case "silu": args += ["-deeplink.silu"]
        case "composer": args += ["-dailyInteraction.sharedPage=composer"]
        case "freeplay": args += ["-deeplink.freePlay"]
        case "angleDynamic": args += ["-dailyInteraction.sharedPage=angleDynamic"]
        default: break
        }
        app = XCUIApplication.launchClean(extraArgs: args)
        if ["bankshot", "reflection"].contains(page) {
            app.switchTab(.angle); ready(app.buttons["angleHomeTab_进阶"]); app.buttons["angleHomeTab_进阶"].tap()
            let card = app.buttons[page == "bankshot" ? "翻袋" : "颗星解球"]; ready(card); card.tap()
        }
        let anchor = ["composer", "freeplay"].contains(page) ? page + ".landscape" : page + ".template"
        XCTAssertTrue(item(anchor).waitForExistence(timeout: 45))
        if !["composer", "freeplay"].contains(page) { mode(page, "2D") }
    }
    private func mode(_ page: String, _ mode: String) {
        let more = app.buttons[page + ".more"]; ready(more)
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let camera = app.buttons[page + ".cameraMode"]; ready(camera)
        if camera.value as? String != mode { camera.tap() }
        app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
    }
    private func snap(_ name: String) throws {
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "pad" : (min(app.windows.firstMatch.frame.width, app.windows.firstMatch.frame.height) < 390 ? "compact" : "phone")
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("output/information-simplification-20261014/r2/\(phase)/\(device)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let hierarchy = app.debugDescription
        usleep(350_000) // Capture after the popover presentation transaction commits.
        let shot = XCUIScreen.main.screenshot()
        try shot.pngRepresentation.write(to: root.appendingPathComponent(name + ".png"))
        try hierarchy.write(to: root.appendingPathComponent(name + ".txt"), atomically: true, encoding: .utf8)
        let a = XCTAttachment(screenshot: shot); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private func solve(_ page: String) {
        if page == "silu" {
            app.buttons["silu.tool"].tap(); app.buttons["silu.tool.region"].tap()
            let table = item("table.scene")
            table.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.4)).press(forDuration: 0.1,
                thenDragTo: table.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.77)))
        }
        ready(app.buttons[page + ".strike"])
    }
    func testBefore() throws { try capturePages() }
    func testAfter() throws { phase = "after"; try capturePages() }
    private func capturePages() throws {
        for page in ["planthree", "silu", "bankshot", "reflection"] {
            launch(page); solve(page); try snap(page + "-solved")
            if page == "planthree" {
                ready(app.buttons["paletteBall__1"]); try snap(page + "-roles")
                if phase == "after" {
                    XCTAssertTrue((app.buttons["paletteBall__1"].value as? String ?? "").contains("当前击打球"))
                    XCTAssertFalse(app.buttons["planthree.role.4"].exists, "One/two-ball fixtures have no third slot")
                }
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.85)).tap()
            }
            if phase == "after" {
                let next = app.buttons["solver.nextSolution"]
                XCTAssertTrue(next.label.hasPrefix("解1/"))
                let count = Int(next.label.split(separator: "/").last!)!
                if count > 1 {
                    next.tap(); XCTAssertEqual(next.label, "解2/\(count)")
                    for _ in 1..<count { next.tap() }
                    XCTAssertEqual(next.label, "解1/\(count)")
                    next.press(forDuration: 1)
                    XCTAssertFalse(app.buttons["当前方案详情"].exists)
                    XCTAssertFalse(app.buttons["solver.selectSolution.0"].exists)
                } else { XCTAssertFalse(next.isEnabled) }
                try snap(page + "-simple-control")
            }
            mode(page, "3D"); try snap(page + "-3d")
        }
        for page in ["composer", "freeplay", "angleDynamic"] {
            launch(page); try snap(page + "-initial")
            if phase == "after" {
                let redundant = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "进袋 ·"))
                XCTAssertEqual(redundant.count, 0)
            }
        }
    }
    func testRolePromptExpiresAndMenuRemainsReadable() throws {
        phase = "after"
        launch("planthree"); solve("planthree")
        ready(app.buttons["paletteBall__1"]); try snap("planthree-roles")
        launch("planthree", maximum: true)
        XCTAssertEqual(app.buttons["solver.nextSolution"].label, "解")
        XCTAssertFalse(app.buttons["solver.nextSolution"].isEnabled)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .portrait
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                self.app.windows.firstMatch.frame.height > self.app.windows.firstMatch.frame.width
            }, object: nil)], timeout: 10), .completed)
        }
        ready(app.buttons["paletteBall__1"]); try snap("planthree-roles-maximum")
        let menuScroll = app.popovers.firstMatch.scrollViews.firstMatch
        if menuScroll.exists {
            menuScroll.swipeUp(); try snap("planthree-roles-maximum-bottom")
            menuScroll.swipeDown()
        }
        app.buttons["paletteBall__1"].press(forDuration: 1)
        app.buttons["清除此项"].tap()
        app.buttons["planthree.strike"].tap()
        let status = item("planthree.status")
        XCTAssertTrue(status.waitForExistence(timeout: 2)); XCTAssertTrue(status.label.contains("当前球"))
        try snap("planthree-prompt")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: status)], timeout: 6), .completed)
        try snap("planthree-prompt-expired")
        app.buttons["planthree.strike"].tap()
        XCTAssertTrue(status.waitForExistence(timeout: 2))
        mode("planthree", "3D"); app.buttons["shotCamera.temporaryTopDown"].tap(); try snap("planthree-temporary")
        launch("planthree", scenario: "twoBallDimmed"); try snap("planthree-user-region")
    }
}

/// Native palette placement: the preview's projected centre must survive release.
final class PalettePlacementUITests: XCTestCase {
    private var app: XCUIApplication!
    private var phase = "before"
    private var page = ""
    private let evidenceRun = UUID().uuidString
    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate() }
    private func item(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func ready(_ e: XCUIElement) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true"), object: e)], timeout: 60), .completed)
    }
    private var folder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("CuePhys-PalettePlacement/" + evidenceRun)
    }
    private func snap(_ name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let ax = app.debugDescription; usleep(300_000)
        let shot = XCUIScreen.main.screenshot()
        let image = XCTAttachment(screenshot: shot)
        image.name = page + "-" + name; image.lifetime = .keepAlways; add(image)
        let hierarchy = XCTAttachment(string: ax)
        hierarchy.name = page + "-" + name + "-hierarchy"; hierarchy.lifetime = .keepAlways; add(hierarchy)
        try shot.pngRepresentation.write(to: folder.appendingPathComponent(page + "-" + name + ".png"))
        try ax.write(to: folder.appendingPathComponent(page + "-" + name + ".txt"), atomically: true, encoding: .utf8)
    }
    private func probe() throws -> [String: Any] {
        let raw = try XCTUnwrap(item("table.scene").value as? String)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
    }
    private func launch(_ route: String, maximum: Bool = false) {
        app?.terminate(); XCUIDevice.shared.orientation = .landscapeLeft
        let prefix = ["bank": "bankshot", "diamond": "reflection", "separation": "separationAngleAtlas", "cushion": "cushionEnglishAtlas", "shot": "shotSimulation", "batch": "batchAuthor"]
        page = prefix[route] ?? route
        var args = ["-forcePremium", "-v50.inMemoryStore", "-v51.followSystemAppearance", "-appearanceMode", "system", "-3dDrag.probe", "-planthree.informationLearned", "YES", "-silu.informationLearned", "YES"]
        if maximum { args += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        if ["planthree", "silu"].contains(route) {
            args += ["-deeplink." + (route == "planthree" ? "planThree" : route)]
            if route == "planthree" { args += ["-planThree.twoBall"] }
        } else { args += ["-dailyInteraction.sharedPage=" + route] }
        // Another test may have left this page on a complete, locked break rack.
        app = XCUIApplication.launchClean(extraArgs: args,
            environment: ["BOARD_MEMORY_TEST_DOMAIN": evidenceRun + "-" + route])
        XCTAssertTrue(item("table.scene").waitForExistence(timeout: 45))
        if ["composer", "shot"].contains(route) {
            // This projection test computes a drop inside a 2D table. Explicitly
            // select that view instead of inheriting a previous 3D review state.
            let more = app.buttons["freeplay.moreMenu"]; ready(more); more.tap()
            let mode = app.buttons["freeplay.cameraMode"]; ready(mode)
            if mode.value as? String != "2D" { mode.tap() }
            XCTAssertEqual(mode.value as? String, "2D")
            let close = app.buttons["关闭菜单"].firstMatch; ready(close)
            close.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
        }
        let more = app.buttons[page + ".more"]
        if more.exists && !["composer", "shotSimulation", "batchAuthor"].contains(page) {
            more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); let mode = app.buttons[page + ".cameraMode"]; ready(mode)
            if mode.value as? String != "2D" { mode.tap() }
            app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
        }
    }
    private func drag(_ suffix: String = "drop", nearRail: Bool = false) throws {
        let table = item("table.scene")
        // A menu dismissal or a camera transition can keep all slots disabled briefly.
        // Choose a genuinely absent number, then wait for that specific button to unlock.
        let occupied = try XCTUnwrap(probe()["balls"] as? [[String: Any]]).compactMap { $0["key"] as? String }
        let key = try XCTUnwrap((1...15).map { "_\($0)" }.first { !occupied.contains($0) })
        let palette = app.buttons["paletteBall_" + key].firstMatch
        ready(palette)
        let p = try probe()
        let rect = try XCTUnwrap(p["displayedTable"] as? [Double])
        let window = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        let end = window.withOffset(CGVector(dx: rect[0] + (rect[2] - rect[0]) * (nearRail ? 0.015 : 0.62), dy: rect[1] + (rect[3] - rect[1]) * 0.65))
        try snap(suffix + "-start")
        XCTAssertEqual(palette.value as? String, "未在桌上", page)
        let started = Date().timeIntervalSince1970
        palette.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.2, thenDragTo: end, withVelocity: 150, thenHoldForDuration: 1.5)
        let finished = Date().timeIntervalSince1970
        try snap(suffix + "-end")
        let result = try probe()
        let event: [String: Any] = ["start": started, "end": finished, "key": key, "probe": result, "tableFrame": [table.frame.minX, table.frame.minY, table.frame.width, table.frame.height]]
        let eventData = try JSONSerialization.data(withJSONObject: event, options: [.prettyPrinted, .sortedKeys])
        try eventData.write(to: folder.appendingPathComponent(page + "-" + suffix + ".json"))
        let detail = XCTAttachment(data: eventData, uniformTypeIdentifier: "public.json")
        detail.name = page + "-" + suffix + "-geometry"; detail.lifetime = .keepAlways; add(detail)
        if phase == "after" {
            XCTAssertTrue(["在桌上", "本轮可击打"].contains(palette.value as? String ?? ""))
            let preview = try XCTUnwrap(result["palettePlacement"] as? [String: Any])
            let expected = try XCTUnwrap(preview["screen"] as? [Double])
            let balls = try XCTUnwrap(result["balls"] as? [[String: Any]])
            let ball = try XCTUnwrap(balls.first { $0["key"] as? String == key })
            let actual = try XCTUnwrap(ball["screen"] as? [Double])
            XCTAssertEqual(actual[0], expected[0], accuracy: 1)
            XCTAssertEqual(actual[1], expected[1], accuracy: 1)
            XCTAssertEqual(try XCTUnwrap(preview["diameter"] as? Double), try XCTUnwrap(ball["diameter"] as? Double), accuracy: 0.5)
        }
    }
    func testBefore() throws {
        for route in ["planthree", "angleDynamic", "composer", "bank"] { launch(route); try drag() }
        try prompts()
    }
    func testAfter() throws {
        phase = "after"
        for route in ["planthree", "angleDynamic", "composer", "bank", "diamond", "silu", "separation", "cushion", "shot", "batch"] { launch(route); try drag() }
        try prompts()
    }
    func testAfterCompact() throws {
        phase = "after"
        for route in ["planthree", "angleDynamic", "composer"] { launch(route); try drag() }
        try prompts()
    }
    /// Palette geometry regression is independent of the role-notice UI contract.
    func testAllPagePalettePlacements() throws {
        phase = "after"
        continueAfterFailure = true
        for route in ["planthree", "angleDynamic", "composer", "bank", "diamond", "silu", "separation", "cushion", "shot", "batch"] {
            XCTContext.runActivity(named: route) { _ in
                launch(route)
                do { try drag() } catch { XCTFail("\(route) placement failed: \(error)") }
            }
        }
    }
    func testProjectionAndExtraction() throws {
        phase = "after"
        launch("planthree")
        item("table.scene").pinch(withScale: 1.4, velocity: 1)
        try drag("zoomed")
        item("table.scene").doubleTap()
        try drag("near-rail", nearRail: true)
        let more = app.buttons["planthree.more"]
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        app.buttons["planthree.cameraMode"].tap()
        app.buttons["planthree.dismissMenu"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
        ready(app.buttons["shotCamera.temporaryTopDown"]); app.buttons["shotCamera.temporaryTopDown"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? self.probe()["standardTemporaryTable"] as? Bool) == true
        }, object: nil)], timeout: 10), .completed)
        try drag("temporary")
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .portrait
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                self.app.windows.firstMatch.frame.height > self.app.windows.firstMatch.frame.width
            }, object: nil)], timeout: 10), .completed)
            try drag("portrait-temporary")
        }
        app.terminate(); page = "extract"
        app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-extract.confirmDemo", "-3dDrag.probe", "-v51.followSystemAppearance", "-appearanceMode", "system"])
        app.switchTab(.angle); ready(app.buttons["angleHomeTab_走位"]); app.buttons["angleHomeTab_走位"].tap()
        let card = app.buttons["拍照建球形"]; ready(card); card.tap()
        XCTAssertTrue(item("table.scene").waitForExistence(timeout: 30))
        try drag("confirm")
    }

    func testComposerHostIntegration() throws {
        phase = "after"
        launch("composer"); page += "-integration"; try drag()
    }

    #if targetEnvironment(simulator)
    // BatchAuthoringView is a simulator-only content production tool.
    func testBatchHostIntegration() throws {
        phase = "after"
        launch("batch"); page += "-integration"; try drag()
    }
    #endif

    func testTableDragAndPersistentHint() throws {
        phase = "after"
        launch("planthree")
        let initial = try probe()
        let before = try XCTUnwrap((initial["balls"] as? [[String: Any]])?.first { $0["key"] as? String == "_2" })
        let centre = try XCTUnwrap(before["screen"] as? [Double])
        let frame = item("table.scene").frame
        let origin = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: frame.minX + centre[0], dy: frame.minY + centre[1]))
        let end = origin.withOffset(CGVector(dx: frame.minX + centre[0] - 60, dy: frame.minY + centre[1] - 20))
        try snap("table-drag-start")
        let started = Date().timeIntervalSince1970
        start.press(forDuration: 0.2, thenDragTo: end, withVelocity: 100, thenHoldForDuration: 1.5)
        let finished = Date().timeIntervalSince1970
        try snap("table-drag-end")
        let result = try probe()
        let after = try XCTUnwrap((result["balls"] as? [[String: Any]])?.first { $0["key"] as? String == "_2" })
        XCTAssertEqual(before["scale"] as? [Double], after["scale"] as? [Double])
        XCTAssertNotEqual(before["world"] as? [Double], after["world"] as? [Double])
        try JSONSerialization.data(withJSONObject: ["start": started, "end": finished, "before": initial, "probe": result], options: [.prettyPrinted, .sortedKeys]).write(to: folder.appendingPathComponent("planthree-table-drag.json"))
    }

    private func prompts() throws {
        for maximum in [false, true] {
            launch("planthree", maximum: maximum)
            ready(app.buttons["paletteBall__1"]); app.buttons["paletteBall__1"].tap()
            XCTAssertTrue(item("planthree.status").waitForExistence(timeout: 2))
            if phase == "after" { XCTAssertFalse(item("planning.dismissNotice").exists) }
            try snap(maximum ? "prompt-maximum" : "prompt")
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: item("planthree.status"))], timeout: 6), .completed)
        }
    }
}

// F3. Run the same real routes under each app language. Keep the original
// assertion vocabulary, storage keys and the fixed two-ball fixture intact.
extension RemainingTeachingAdoptionUITests {
    func testPlanningLanguageHans() throws { try exercisePlanningLanguage("zh-Hans") }
    func testPlanningLanguageHant() throws { try exercisePlanningLanguage("zh-Hant") }
    func testPlanningLanguageEnglish() throws { try exercisePlanningLanguage("en") }

    private struct PlanningCopy {
        let code: String
        func text(_ hans: String, _ hant: String, _ en: String) -> String {
            code == "en" ? en : code == "zh-Hant" ? hant : hans
        }
        var shoot: String { text("击球", "擊球", "Shoot") }
        var help: String { text("操作说明", "操作說明", "How to use") }
        var solution: String { text("解", "解", "Solution") }
        var retry: String { text("重打", "重打", "Retry shot") }
    }

    private func planningEvidence(_ copy: PlanningCopy, _ page: String, _ stage: String) {
        let name = "language-" + page + "-" + stage + "-" + copy.code
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func planningWait(_ item: XCUIElement, _ predicate: NSPredicate, _ seconds: TimeInterval = 8) {
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: item)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: seconds), .completed,
                       "Expected \(predicate) on \(item)")
    }

    private func planningNotice(_ copy: PlanningCopy, _ page: String, _ stage: String, _ content: String) {
        let status = element(page + ".status")
        planningWait(status, NSPredicate(format: "exists == true AND label CONTAINS %@", content), 35)
        planningEvidence(copy, page, stage)
    }

    private func exercisePlanningLanguage(_ code: String) throws {
        let copy = PlanningCopy(code: code)
        for page in ["planthree", "silu"] {
            launch(page, extraArgs: ["-app.language.v1", code, "-auth.deviceGuestID", UUID().uuidString,
                                    "-dailyLayout.probe", "-" + page + ".informationLearned", "YES"])
            let plan = page == "planthree"
            XCTAssertEqual(element(page + ".template").label, plan
                ? copy.text("打一走二想三", "打一走二想三", "Three-Ball Planning")
                : copy.text("走位求解", "走位求解", "Position Solver"))
            openMore(page)
            let camera = app.buttons[page + ".cameraMode"]
            ready(camera)
            if camera.value as? String != "2D" { camera.tap() }
            XCTAssertEqual(camera.value as? String, "2D")
            if !plan {
                let side = revealMenuItem("silu.sideSpin")
                XCTAssertEqual(side.label, copy.text("允许左右塞", "允許加左右塞", "Allow sidespin"))
                let basic = revealMenuItem("silu.basicOnly")
                XCTAssertEqual(basic.label, copy.text("仅基础走位（≤1库）", "僅限基本走位（最多碰 1 庫）",
                                                      "Basic position play only (at most 1 rail)"))
                planningEvidence(copy, page, "settings")
            }
            let help = revealMenuItem(page + ".help")
            XCTAssertEqual(help.label, copy.help)
            help.tap()
            XCTAssertTrue(element("planning.help").waitForExistence(timeout: 8))
            let heading = plan ? copy.text("摆球与求解", "擺球與求解", "Layout and solutions")
                               : copy.text("约束工具", "限制條件工具", "Constraint tools")
            XCTAssertTrue(app.staticTexts[heading].waitForExistence(timeout: 5))
            let close = app.buttons["planning.close"]
            XCTAssertEqual(close.label, copy.text("关闭", "關閉", "Close"))
            planningEvidence(copy, page, "help")
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 6))
            XCTAssertEqual(app.buttons[page + ".replay"].label, copy.text("回放", "重播", "Replay"))
            if plan { try checkPlanningChoices(copy) }
            else { try checkPlanningTools(copy) }
        }
    }

    private func assertPlanningSolution(_ copy: PlanningCopy, _ page: String) throws {
        let next = app.buttons["solver.nextSolution"]
        let pattern = copy.text("解1/[1-9][0-9]*", "解 1/[1-9][0-9]*", "Solution 1 of [1-9][0-9]*")
        planningWait(next, NSPredicate(format: "exists == true AND label MATCHES %@", pattern), 90)
        let strike = app.buttons[page + ".strike"]
        ready(strike)
        XCTAssertEqual(strike.label, copy.shoot)
        let state = try XCTUnwrap(element(page + ".layoutState").value as? String)
        XCTAssertTrue(state.contains("index=0 ") && state.contains("adjusted=false "), state)
        let count = try XCTUnwrap(state.split(separator: " ").first(where: { $0.hasPrefix("solutions=") }))
        let total = try XCTUnwrap(Int(count.dropFirst("solutions=".count)))
        XCTAssertGreaterThan(total, 0)
        XCTAssertEqual(next.label, copy.text("解1/\(total)", "解 1/\(total)", "Solution 1 of \(total)"))
        XCTAssertEqual(next.isEnabled, total > 1)
        planningEvidence(copy, page, "solved")
    }

    private func checkPlanningChoices(_ copy: PlanningCopy) throws {
        let page = "planthree"
        try assertPlanningSolution(copy, page)
        let first = app.buttons["paletteBall__1"]
        let second = app.buttons["paletteBall__2"]
        XCTAssertEqual(first.value as? String, copy.text("当前击打球，右上角袋", "目前要打的球，右上角袋",
                                                        "Current ball, top right corner pocket"))
        XCTAssertEqual(second.value as? String, copy.text("下一颗目标球，右下角袋", "下一顆目標球，右下角袋",
                                                         "Next object ball, bottom right corner pocket"))
        let back = app.buttons["planthree.undo"]
        XCTAssertEqual(back.label, copy.text("上一步", "上一步", "Previous step"))
        back.tap()
        let strike = app.buttons["planthree.strike"]
        ready(strike)
        XCTAssertEqual(second.value as? String, copy.text("下一颗目标球，袋口未选择", "下一顆目標球，尚未選袋",
                                                         "Next object ball, No pocket selected"))
        XCTAssertEqual(app.buttons["solver.nextSolution"].label, copy.solution)
        strike.tap()
        planningNotice(copy, page, "missing", copy.text("请选择第二颗球的袋口", "請為第二顆球選袋", "Choose a pocket for the second ball"))
        XCTAssertTrue(element("planthree.status").waitForNonExistence(timeout: 8))
        XCTAssertFalse(app.buttons["planthree.replay"].isEnabled)
    }

    private func checkPlanningTools(_ copy: PlanningCopy) throws {
        let page = "silu"
        let strike = app.buttons["silu.strike"]
        let undo = app.buttons["silu.undo"]
        XCTAssertFalse(strike.isEnabled)
        XCTAssertEqual(undo.label, copy.retry)
        let tool = app.buttons["silu.tool"]
        ready(tool)
        tool.tap()
        let area = app.buttons["silu.tool.region"]
        let finish = app.buttons["silu.tool.restPoint"]
        let via = app.buttons["silu.tool.passPoint"]
        ready(area)
        XCTAssertEqual(area.label, copy.text("落区", "停球區", "Finish area"))
        XCTAssertEqual(finish.label, copy.text("落点", "停球點", "Finish point"))
        XCTAssertEqual(via.label, copy.text("过点", "通過點", "Via point"))
        XCTAssertLessThan(area.frame.minY, finish.frame.minY)
        XCTAssertLessThan(finish.frame.minY, via.frame.minY)
        XCTAssertTrue(via.isHittable)
        planningEvidence(copy, page, "tools")
        via.tap()
        XCTAssertTrue(via.waitForNonExistence(timeout: 5))
        let viaName = copy.text("过点", "通過點", "Via point")
        planningWait(tool, NSPredicate(format: "label == %@", viaName))
        tool.tap()
        ready(via)
        XCTAssertEqual(via.value as? String, copy.text("已选", "已選取", "Selected"))
        finish.tap()
        planningWait(tool, NSPredicate(format: "label == %@", copy.text("落点", "停球點", "Finish point")))
        XCTAssertTrue(finish.waitForNonExistence(timeout: 5))
        prepareSolution(page)
        try assertPlanningSolution(copy, page)
        XCTAssertTrue((element("silu.layoutState").value as? String ?? "").contains("constraint=true"))
        let replay = app.buttons["silu.replay"]
        XCTAssertFalse(replay.isEnabled)
        strike.tap()
        ready(replay)
        // On a cleared table the placement hint owns the notice slot. Compare
        // the actual palette and controls, independent of transient feedback.
        let first = app.buttons["paletteBall__1"]
        let after = try XCTUnwrap(first.value as? String)
        XCTAssertEqual(after, copy.text("未在桌上", "不在球檯上", "Off the table"))
        replay.tap()
        ready(undo, timeout: 60)
        XCTAssertEqual(first.value as? String, after)
        XCTAssertTrue(replay.isEnabled)
        planningEvidence(copy, page, "replayed")
        undo.tap()
        ready(strike)
        XCTAssertEqual(first.value as? String, copy.text("在桌上", "在球檯上", "On the table"))
        XCTAssertFalse(replay.isEnabled)
        let clear = app.buttons["silu.clearConstraint"]
        ready(clear)
        XCTAssertEqual(clear.label, copy.text("清除", "清除", "Clear"))
        clear.tap()
        planningWait(strike, NSPredicate(format: "enabled == false"))
        XCTAssertEqual(app.buttons["solver.nextSolution"].label, copy.solution)
        XCTAssertTrue((element("silu.layoutState").value as? String ?? "").contains("constraint=false"))
        planningEvidence(copy, page, "cleared")
    }
}

// A5. Isolate the saved table as well as the account. Use the native solver,
// the actual More menu and the unmodified layout probe for identity checks.
extension RemainingTeachingAdoptionUITests {
    func testSolverLanguageHans() throws { try exerciseSolverLanguage("zh-Hans") }
    func testSolverLanguageHant() throws { try exerciseSolverLanguage("zh-Hant") }
    func testSolverLanguageEnglish() throws { try exerciseSolverLanguage("en") }

    private func exerciseSolverLanguage(_ code: String) throws {
        let copy = PlanningCopy(code: code)
        for (page, route) in [("bankshot", "bank"), ("reflection", "diamond")] {
            let bank = route == "bank"
            app?.terminate()
            XCUIDevice.shared.orientation = .landscapeLeft
            app = XCUIApplication.launchClean(extraArgs: [
                "-forcePremium", "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
                "-dailyInteraction.sharedPage=" + route, "-dailyLayout.probe", "-app.language.v1", code
            ], environment: ["BOARD_MEMORY_TEST_DOMAIN": UUID().uuidString])
            let template = element(page + ".template")
            XCTAssertTrue(template.waitForExistence(timeout: 45))
            XCTAssertEqual(template.label, bank
                ? copy.text("翻袋", "目標球碰庫入袋", "Bank Shots")
                : copy.text("颗星解球", "母球碰庫解球", "Diamond System Kicks"))
            let mode = app.buttons["solver.mode"], strike = app.buttons[page + ".strike"]
            let state = element(page + ".layoutState")
            ready(strike)
            XCTAssertEqual(strike.label, copy.shoot)
            XCTAssertEqual(mode.label, copy.text("切换自由", "切換到自由瞄準", "Switch to free aim"))
            XCTAssertEqual(mode.value as? String, copy.text("求解", "求解", "Solve"))
            XCTAssertFalse(element("solver.status").exists)
            let solve = try XCTUnwrap(state.value as? String)
            let next = app.buttons["solver.nextSolution"]
            let count = try XCTUnwrap(solve.split(separator: " ").first { $0.hasPrefix("solutions=") })
            let total = try XCTUnwrap(Int(count.dropFirst("solutions=".count)))
            XCTAssertGreaterThan(total, 0)
            XCTAssertTrue(solve.contains(" index=0 "), solve)
            XCTAssertEqual(next.label, copy.text("解1/\(total)", "解 1/\(total)", "Solution 1 of \(total)"))
            XCTAssertEqual(next.isEnabled, total > 1)
            let identity = try XCTUnwrap(solve.components(separatedBy: " mode=").first)
            XCTAssertTrue(identity.hasPrefix("target=_8 pocket="))
            if bank { XCTAssertTrue((0..<6).contains(Int(identity.dropFirst("target=_8 pocket=".count)) ?? -1)) }
            else { XCTAssertEqual(identity, "target=_8 pocket=-1") }
            XCTAssertTrue(solve.contains(" mode=solve cushions=-1 "))
            XCTAssertTrue(solve.contains(" status=解 "))
            planningEvidence(copy, page, "solved")
            try checkSolverRails(copy, page, state)
            openMore(page)
            let info = revealMenuItem("solver.info")
            XCTAssertEqual(info.label, copy.text("原理说明", "原理說明", "How it works"))
            info.tap()
            let done = app.buttons["solver.info.done"]
            ready(done)
            XCTAssertEqual(done.label, copy.text("完成", "完成", "Done"))
            XCTAssertTrue(app.staticTexts[copy.text("这是什么", "這是什麼", "Overview")].exists)
            let heading = bank
                ? copy.text("翻袋原理", "灌球原理", "How bank shots work")
                : copy.text("颗星解球原理", "球檯刻度與解球", "Kicks and the diamonds")
            XCTAssertTrue(app.navigationBars[heading].waitForExistence(timeout: 5))
            planningEvidence(copy, page, "principle")
            done.tap()
            planningWait(mode, NSPredicate { _, _ in mode.isHittable })
            mode.tap()
            planningWait(state, NSPredicate(format: "value BEGINSWITH %@", identity + " mode=free "))
            XCTAssertEqual(mode.label, copy.text("切换求解", "切換到求解模式", "Switch to Solve"))
            XCTAssertEqual(mode.value as? String, copy.text("自由", "自由瞄準", "Free aim"))
            XCTAssertEqual(app.buttons["solver.undo"].label, copy.retry)
            XCTAssertEqual(app.buttons["solver.replay"].label, copy.text("回放", "重播", "Replay"))
            let status = element("solver.status")
            XCTAssertTrue(status.waitForExistence(timeout: 10))
            let raw = try XCTUnwrap((state.value as? String)?.components(separatedBy: " status=").last)
            if raw.hasPrefix("首碰 ") {
                XCTAssertTrue(status.label.hasPrefix(copy.text("首碰 ", "先碰 ", "First contact with the ")))
                let angle = try XCTUnwrap(raw.components(separatedBy: "切角 ").last?.split(separator: "°").first)
                XCTAssertTrue(status.label.contains(String(angle) + "°"))
            } else {
                XCTAssertTrue(raw.hasPrefix("空杆"))
                XCTAssertTrue(status.label.hasPrefix(copy.text("空杆", "目前瞄不到球", "No ball in line.")))
            }
            planningEvidence(copy, page, "free")
            openMore(page)
            let restore = revealMenuItem("solver.restore")
            XCTAssertEqual(restore.label, copy.text("恢复球形", "還原球位", "Restore layout"))
            ready(restore)
            restore.tap()
            planningWait(mode, NSPredicate { _, _ in mode.isHittable })
            XCTAssertTrue((state.value as? String ?? "").hasPrefix(identity + " mode=free "))
            mode.tap()
            planningWait(state, NSPredicate(format: "value BEGINSWITH %@", identity + " mode=solve cushions=-1 "))
        }
    }

    private func checkSolverRails(_ copy: PlanningCopy, _ page: String, _ state: XCUIElement) throws {
        let rails = element("solver.cushions")
        let auto = copy.text("自动，全部库数", "自動，搜尋所有可用的碰庫次數", "Auto, all rail counts")
        XCTAssertEqual(rails.label, copy.text("求解库数", "求解的碰庫次數", "Rail count for the solver"))
        XCTAssertEqual(rails.value as? String, auto)
        rails.tap()
        let one = copy.text("1库", "1 庫", "1 rail")
        let choice = app.buttons[one]
        ready(choice)
        XCTAssertTrue(app.buttons[copy.text("2库", "2 庫", "2 rails")].exists)
        XCTAssertTrue(app.buttons[copy.text("3库", "3 庫", "3 rails")].exists)
        planningEvidence(copy, page, "rails")
        choice.tap()
        planningWait(rails, NSPredicate(format: "value == %@", one))
        XCTAssertTrue((state.value as? String ?? "").contains(" cushions=1 "))
        planningWait(rails, NSPredicate { _, _ in rails.isHittable })
        rails.tap()
        let reset = app.buttons[copy.text("自动", "自動", "Auto")]
        ready(reset)
        reset.tap()
        planningWait(rails, NSPredicate(format: "value == %@", auto))
        XCTAssertTrue((state.value as? String ?? "").contains(" cushions=-1 "))
    }
}

// A4. Use the real production pages, without parameter-changing UI hooks.
extension RemainingTeachingAdoptionUITests {
    func testAtlasLanguageHans() throws { try exerciseAtlasLanguage("zh-Hans") }
    func testAtlasLanguageHant() throws { try exerciseAtlasLanguage("zh-Hant") }
    func testAtlasLanguageEnglish() throws { try exerciseAtlasLanguage("en") }

    func testAtlasSpeedHans() throws { try exerciseAtlasSpeed("zh-Hans") }
    func testAtlasSpeedHant() throws { try exerciseAtlasSpeed("zh-Hant") }
    func testAtlasSpeedEnglish() throws { try exerciseAtlasSpeed("en") }

    private func openAtlas(_ route: String, page: String, copy: PlanningCopy) -> XCUIElement {
        let sidespin = route == "cushion"
        app?.terminate()
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication.launchClean(extraArgs: [
            "-forcePremium", "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
            "-dailyInteraction.sharedPage=" + route, "-dailyLayout.probe", "-app.language.v1", copy.code
        ], environment: ["BOARD_MEMORY_TEST_DOMAIN": UUID().uuidString])
        let template = element(page + ".template")
        XCTAssertTrue(template.waitForExistence(timeout: 40))
        XCTAssertEqual(template.label, sidespin
            ? copy.text("加塞吃库图谱", "側旋碰庫圖譜", "Sidespin off a rail")
            : copy.text("分离角图谱", "分離角圖譜", "Separation angle chart"))
        let state = element(page + ".layoutState")
        let solved = NSPredicate(format: "value CONTAINS 'computing=false target=_8 '")
        planningWait(state, solved, 25)
        return state
    }

    private func exerciseAtlasSpeed(_ code: String) throws {
        let copy = PlanningCopy(code: code)
        for (route, page) in [("separation", "separationAngleAtlas"), ("cushion", "cushionEnglishAtlas")] {
            let state = openAtlas(route, page: page, copy: copy)
            let power = element("shotStage.powerBar")
            let angle = element(page + ".metrics")
            let initial = try XCTUnwrap(state.value as? String)
            let cut = angle.label
            XCTAssertTrue(cut.contains(copy.text("切角", "切角", "Cut angle")))
            XCTAssertTrue(cut.contains("°"))
            XCTAssertTrue(power.isHittable)
            XCTAssertEqual(power.value as? String, "2.00")
            let speedLabel = copy.text("杆速", "球桿速度", "Cue speed")
            let stableParts = ["target=", "pocket=", "tracks=", "spinY="]
            func identity(_ raw: String) -> [Substring] {
                raw.split(separator: " ").filter { field in stableParts.contains { field.hasPrefix($0) } }
            }
            func readSpeed(_ raw: String) throws -> Double {
                let token = try XCTUnwrap(raw.split(separator: " ").first { $0.hasPrefix("velocity=") })
                return try XCTUnwrap(Double(token.dropFirst("velocity=".count)))
            }
            var previous = try readSpeed(initial)
            XCTAssertEqual(previous, 2, accuracy: 0.001)
            XCTAssertEqual(power.label, speedLabel)
            planningEvidence(copy, page, "speed-initial")
            for (stage, delta) in [("speed-up", CGFloat(-32)), ("speed-down", CGFloat(20))] {
                let start = power.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.6))
                start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 0, dy: delta)),
                            withVelocity: XCUIGestureVelocity(rawValue: 24), thenHoldForDuration: 0.2)
                planningWait(state, NSPredicate(format: "value CONTAINS 'computing=false target=_8 '"), 25)
                let current = try XCTUnwrap(state.value as? String)
                let speed = try readSpeed(current)
                if delta < 0 { XCTAssertGreaterThan(speed, previous) }
                else { XCTAssertLessThan(speed, previous) }
                XCTAssertEqual(power.value as? String, String(format: "%.2f", speed))
                XCTAssertEqual(power.label, speedLabel)
                XCTAssertEqual(identity(current), identity(initial))
                XCTAssertEqual(angle.label, cut)
                XCTAssertEqual(element(page + ".trackCount").label, "8/8")
                XCTAssertFalse(element(page + ".status").exists)
                planningEvidence(copy, page, stage)
                previous = speed
            }
        }
    }

    private func exerciseAtlasLanguage(_ code: String) throws {
        let copy = PlanningCopy(code: code)
        for (route, page) in [("separation", "separationAngleAtlas"), ("cushion", "cushionEnglishAtlas")] {
            let sidespin = route == "cushion"
            let state = openAtlas(route, page: page, copy: copy)
            let all = try XCTUnwrap(state.value as? String)
            XCTAssertTrue(all.contains(" tracks=0,1,2,3,4,5,6,7"))
            let angle = element(page + ".metrics")
            XCTAssertTrue(angle.label.contains(copy.text("切角", "切角", "Cut angle")))
            XCTAssertTrue(angle.label.contains("°"))
            let count = element(page + ".trackCount")
            XCTAssertEqual(count.label, "8/8")
            let selected = copy.text("已选", "已選取", "Selected")
            let unselected = copy.text("未选", "未選取", "Not selected")
            let legend = (0..<8).map { app.buttons[page + ".spinLegend.\($0)"] }
            for (i, button) in legend.enumerated() {
                XCTAssertEqual(button.label, sidespin
                    ? copy.text("左右塞第\(i + 1)档", "左右塞第 \(i + 1) 段", "Sidespin setting \(i + 1)")
                    : copy.text("高低杆第\(i + 1)档", "打點高度第 \(i + 1) 段", "Tip height setting \(i + 1)"))
                XCTAssertEqual(button.value as? String, selected)
                XCTAssertTrue(button.isHittable)
                if i > 0 { XCTAssertGreaterThanOrEqual(button.frame.minY, legend[i - 1].frame.maxY) }
            }
            planningEvidence(copy, page, "eight")
            for button in legend.prefix(7) {
                button.tap()
                XCTAssertEqual(button.value as? String, unselected)
            }
            legend[7].tap()
            XCTAssertEqual(legend[7].value as? String, selected)
            XCTAssertEqual(count.label, "1/8")
            XCTAssertEqual(state.value as? String, all.replacingOccurrences(of: "tracks=0,1,2,3,4,5,6,7", with: "tracks=7"))
            planningEvidence(copy, page, "last")
            try checkAtlasRails(copy, page, all)
            let ball = app.buttons["paletteBall__8"]
            ready(ball)
            ball.tap()
            let hint = element("palette.placementHint")
            XCTAssertTrue(hint.waitForExistence(timeout: 5))
            XCTAssertEqual(hint.label, copy.text("点击球库中的球，或将球拖到桌上。", "點一下球庫裡的球，或把球拖到球檯上。", "Tap a ball in the tray or drag it onto the table."))
            planningEvidence(copy, page, "place")
            planningWait(state, NSPredicate(format: "value CONTAINS 'computing=false target=none '"))
            XCTAssertTrue(angle.label.contains("—"))
            XCTAssertEqual(app.buttons[page + ".cushions"].value as? String,
                           copy.text("无碰库，显示完整轨迹", "沒有碰庫，顯示完整軌跡。", "No rail contact. Full path shown."))
            ball.tap()
            planningWait(state, NSPredicate(format: "value CONTAINS 'computing=false target=_8 '"), 25)
            XCTAssertEqual(count.label, "1/8")
            XCTAssertEqual(legend[7].value as? String, selected)
            XCTAssertFalse(hint.exists)
        }
    }

    private func checkAtlasRails(_ copy: PlanningCopy, _ page: String, _ all: String) throws {
        let maximumToken = try XCTUnwrap(all.split(separator: " ").first { $0.hasPrefix("maxRails=") })
        let maximum = try XCTUnwrap(Int(maximumToken.dropFirst("maxRails=".count)))
        XCTAssertGreaterThanOrEqual(maximum, 1)
        let menu = app.buttons[page + ".cushions"]
        XCTAssertEqual(menu.label, copy.text("轨迹库数", "軌跡碰庫次數", "Rails shown"))
        XCTAssertEqual(menu.value as? String, copy.text("1库", "1 庫", "1 rail"))
        menu.tap()
        XCTAssertTrue(element(page + ".cushions.menu").waitForExistence(timeout: 5))
        for n in 1...4 {
            let option = app.buttons[page + ".cushions.\(n)"]
            XCTAssertEqual(option.label, copy.text("\(n)库", "\(n) 庫", n == 1 ? "1 rail" : "\(n) rails"))
            XCTAssertEqual(option.isEnabled, n <= maximum)
            XCTAssertEqual(option.value as? String, n == 1
                ? copy.text("已选", "已選取", "Selected")
                : copy.text("未选", "未選取", "Not selected"))
        }
        planningEvidence(copy, page, "rails")
        app.buttons[page + ".cushions.1"].tap()
        planningWait(menu, NSPredicate { _, _ in menu.isHittable })
    }
}

final class BallPaletteStateUITests: XCTestCase {
    private func capture(_ label: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "palette-" + label
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func checkPhoto(_ route: String) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore",
            "-dailyInteraction.sharedPage=" + route, "-extract.confirmDemo"])
        defer { app.terminate() }
        let ball = app.descendants(matching: .any)["paletteBall__1"].firstMatch
        XCTAssertTrue(ball.waitForExistence(timeout: 30))
        XCTAssertEqual(ball.value as? String, "未在桌上")
        ball.tap()
        XCTAssertEqual(ball.value as? String, "在桌上")
        capture(route + "-placed")
        app.buttons["重新标记"].tap()
        let marked = app.descendants(matching: .any)["extraction.markSlot._3"].firstMatch
        XCTAssertTrue(marked.waitForExistence(timeout: 8))
        marked.tap()
        capture(route + "-selected")
        app.buttons["下一步"].tap()
        XCTAssertTrue(ball.waitForExistence(timeout: 15))
        capture(route + "-confirm")
    }
    func testPhotoPalette() { checkPhoto("extract") }
    func testBatchPhotoPalette() { checkPhoto("batchExtract") }
}
