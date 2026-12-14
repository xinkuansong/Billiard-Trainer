import XCTest

/// Exercises the production palette, including its SwiftUI gesture and the active renderer.
final class PaletteCameraModesUITests: XCTestCase {
    private var app: XCUIApplication!
    private var page = ""
    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate() }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }
    private func wait(_ condition: @escaping () -> Bool, _ message: String) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: 40), .completed, message)
    }
    private func ready(_ item: XCUIElement) {
        wait({ item.exists && item.isEnabled && item.isHittable }, "Control unavailable: \(item)")
    }
    private func probe() throws -> [String: Any] {
        let raw = try XCTUnwrap(element("table.scene").value as? String)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
    }
    private func balls() throws -> [[String: Any]] { try XCTUnwrap(probe()["balls"] as? [[String: Any]]) }
    private func matches(_ row: [String: Any], _ key: String) -> Bool {
        // Formation editors preserve an instance suffix; the library groups by ball number.
        (row["key"] as? String)?.split(separator: "@").first.map(String.init) == key
    }
    private func contains(_ key: String) -> Bool { (try? balls().contains { matches($0, key) }) == true }
    private func capture(_ name: String) throws {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = page + "-" + name; shot.lifetime = .keepAlways; add(shot)
        let data = try JSONSerialization.data(withJSONObject: probe(), options: [.sortedKeys, .prettyPrinted])
        let state = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        state.name = page + "-" + name + "-state"; state.lifetime = .keepAlways; add(state)
    }
    private func launch(_ route: String, cameraAudit: Bool = false) throws {
        app?.terminate(); XCUIDevice.shared.orientation = .landscapeLeft
        page = ["bank": "bankshot", "diamond": "reflection", "separation": "separationAngleAtlas",
                "cushion": "cushionEnglishAtlas", "formation": "freeplay", "composer": "freeplay", "shot": "freeplay"][route] ?? route
        var args = ["-forcePremium", "-v50.inMemoryStore", "-3dDrag.probe", "-freeLayout.ephemeral"]
        if cameraAudit { args += ["-v63.cameraDiagnostics", "-v67.cameraBaseline"] }
        if ["silu", "planthree"].contains(route) {
            args += ["-deeplink." + (route == "planthree" ? "planThree" : route)]
        } else if route == "formation" {
            args += ["-deeplink.customFormation", "-customFormation.owner=palette-\(UUID())"]
        } else { args += ["-dailyInteraction.sharedPage=" + route] }
        app = .launchClean(extraArgs: args)
        if route == "formation" {
            ready(app.buttons["formation.new"]); app.buttons["formation.new"].tap()
        }
        XCTAssertTrue(element("table.scene").waitForExistence(timeout: 45))
        if route == "formation" {
            ready(app.buttons["paletteBall__1"]); app.buttons["paletteBall__1"].tap()
            wait({ self.contains("_1") }, "Initial editable target")
            for key in ["_12", "_13", "_14", "_15"] {
                app.buttons["paletteBall_" + key].tap()
                wait({ self.contains(key) }, "Template ball created")
            }
            app.buttons["formation.edit.save"].tap()
            let save = app.alerts["保存模板"].buttons.matching(identifier: "formation.save.confirm").element(boundBy: 0)
            ready(save); save.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            ready(app.buttons["formation.start"]); app.buttons["formation.start"].tap()
            XCTAssertTrue(element("table.scene").waitForExistence(timeout: 45))
            // The arrangement editor is 2D-only. Exercise the actual 2D/3D practice host,
            // returning its existing template instances to the library before restoring them.
            try setMode("2D")
            for key in ["_12", "_13", "_14", "_15"] { try returnToLibrary(key) }
        }
        try setMode("3D")
    }
    private func returnToLibrary(_ key: String) throws {
        let ball = try XCTUnwrap(try balls().first { matches($0, key) })
        let p = try XCTUnwrap(ball["screen"] as? [Double])
        element("table.scene").coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: p[0], dy: p[1]))
            .press(forDuration: 0.2, thenDragTo: app.buttons["paletteBall_" + key]
                .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                withVelocity: 180, thenHoldForDuration: 0.4)
        wait({ !self.contains(key) }, "Ball returned to library")
    }
    private func setMode(_ mode: String) throws {
        let more = app.buttons[page + (page == "freeplay" ? ".moreMenu" : ".more")]
        ready(more); more.tap()
        let toggle = app.buttons[page + ".cameraMode"]; ready(toggle)
        if toggle.value as? String != mode { toggle.tap() }
        let close = page == "freeplay" ? app.buttons["关闭菜单"] : app.buttons[page + ".dismissMenu"]
        ready(close)
        close.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "main" }, "Main scene ready")
    }
    private func tapAdd(_ key: String, name: String) throws {
        XCTAssertFalse(contains(key))
        let ball = app.buttons["paletteBall_" + key]; ready(ball)
        ball.tap()
        // Capture even on the unfixed build, before the postcondition times out.
        try capture(name + "-tap")
        wait({ self.contains(key) }, "Tapping must add \(key) in \(name)")
    }
    private func dragAdd(_ key: String, name: String) throws {
        XCTAssertFalse(contains(key))
        let ball = app.buttons["paletteBall_" + key]; ready(ball)
        let table = element("table.scene")
        let current = try balls()
        // Use a real visible ball projection, not a guessed perspective table rectangle.
        // Formation's automatic target positions start by a corner pocket. Prefer the cue
        // in the table interior so a screen-space offset does not cross the far cushion.
        let anchors = current.filter { $0["key"] as? String == "cueBall" }
            + current.filter { $0["key"] as? String != "cueBall" }
        let anchor = try XCTUnwrap(anchors.first { row in
            guard let p = row["screen"] as? [Double] else { return false }
            return p[0] > 80 && p[0] < table.frame.width - 80 && p[1] > 70 && p[1] < table.frame.height - 100
        })
        let point = try XCTUnwrap(anchor["screen"] as? [Double])
        let diameter = try XCTUnwrap(anchor["diameter"] as? Double)
        let offsets: [(Double, Double)] = [(3, 0), (-3, 0), (0, 3), (0, -3)]
        var emptyPoint: CGPoint?
        for offset in offsets {
            let x = point[0] + offset.0 * diameter
            let y = point[1] + offset.1 * diameter
            guard x > 80, x < Double(table.frame.width) - 80,
                  y > 70, y < Double(table.frame.height) - 100 else { continue }
            var overlaps = false
            for row in current {
                guard let p = row["screen"] as? [Double], let d = row["diameter"] as? Double else {
                    overlaps = true; break
                }
                if hypot(x - p[0], y - p[1]) <= 1.6 * max(diameter, d) {
                    overlaps = true; break
                }
            }
            if !overlaps { emptyPoint = CGPoint(x: x, y: y); break }
        }
        let drop = try XCTUnwrap(emptyPoint,
            "Choose an empty visible spot: overlap-rejecting pages must keep their business constraint")
        let end = table.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: drop.x, dy: drop.y + 52))
        ball.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.2, thenDragTo: end, withVelocity: 180, thenHoldForDuration: 0.4)
        if !contains(key) { try capture(name + "-rejected-drop") }
        wait({ self.contains(key) }, "Dragging must add \(key) in \(name)")
        let result = try probe()
        let preview = try XCTUnwrap(result["palettePlacement"] as? [String: Any])
        XCTAssertTrue(matches(preview, key))
        let expected = try XCTUnwrap(preview["world"] as? [Double])
        let actualBall = try XCTUnwrap(try balls().first { matches($0, key) })
        let actual = try XCTUnwrap(actualBall["world"] as? [Double])
        for axis in 0..<3 { XCTAssertEqual(actual[axis], expected[axis], accuracy: 0.001, "Drop must match visible preview") }
        try capture(name + "-drag")
    }
    private func exercise(_ route: String) throws {
        try launch(route)
        if route == "shot" {
            try setMode("2D"); try returnToLibrary("_8"); try setMode("3D")
        }
        try capture("before-3D")
        try tapAdd("_12", name: "3D")
        try dragAdd("_13", name: "3D")
        if route == "shot" {
            // This legacy host permits two targets. Preserve that cap and free slots before testing the next mode.
            app.buttons["paletteBall__14"].tap()
            try capture("3D-full-cap")
            XCTAssertFalse(contains("_14"))
            try setMode("2D")
            try returnToLibrary("_12"); try returnToLibrary("_13")
            try setMode("3D")
        }
        let top = app.buttons["shotCamera.temporaryTopDown"]
        // This object-only page deliberately offers global/target observation, without a temporary view.
        if route == "pocketTolerance" {
            XCTAssertFalse(top.exists)
            try setMode("2D")
            try tapAdd("_14", name: "2D")
            try dragAdd("_15", name: "2D")
        } else {
            ready(top); top.tap()
            wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Temporary renderer visible")
            try tapAdd("_14", name: "temporary")
            try dragAdd("_15", name: "temporary")
        }
        let before = try balls()
        if route != "pocketTolerance" { top.tap() }
        wait({ (try? self.probe()["diagramSurface"] as? String) == "main" }, "Return to perspective")
        try setMode("2D")
        let after = try balls()
        for key in (route == "shot" ? ["_14", "_15"] : ["_12", "_13", "_14", "_15"]) {
            let original = try XCTUnwrap(before.first { matches($0, key) })
            let a = try XCTUnwrap(original["world"] as? [Double])
            let b = try XCTUnwrap(after.first { $0["key"] as? String == original["key"] as? String }?["world"] as? [Double])
            for axis in 0..<3 { XCTAssertEqual(a[axis], b[axis], accuracy: 0.0001) }
        }
        try capture("returned-2D")
    }
    private func moveV79BankTarget() throws {
        let target = try XCTUnwrap(try balls().first { matches($0, "_8") })
        let old = try XCTUnwrap(target["world"] as? [Double])
        let screen = try XCTUnwrap(target["screen"] as? [Double])
        XCTAssertEqual(target["draggable"] as? Bool, true)
        let table = element("table.scene")
        let bounds = try XCTUnwrap(probe()["displayedTable"] as? [Double])
        let tableCenterX = (bounds[0] + bounds[2]) / 2 - table.frame.minX
        // A real ball drag must cross the 52 pt finger-clearance gate.
        // Move toward the measured table centre, away from the nearest side.
        let dx: Double = screen[0] > tableCenterX ? -100 : 100
        let point = table.coordinate(withNormalizedOffset: .zero)
            .withOffset(.init(dx: screen[0], dy: screen[1]))
        point.press(forDuration: 0.2, thenDragTo: point.withOffset(.init(dx: dx, dy: 0)),
                    withVelocity: 180, thenHoldForDuration: 0.3)
        let moved = try XCTUnwrap(try balls().first { matches($0, "_8") }?["world"] as? [Double])
        try capture("v79-target-moved")
        XCTAssertGreaterThan(hypot(moved[0] - old[0], moved[2] - old[2]), 0.01)
    }

    func testV79BankTopDownEditReturnsThirdPerson() throws {
        try launch("bank", cameraAudit: true)
        let mode = app.buttons["solver.mode"]; ready(mode)
        if mode.value as? String != "自由" { mode.tap() }
        let first = app.buttons["shotCamera.firstPerson"]; ready(first); first.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson" }, "First person selected")
        try capture("v79-before-edit")
        let top = app.buttons["shotCamera.temporaryTopDown"]; ready(top); top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Temporary view")
        try moveV79BankTarget()
        top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "main" }, "Exit temporary view")
        // Diagnostics refresh on the native renderer's one-second cadence.
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "thirdPerson"
        }, object: nil)], timeout: 5)
        try capture("v79-after-edit")
        let state = try v79CameraState(in: app)
        try attachV79CameraState(state, name: "bank-after-edit-camera")
        XCTAssertEqual(state["playerView"] as? String, "thirdPerson")
        ready(first); first.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson" }, "Return to address before cancellation")
        ready(top); top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Temporary edit before background")
        try moveV79BankTarget()
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "main" }, "Background cancels the overlay")
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson" }, "Cancelled editing must not submit a third-person request")
        try capture("v79-background-cancelled-edit")
    }

    func testV79PlanThreeCompleteAndEditDecisionsReturnFirstShotThirdPerson() throws {
        try launch("planthree", cameraAudit: true)
        func pocket(_ index: Int) throws {
            let pockets = try XCTUnwrap(probe()["pockets"] as? [[String: Any]])
            let p = try XCTUnwrap(pockets.first { $0["index"] as? Int == index }?["screen"] as? [Double])
            element("table.scene").coordinate(withNormalizedOffset: .zero)
                .withOffset(.init(dx: p[0], dy: p[1])).tap()
        }
        let top = app.buttons["shotCamera.temporaryTopDown"]; ready(top); top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Plan editing")
        ready(app.buttons["paletteBall__1"]); app.buttons["paletteBall__1"].tap(); try pocket(1)
        app.buttons["paletteBall__2"].tap(); try pocket(3)
        app.buttons["paletteBall__3"].tap()
        XCTAssertTrue((app.buttons["paletteBall__1"].value as? String ?? "").hasPrefix("当前击打球"))
        XCTAssertTrue((app.buttons["paletteBall__2"].value as? String ?? "").hasPrefix("下一颗目标球"))
        XCTAssertTrue((app.buttons["paletteBall__3"].value as? String ?? "").hasPrefix("后续目标球"))
        try capture("v79-complete-plan-in-temporary-view")
        top.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "thirdPerson" }, "Complete plan frames first shot")
        let first = app.buttons["shotCamera.firstPerson"]; ready(first); first.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson" }, "Solved first shot address")
        try capture("v79-first-shot-address")
        top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Edit later pocket")
        app.buttons["paletteBall__2"].tap(); try pocket(4)
        top.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "thirdPerson" }, "Later pocket edit returns to first shot")
        try capture("v79-plan-after-second-pocket-edit")
        XCTAssertTrue((app.buttons["paletteBall__1"].value as? String ?? "").hasPrefix("当前击打球"))
        try attachV79CameraState(v79CameraState(in: app), name: "planthree-after-edit-camera")
    }

    func testComposer() throws { try exercise("composer") }
    func testShotSimulation() throws { try exercise("shot") }
    func testAngleDynamic() throws { try exercise("angleDynamic") }
    func testSeparationAtlas() throws { try exercise("separation") }
    func testCushionAtlas() throws { try exercise("cushion") }
    func testPocketTolerance() throws { try exercise("pocketTolerance") }
    func testSilu() throws { try exercise("silu") }
    func testPlanThree() throws { try exercise("planthree") }
    func testBank() throws { try exercise("bank") }
    func testDiamond() throws { try exercise("diamond") }
    func testFormation() throws { try exercise("formation") }
}

/// v7 W4：球库拖球放置 / 拖回删球 / pulse 取证。
/// 截图写入 `build/w4-screenshots/`（禁止覆盖 `docs/ui-polish/` 与 DrillThumbnails）。
final class W4_BallPaletteUITests: XCTestCase {

    private var shotDir: URL {
        URL(fileURLWithPath: "/Users/song/projects/13.billiard_trainer/build/w4-screenshots")
    }

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(at: shotDir, withIntermediateDirectories: true)
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = app.screenshot()
        try? shot.pngRepresentation.write(to: shotDir.appendingPathComponent("\(name).png"))
        let att = XCTAttachment(screenshot: shot)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
    }

    private func paletteBall(_ app: XCUIApplication, _ key: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@", "paletteBall_\(key)")).firstMatch
    }

    private func openCard(app: XCUIApplication, homeTab: String, title: String) -> Bool {
        app.switchTab(.angle)
        sleep(1)
        let seg = app.buttons["angleHomeTab_\(homeTab)"]
        guard seg.waitForExistence(timeout: 4) else { return false }
        seg.tap(); usleep(600_000)
        let card = app.buttons[title]
        guard card.waitForExistence(timeout: 4) else { return false }
        card.tap()
        sleep(3)
        return true
    }

    /// Composer：拖 9 号上桌 → 截图 → 点库内 9 号 pulse → 再拖回球库删球。
    func testV63ComposerPlacementSurvivesObservation() {
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore"])
        XCTAssertTrue(openCard(app: app, homeTab: "走位", title: "自由走位"))
        let ball9 = paletteBall(app, "_9")
        XCTAssertTrue(ball9.waitForExistence(timeout: 8))
        // Keep the placed ball clear of the default 1-ball. The previous point
        // overlapped its pickup area after collision-safe placement adjusted 9.
        // Verify ball identity in the placed/returned/removed attachments.
        let destination = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.30))
        ball9.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.35, thenDragTo: destination)
        sleep(1)
        snap(app, "v63-composer-9-placed")
        destination.tap()
        snap(app, "v63-composer-9-selected")
        let camera = app.buttons["composer.cameraMode"]
        XCTAssertTrue(camera.waitForExistence(timeout: 5))
        camera.tap()
        XCTAssertEqual(camera.value as? String, "3D")
        sleep(1)
        snap(app, "v63-composer-9-observed")
        camera.tap()
        XCTAssertEqual(camera.value as? String, "2D")
        sleep(1)
        snap(app, "v63-composer-9-returned")
        destination.press(forDuration: 0.35,
                          thenDragTo: ball9.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                          withVelocity: .default, thenHoldForDuration: 0.2)
        XCTAssertTrue(app.staticTexts["已移回球库"].waitForExistence(timeout: 2),
                      "拖回操作必须触发移除；仍需核对截图中的球号，不能只凭导航通过")
        sleep(1)
        snap(app, "v63-composer-9-removed")
        camera.tap()
        XCTAssertEqual(camera.value as? String, "3D")
        app.buttons["composer.more"].tap()
        app.buttons["清空桌面"].tap()
        sleep(1)
        snap(app, "v63-composer-cleared-3d")
        XCTAssertFalse(app.buttons["击球"].isEnabled)
        XCTAssertTrue(app.staticTexts["—°"].exists, "空桌不能显示上一杆角度")
        camera.tap()
        XCTAssertEqual(camera.value as? String, "2D")
        snap(app, "v63-composer-cleared-2d")
        app.buttons["composer.more"].tap()
        app.buttons["清空并重来"].tap()
        let dismissPopover = app.otherElements["PopoverDismissRegion"]
        if dismissPopover.waitForExistence(timeout: 1) {
            dismissPopover.tap()
        } else {
            XCTAssertTrue(app.buttons["取消"].waitForExistence(timeout: 3))
            app.buttons["取消"].tap()
        }
        XCTAssertFalse(app.buttons["击球"].isEnabled)
        snap(app, "v63-composer-reset-cancelled")
        app.buttons["composer.more"].tap()
        app.buttons["清空并重来"].tap()
        let confirmReset = app.buttons["清空并重来"]
        XCTAssertTrue(confirmReset.waitForExistence(timeout: 3))
        confirmReset.tap()
        sleep(1)
        snap(app, "v63-composer-reset-default")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["自由走位"].waitForExistence(timeout: 5))
    }

    func testW4ComposerDragPlacePulseRemove() {
        let app = XCUIApplication.launchClean()
        guard openCard(app: app, homeTab: "走位", title: "自由走位") else {
            XCTFail("未能进入自由走位"); return
        }
        snap(app, "w4-composer-01-initial")

        let ball9 = paletteBall(app, "_9")
        XCTAssertTrue(ball9.waitForExistence(timeout: 8), "球库应有 9 号")
        let table = app.windows.firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.42))
        ball9.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.35, thenDragTo: table)
        sleep(2)
        snap(app, "w4-composer-02-after-place")

        // pulse：再点库内已上桌的 9 号
        if ball9.exists {
            ball9.tap()
            usleep(500_000)
            snap(app, "w4-composer-03-after-pulse")
        }

        // 拖回删球：从台面中部拖向底部球库带
        let fromTable = app.windows.firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.42))
        let toPalette = app.windows.firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.92))
        fromTable.press(forDuration: 0.35, thenDragTo: toPalette)
        sleep(2)
        snap(app, "w4-composer-04-after-drag-back")
    }

    /// Snooker：拖球放置 + pulse。

    /// Extraction：经 `-extract.confirmDemo` 直进确认步，拖球放置 + pulse + 拖回删球取证。
    func testW4ExtractionPaletteInteraction() {
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-extract.confirmDemo"])
        guard openCard(app: app, homeTab: "走位", title: "拍照建球形") else {
            XCTFail("未能进入拍照建球形"); return
        }
        snap(app, "w4-extraction-01-entry")

        let ball1 = paletteBall(app, "_1")
        XCTAssertTrue(ball1.waitForExistence(timeout: 8), "确认步应有交互球库（-extract.confirmDemo）")
        let table = app.windows.firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.40))
        ball1.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.35, thenDragTo: table)
        sleep(2)
        snap(app, "w4-extraction-02-after-place")
        if ball1.exists {
            ball1.tap()
            usleep(500_000)
            snap(app, "w4-extraction-03-after-pulse")
        }
        // 拖回删球：台面中部 → 底部球库带
        let fromTable = app.windows.firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.40))
        let toPalette = app.windows.firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.93))
        fromTable.press(forDuration: 0.35, thenDragTo: toPalette)
        sleep(2)
        snap(app, "w4-extraction-04-after-drag-back")
    }
}

extension PaletteCameraModesUITests {
    /// Real navigation and drag-to-palette: no direct scene mutation or fixture-only exit.
    private func cueObservationFlow(title: String, identifier: String, remembersBoard: Bool) throws {
        app?.terminate(); page = identifier
        XCUIDevice.shared.orientation = .landscapeLeft
        app = .launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-3dDrag.probe", "-freeLayout.ephemeral"],
                           environment: ["BOARD_MEMORY_TEST_DOMAIN": "cue-observation-" + UUID().uuidString])
        app.switchTab(.angle)
        let search = app.textFields["librarySearchField"]
        ready(search); search.tap(); search.typeText(title)
        let card = app.buttons[title]
        ready(card); card.tap()
        XCTAssertTrue(element("table.scene").waitForExistence(timeout: 45))
        try setMode("3D")
        try waitForCueFrame()
        try capture("cue-entry")
        let top = app.buttons["shotCamera.temporaryTopDown"]
        ready(top); top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Editable top-down")
        let targets = try balls().compactMap { $0["key"] as? String }.filter { $0 != "cueBall" }
        XCTAssertFalse(targets.isEmpty, "Start with real targets before removing the last one")
        for key in targets { try returnToLibrary(key) }
        XCTAssertEqual(try balls().count, 1)
        top.tap()
        try waitForCueFrame()
        try capture("cue-last-target-removed")
        ready(app.buttons["shotCamera.thirdPerson"])
        XCTAssertFalse(app.buttons["shotCamera.firstPerson"].isEnabled, "Observation must not enable an unavailable shot")
        let position = try cueWorld()
        let before = try XCTUnwrap(probe()["camera"] as? [Double])
        let scene = element("table.scene")
        scene.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.40))
            .press(forDuration: 0.1, thenDragTo: scene.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.40)),
                   withVelocity: 150, thenHoldForDuration: 0.3)
        wait({ (try? self.probe()["camera"] as? [Double]) != before }, "Cue-only horizontal observation responds")
        XCTAssertEqual(try cueWorld(), position, "Observation cannot move the cue")
        try waitForCueFrame()
        try capture("cue-only-side-observation")
        app.buttons["shotCamera.thirdPerson"].tap()
        try waitForCueFrame()
        if identifier == "angleDynamic" {
            let level = try XCTUnwrap(probe()["camera"] as? [Double])
            scene.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.35))
                .press(forDuration: 0.1, thenDragTo: scene.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.50)),
                       withVelocity: 100, thenHoldForDuration: 0.3)
            wait({ (try? self.probe()["camera"] as? [Double]) != level }, "Cue-only vertical observation responds")
            XCTAssertEqual(try cueWorld(), position)
            try capture("cue-only-raised-observation")
            app.buttons["shotCamera.thirdPerson"].tap(); try waitForCueFrame()
            let distant = try XCTUnwrap(probe()["camera"] as? [Double])
            scene.pinch(withScale: 1.2, velocity: 0.6)
            wait({ (try? self.probe()["camera"] as? [Double]) != distant }, "Cue-only pinch responds")
            XCTAssertEqual(try cueWorld(), position)
            try capture("cue-only-pinched-observation")
            app.buttons["shotCamera.thirdPerson"].tap(); try waitForCueFrame()
        }
        try capture("cue-third-person-reset")
        // An unedited temporary view returns to the same perspective camera.
        top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Temporary view opened again")
        top.tap(); try waitForCueFrame()
        ready(app.buttons[page + ".back"]); app.buttons[page + ".back"].tap()
        ready(card); card.tap()
        XCTAssertTrue(element("table.scene").waitForExistence(timeout: 45))
        try waitForCueFrame()
        XCTAssertEqual(try balls().count, remembersBoard ? 1 : 2, "Retain each page's existing board-memory contract")
        try capture("cue-navigation-reentry")
        app.terminate(); app.launch()
        app.switchTab(.angle)
        ready(search); search.tap(); search.typeText(title)
        ready(card); card.tap()
        XCTAssertTrue(element("table.scene").waitForExistence(timeout: 45))
        try waitForCueFrame()
        XCTAssertEqual(try balls().count, remembersBoard ? 1 : 2)
        try capture("cue-cold-reentry")
    }

    private func cueWorld() throws -> [Double] {
        let cue = try XCTUnwrap(try balls().first { $0["key"] as? String == "cueBall" })
        return try XCTUnwrap(cue["world"] as? [Double])
    }
    private func waitForCueFrame() throws {
        wait({
            guard let state = try? self.probe(), state["cameraMode"] as? String == "3D",
                  state["diagramSurface"] as? String == "main",
                  let balls = state["balls"] as? [[String: Any]],
                  let cue = balls.first(where: { $0["key"] as? String == "cueBall" }),
                  let point = cue["screen"] as? [Double],
                  let viewport = state["displayedViewport"] as? [Double], viewport[2] > 0, viewport[3] > 0 else { return false }
            return abs(point[0] / viewport[2] - 0.5) < 0.012 && abs(point[1] / viewport[3] - 0.67) < 0.012
        }, "Default third person must frame the cue at (50%, 67%)")
    }

    func testCueObservationPlanThree() throws { try cueObservationFlow(title: "打一走二想三", identifier: "planthree", remembersBoard: true) }
    func testCueObservationSilu() throws { try cueObservationFlow(title: "走位求解", identifier: "silu", remembersBoard: true) }
    func testCueObservationAngleDynamic() throws { try cueObservationFlow(title: "角度与瞄准", identifier: "angleDynamic", remembersBoard: true) }
    func testCueObservationSeparationAtlas() throws { try cueObservationFlow(title: "分离角图谱", identifier: "separationAngleAtlas", remembersBoard: false) }
    func testCueObservationCushionAtlas() throws { try cueObservationFlow(title: "加塞吃库图谱", identifier: "cushionEnglishAtlas", remembersBoard: false) }
}

// Read-only native diagnostics. All user actions remain real buttons and gestures.
extension XCTestCase {
    func v79CameraState(in app: XCUIApplication) throws -> [String: Any] {
        let item = app.descendants(matching: .any).matching(identifier: "v63.cameraDiagnostics").firstMatch
        let raw = try XCTUnwrap(item.value as? String)
        let suffix = try XCTUnwrap(raw.components(separatedBy: " v67Baseline=").last)
        let token = try XCTUnwrap(suffix.split(separator: " ").first)
        let data = try XCTUnwrap(Data(base64Encoded: String(token)))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
    func verifyV79PadRotationAndWindow(in app: XCUIApplication, page: String) throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return }
        defer { XCUIDevice.shared.orientation = .portrait }
        app.maximizeTrainingTestWindow()
        func capture(_ name: String) throws {
            let third = app.buttons["shotCamera.thirdPerson"]
            XCTAssertTrue(third.isHittable)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(third.frame))
            let actual = try v79CameraState(in: app)
            XCTAssertEqual(actual["playerView"] as? String, "thirdPerson")
            let p01 = try XCTUnwrap(actual["p01"] as? [String: Any])
            let state = try XCTUnwrap(p01["state"] as? [String: Any])
            XCTAssertEqual(state["view"] as? String, "thirdPerson")
            try attachV79CameraState(actual, name: "v79-pad-" + page + "-" + name + "-camera")
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "v79-pad-" + page + "-" + name; attachment.lifetime = .keepAlways; add(attachment)
        }
        for (orientation, name) in [(UIDeviceOrientation.portrait,"portrait"),(.landscapeLeft,"landscape"),(.portrait,"portrait-return")] {
            XCUIDevice.shared.orientation = orientation
            let portrait = orientation == .portrait
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
                let frame = app.windows.firstMatch.frame
                return portrait ? frame.height > frame.width : frame.width > frame.height
            }, object: nil)], timeout: 15), .completed)
            try capture(name)
        }
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            let f = app.windows.firstMatch.frame; return f.width > f.height
        }, object: nil)], timeout: 15), .completed)
        let window = app.windows.firstMatch, original = window.frame
        let scene = app.descendants(matching: .any).matching(identifier: "table.scene").firstMatch
        let originalStage = scene.frame
        let before = try v79CameraState(in: app)
        let beforeP01 = try XCTUnwrap(before["p01"] as? [String: Any])
        let beforeShot = try XCTUnwrap(beforeP01["shot"] as? [String: Any])
        try capture("window-full")
        defer { app.maximizeTrainingTestWindow() }
        window.coordinate(withNormalizedOffset: .init(dx: 0.985, dy: 0.99)).press(forDuration: 1,
            thenDragTo: window.coordinate(withNormalizedOffset: .init(dx: 0.70, dy: 0.78)),
            withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            window.frame.width < original.width - 80 && scene.frame.width < originalStage.width - 30
        }, object: nil)], timeout: 15), .completed, "Actual OS window and table viewport must resize")
        let small = window.frame
        try capture("window-small")
        app.maximizeTrainingTestWindow()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            abs(window.frame.width - original.width) < 1 && abs(window.frame.height - original.height) < 1
        }, object: nil)], timeout: 15), .completed)
        try capture("window-restored")
        let afterP01 = try XCTUnwrap(v79CameraState(in: app)["p01"] as? [String: Any])
        let afterShot = try XCTUnwrap(afterP01["shot"] as? [String: Any])
        XCTAssertEqual(beforeShot["cue"] as? [Double], afterShot["cue"] as? [Double])
        XCTAssertEqual(beforeShot["aim"] as? [Double], afterShot["aim"] as? [Double])
        try attachV79CameraState(["originalWindow": NSCoder.string(for: original),
            "smallWindow": NSCoder.string(for: small), "restoredWindow": NSCoder.string(for: window.frame),
            "originalStage": NSCoder.string(for: originalStage), "restoredStage": NSCoder.string(for: scene.frame)],
            name: "v79-pad-" + page + "-actual-window-cycle")
    }
    func attachV79CameraState(_ state: [String: Any], name: String) throws {
        let data = try JSONSerialization.data(withJSONObject: state, options: [.sortedKeys, .prettyPrinted])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}

extension XCTestCase {

    func v79VerifyOrdinaryShot(in app: XCUIApplication, page: String,
                              strike: () -> Void, settled: () -> Void) throws {
        let first = app.buttons["shotCamera.firstPerson"]
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: first)],
            timeout: 20), .completed)
        first.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? self.v79CameraState(in: app)["playerView"] as? String) == "firstPerson"
        }, object: nil)], timeout: 10), .completed)
        try attachV79CameraState(v79CameraState(in: app), name: page + "-v79-before-camera")
        let before = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        before.name = page + "-v79-before-shot"; before.lifetime = .keepAlways; add(before)
        strike(); settled()
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? self.v79CameraState(in: app)["playerView"] as? String) == "thirdPerson"
        }, object: nil)], timeout: 5)
        let after = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        after.name = page + "-v79-after-shot"; after.lifetime = .keepAlways; add(after)
        let state = try v79CameraState(in: app)
        try attachV79CameraState(state, name: page + "-v79-after-camera")
        XCTAssertEqual(state["policy"] as? String, "p01Replayable")
        XCTAssertEqual(state["playerView"] as? String, "thirdPerson")
    }
}


extension PaletteCameraModesUITests {
    private func openV79Tool(_ title: String, page identifier: String, extra: [String] = []) throws {
        app?.terminate(); page = identifier
        XCUIDevice.shared.orientation = .landscapeLeft
        app = .launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-3dDrag.probe",
            "-freeLayout.ephemeral", "-v63.cameraDiagnostics", "-v67.cameraBaseline"] + extra,
            environment: ["BOARD_MEMORY_TEST_DOMAIN": "v79-tool-" + UUID().uuidString])
        app.switchTab(.angle)
        let search = app.textFields["librarySearchField"]
        ready(search); search.tap(); search.typeText(title)
        ready(app.buttons[title]); app.buttons[title].tap()
        XCTAssertTrue(element("table.scene").waitForExistence(timeout: 45))
        try setMode("3D")
    }

    private func toolShot(undo: String, suffix: String = "") throws {
        let strike = app.buttons[page + ".strike"]
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            strike.exists && strike.isEnabled && strike.isHittable
        }, object: nil)], timeout: 90), .completed, "Real tool solution ready")
        try v79VerifyOrdinaryShot(in: app, page: page + suffix, strike: { strike.tap() }, settled: {
            let control = self.app.buttons[undo]
            self.wait({ control.exists && control.isEnabled }, "Actual playback and settlement finished")
        })
    }

    private func bankKickShot(title: String, identifier: String, free: Bool) throws {
        try openV79Tool(title, page: identifier)
        let mode = app.buttons["solver.mode"]; ready(mode)
        if (mode.value as? String == "自由") != free { mode.tap() }
        try toolShot(undo: "solver.undo", suffix: free ? "-free" : "-solve")
    }
    func testV79BankSolveFormalShot() throws { try bankKickShot(title: "翻袋", identifier: "bankshot", free: false) }
    func testV79BankFreeFormalShot() throws { try bankKickShot(title: "翻袋", identifier: "bankshot", free: true) }
    func testV79DiamondSolveFormalShot() throws { try bankKickShot(title: "颗星解球", identifier: "reflection", free: false) }
    func testV79DiamondFreeFormalShot() throws { try bankKickShot(title: "颗星解球", identifier: "reflection", free: true) }

    func testV79PlanThreeFormalShot() throws {
        try openV79Tool("打一走二想三", page: "planthree", extra: ["-planThree.threeBall"])
        try toolShot(undo: "planthree.undo")
    }

    private func drawV79SiluRegion() throws {
        let top = app.buttons["shotCamera.temporaryTopDown"]; ready(top); top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Editable temporary table")
        ready(app.buttons["silu.tool"]); app.buttons["silu.tool"].tap()
        ready(app.buttons["silu.tool.region"]); app.buttons["silu.tool.region"].tap()
        let table = element("table.scene")
        let bounds = try XCTUnwrap(probe()["displayedCloth"] as? [Double])
        let origin = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        // Actual playable cloth bounds, excluding the surrounding wooden frame.
        let start = origin.withOffset(.init(dx: bounds[0] + (bounds[2] - bounds[0]) * 0.08,
                                           dy: bounds[1] + (bounds[3] - bounds[1]) * 0.08))
        let end = origin.withOffset(.init(dx: bounds[0] + (bounds[2] - bounds[0]) * 0.92,
                                         dy: bounds[1] + (bounds[3] - bounds[1]) * 0.92))
        try capture("v79-before-constraint-drag")
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: 250, thenHoldForDuration: 0.3)
        try capture("v79-after-constraint-drag")
        let state = element("silu.layoutState")
        let diagnostic = XCTAttachment(string: state.value as? String ?? "Missing layout state")
        diagnostic.name = "v79-silu-constraint-input"; diagnostic.lifetime = .keepAlways; add(diagnostic)
        wait({ (state.value as? String)?.contains("constraint=true") == true
            && (state.value as? String)?.contains("drawing=false") == true }, "Real constraint drag committed")
        XCTAssertTrue(table.exists)
        ready(top); top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "main" }, "Constraint committed by closing temporary view")
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "thirdPerson" }, "Valid constraint returns to third person")
        try capture("v79-constraint-committed")
    }

    func testV79SiluFormalShotAndConstraintCommit() throws {
        try openV79Tool("走位求解", page: "silu", extra: ["-v79.siluCameraBoard"])
        try drawV79SiluRegion()
        try toolShot(undo: "silu.undo")
    }

    func testV79DiamondFormalTemporaryEditAndNoOp() throws {
        try openV79Tool("颗星解球", page: "reflection")
        let mode = app.buttons["solver.mode"]; ready(mode)
        if mode.value as? String != "自由" { mode.tap() }
        let first = app.buttons["shotCamera.firstPerson"]; ready(first); first.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson" }, "First-person entry")
        try capture("v79-before-edit")
        let top = app.buttons["shotCamera.temporaryTopDown"]; ready(top); top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Temporary view")
        try moveV79BankTarget()
        top.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "thirdPerson" }, "Edited kick board reframed")
        try capture("v79-after-edit")
        ready(first); first.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson" }, "Address before pure viewing")
        ready(top); top.tap()
        wait({ (try? self.probe()["diagramSurface"] as? String) == "temporaryTopDown" }, "Pure view")
        top.tap()
        wait({ (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson" }, "Unedited view restores original person")
        try capture("v79-pure-view-restored")
    }
}


extension PaletteCameraModesUITests {
    func testW14C01() throws {
        try openV79Tool("翻袋", page: "bankshot")
        try verifyW14Observation(app, "C01")
    }
    func testW14C02() throws {
        try openV79Tool("颗星解球", page: "reflection")
        try verifyW14Observation(app, "C02")
    }
    func testW14C03() throws {
        try openV79Tool("走位求解", page: "silu", extra: ["-v79.siluCameraBoard"])
        try verifyW14Observation(app, "C03", locked: true)
        try drawV79SiluRegion()
        let strike = app.buttons["silu.strike"]
        wait({ strike.isEnabled && strike.isHittable }, "Solution ready")
        let scene = element("table.scene")
        strike.tap()
        let target = scene.coordinate(withNormalizedOffset: CGVector(dx: 0.39, dy: 0.63))
        for _ in 0..<3 {
            target.tap()
            if try probe()["cloth"] != nil { break }
        }
        try capture("C03-rolling")
        XCTAssertNotNil(try probe()["clothTap"], "A tap while simulating must reach cloth")
        let undo = app.buttons["silu.undo"]
        wait({ undo.exists && undo.isEnabled }, "Settlement")
        try capture("C03-settled")
    }
    func testW14C04() throws {
        try openV79Tool("打一走二想三", page: "planthree", extra: ["-planThree.threeBall"])
        try verifyW14Observation(app, "C04")
    }
    func testW14E03() throws {
        try openV79Tool("角度与瞄准", page: "angleDynamic")
        try verifyW14Observation(app, "E03")
    }
    func testW14E04() throws {
        try openV79Tool("进球容错角", page: "pocketTolerance")
        try verifyW14Observation(app, "E04")
    }
    func testW14E05() throws {
        try openV79Tool("分离角图谱", page: "separationAngleAtlas")
        try verifyW14Observation(app, "E05")
    }
    func testW14E06() throws {
        try openV79Tool("加塞吃库图谱", page: "cushionEnglishAtlas")
        try verifyW14Observation(app, "E06")
    }
}
