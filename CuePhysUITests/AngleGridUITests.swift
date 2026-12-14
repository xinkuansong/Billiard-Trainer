import XCTest

/// Real controls and native gestures only. Diagnostics are read-only evidence.
final class AngleGridUITests: XCTestCase {
    private var app: XCUIApplication!
    private let domain = UUID().uuidString
    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate(); XCUIDevice.shared.orientation = .portrait }
    private func item(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private var sceneElement: XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier IN %@",
            ["table.scene", "angleTraining.scene"])).firstMatch
    }
    private func wait(_ description: String, _ condition: @escaping () -> Bool) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: 30), .completed, description)
    }
    private func tap(_ id: String) {
        let e = app.buttons[id]
        wait(id) { e.exists && e.isEnabled && e.isHittable }; e.tap()
    }
    private func launch(route: String? = "angleDynamic", dark: Bool = false, extra: [String] = []) {
        app?.terminate()
        XCUIDevice.shared.orientation = route == nil ? .portrait : .landscapeLeft
        var args = ["-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral", "-dailyLayout.probe", "-3dDrag.probe",
                    dark ? "-v54.forceDark" : "-v54.forceLight"] + extra
        #if !targetEnvironment(simulator)
        // The real-device drag regression uses an offline identity and the in-memory
        // store above; board and table preference domains are already task-local.
        args.append("-v53.authenticatedProfileFixture")
        #endif
        if let route { args.append("-dailyInteraction.sharedPage=" + route) }
        app = XCUIApplication.launchClean(extraArgs: args,
            environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
        app.maximizeTrainingTestWindow()
    }
    private func enterFromHome() {
        app.switchTab(.angle); tap("angleHomeTab_准度")
        let card = app.buttons["角度与瞄准"]
        for _ in 0..<6 where !card.isHittable { app.swipeUp() }
        tap("角度与瞄准")
        wait("native angle page") { self.app.buttons["angleDynamic.more"].exists }
        XCUIDevice.shared.orientation = .landscapeLeft
    }
    private func row(_ id: String) -> XCUIElement {
        let e = app.buttons[id], scroll = app.scrollViews["dailyClearance.menuScroll"]
        for _ in 0..<20 {
            if e.exists && e.isHittable && scroll.frame.insetBy(dx: -1, dy: -1).contains(e.frame) {
                wait("enabled " + id) { e.isEnabled }; return e
            }
            let down = e.exists && e.frame.minY < scroll.frame.minY
            let gap = down ? scroll.frame.minY - e.frame.minY + 6 : e.frame.maxY - scroll.frame.maxY + 6
            let d = min(scroll.frame.height * 0.4, max(12, gap))
            let start = scroll.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: down ? 0.3 : 0.7))
            start.press(forDuration: 0.15, thenDragTo: start.withOffset(.init(dx: 0, dy: down ? d : -d)), withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        capture("unreachable-" + id); XCTFail("Unreachable menu row: " + id); return e
    }
    private var gridState: String { item("angleDynamic.gridState").value as? String ?? "" }
    private var layoutState: String { item("angleDynamic.layoutState").value as? String ?? "" }
    private func closeMenu(_ prefix: String = "angleDynamic") {
        let backdrop = app.buttons[prefix + ".dismissMenu"]
        if backdrop.exists {
            backdrop.coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
        } else if prefix == "freeplay" {
            let dailyBackdrop = app.buttons["关闭菜单"].firstMatch
            wait("daily menu backdrop") { dailyBackdrop.exists && dailyBackdrop.isHittable }
            dailyBackdrop.coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
        } else {
            let close = app.buttons["dailyClearance.menuClose"]
            wait("close " + prefix + " menu") { close.exists && close.isHittable }
            close.tap()
        }
    }
    private func assertState(_ density: Int, _ snap: Bool, _ show: Bool) {
        wait("grid state \(density)/\(snap)/\(show)") {
            let s = self.gridState
            let rendered = (try? self.probe()["referenceGrid"] as? [String: Any]) ?? [:]
            return s.contains("density=\(density)") && s.contains("snap=\(snap)")
                && rendered["visible"] as? Bool == show && rendered["density"] as? Int == density
                && rendered["candidate"] as? Bool == false && s.contains("busy=false") && (!snap || s.contains("offGrid=0"))
                && (!show || rendered["lines"] as? Int == (density == 8 ? 10 : 22))
        }
    }
    private func configure(_ density: Int, snap: Bool, show: Bool) {
        tap("angleDynamic.more")
        let precision = row("angleDynamic.gridDensity")
        XCTAssertTrue(precision.label.contains("网格精度"))
        if precision.value as? String != (density == 8 ? "4×8" : "8×16") { precision.tap() }
        XCTAssertEqual(precision.value as? String, density == 8 ? "4×8" : "8×16")
        for (id, label, value) in [("angleDynamic.gridSnap", "网格吸附", snap), ("menu.tableGrid", "显示网格", show)] {
            let e = row(id); XCTAssertTrue(e.label.contains(label))
            if e.value as? String != (value ? "已选" : "未选") { e.tap() }
            XCTAssertEqual(e.value as? String, value ? "已选" : "未选")
            XCTAssertTrue(app.buttons["angleDynamic.dismissMenu"].exists, "Setting must keep menu open")
        }
        capture("menu-\(density)-\(snap)-\(show)")
        closeMenu(); assertState(density, snap, show)
    }
    private func mode(_ value: String) {
        tap("angleDynamic.more"); let e = row("angleDynamic.cameraMode")
        if e.value as? String != value { e.tap() }
        XCTAssertEqual(e.value as? String, value); closeMenu()
        wait("camera " + value) { (try? self.probe()["cameraMode"] as? String) == value }
    }
    private func probe() throws -> [String: Any] {
        let raw = try XCTUnwrap(sceneElement.value as? String)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
    }
    private func balls() throws -> [[String: Any]] { try XCTUnwrap(probe()["balls"] as? [[String: Any]]) }
    private func ball(_ key: String) throws -> [String: Any] { try XCTUnwrap(try balls().first { $0["key"] as? String == key }) }
    private func world(_ key: String) throws -> [Double] { try XCTUnwrap(ball(key)["world"] as? [Double]) }
    private func positions() throws -> [String: [Double]] {
        try Dictionary(uniqueKeysWithValues: balls().map { (try XCTUnwrap($0["key"] as? String), try XCTUnwrap($0["world"] as? [Double])) })
    }
    private func assertPositions(_ expected: [String: [Double]]) throws {
        let actual = try positions(); XCTAssertEqual(Set(actual.keys), Set(expected.keys))
        for (key, p) in expected { for i in 0..<3 { XCTAssertEqual(try XCTUnwrap(actual[key])[i], p[i], accuracy: 0.000002) } }
    }
    private func assertNodes(_ density: Int) throws {
        let step = 2.54 / Double(density), radius = 0.028575
        let ps = try positions()
        for (_, p) in ps {
            let x = abs(abs(p[0]) - (1.27 - radius)) < 0.000002 || abs((p[0] + 1.27) / step - ((p[0] + 1.27) / step).rounded()) < 0.00002
            let z = abs(abs(p[2]) - (0.635 - radius)) < 0.000002 || abs((p[2] + 0.635) / step - ((p[2] + 0.635) / step).rounded()) < 0.00002
            XCTAssertTrue(x && z, "Off grid: \(p)")
        }
        let values = Array(ps.values)
        for i in values.indices { for j in values.indices where j > i {
            XCTAssertGreaterThanOrEqual(hypot(values[i][0] - values[j][0], values[i][2] - values[j][2]), radius * 2 * 1.02 - 0.000002)
        } }
    }
    private func coordinate(_ p: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: p.x, dy: p.y))
    }
    private func screen(_ key: String) throws -> CGPoint {
        let p = try XCTUnwrap(ball(key)["screen"] as? [Double]), f = sceneElement.frame
        return .init(x: f.minX + p[0], y: f.minY + p[1])
    }
    private func worldScreen(_ x: Double, _ z: Double) throws -> CGPoint {
        let corners = try XCTUnwrap(probe()["playfieldCorners"] as? [[Double]])
        let u = (x + 1.27) / 2.54, v = (z + 0.635) / 1.27, f = sceneElement.frame
        return .init(x: f.minX + corners[0][0] + u * (corners[1][0] - corners[0][0]) + v * (corners[2][0] - corners[0][0]),
                     y: f.minY + corners[0][1] + u * (corners[1][1] - corners[0][1]) + v * (corners[2][1] - corners[0][1]))
    }
    private func drag(_ key: String, to target: CGPoint, velocity: Double = 250, clearance: Bool = true) throws {
        let start = try screen(key), length = hypot(target.x - start.x, target.y - start.y)
        XCTAssertGreaterThan(length, 1)
        let extra = clearance ? 52.0 : 0
        let end = CGPoint(x: target.x + extra * (target.x - start.x) / length, y: target.y + extra * (target.y - start.y) / length)
        let f = app.frame.insetBy(dx: 3, dy: 3)
        XCTAssertTrue(f.contains(end), "Gesture must fit on screen with the existing 52pt finger clearance: \(end)")
        let safe = CGPoint(x: max(f.minX, min(f.maxX, end.x)), y: max(f.minY, min(f.maxY, end.y)))
        coordinate(start).press(forDuration: 0.15, thenDragTo: coordinate(safe), withVelocity: XCUIGestureVelocity(rawValue: velocity), thenHoldForDuration: 0.7)
        wait("candidate cleared after release") { self.gridState.contains("candidate=false") }
    }
    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = "angle-grid-" + name; shot.lifetime = .keepAlways; add(shot)
        let configuration = item("angleDynamic.gridState").exists ? gridState : "Shared consumer: no angle-grid configuration"
        let layout = item("angleDynamic.layoutState").exists ? layoutState : "Shared consumer: own layout state"
        let state = XCTAttachment(string: configuration + "\n" + layout + "\n" + (sceneElement.value as? String ?? "") + "\n" + app.debugDescription)
        state.name = "angle-grid-" + name + "-state"; state.lifetime = .keepAlways; add(state)
    }

    func testStandardMatrixAndPersistence() throws {
        launch(route: nil); enterFromHome(); mode("2D")
        XCTAssertTrue(gridState.contains("density=8 snap=false"))
        let free = try positions()
        configure(16, snap: false, show: true); try assertPositions(free)
        configure(8, snap: false, show: false); try assertPositions(free)
        for density in [8, 16] { for snap in [false, true] { for show in [false, true] {
            configure(density, snap: snap, show: show)
            if snap { try assertNodes(density) }
            capture("matrix-\(density)-\(snap)-\(show)")
        } } }
        configure(8, snap: true, show: true)
        let coarse = try positions()
        configure(16, snap: true, show: true); try assertPositions(coarse)
        let pockets = try XCTUnwrap(probe()["pockets"] as? [[String: Any]])
        let p = try XCTUnwrap(pockets.first { $0["index"] as? Int == 4 }?["screen"] as? [Double])
        let frame = sceneElement.frame
        coordinate(.init(x: frame.minX + p[0], y: frame.minY + p[1])).tap()
        wait("manual pocket") { self.layoutState.contains("pocket=4") }
        configure(16, snap: true, show: false)
        let target = try world("_8")
        try drag("cueBall", to: worldScreen(0.47625, 0.15875), velocity: 700)
        XCTAssertEqual(try world("_8"), target); try assertNodes(16)
        XCTAssertTrue(layoutState.contains("pocket=4")); capture("hidden-snapped")
        let remembered = try positions()
        XCUIDevice.shared.press(.home); app.activate(); try assertPositions(remembered); assertState(16, true, false)
        app.terminate(); app.launch(); enterFromHome(); assertState(16, true, false); try assertPositions(remembered)
        capture("relaunch")
        mode("3D")
        XCTAssertEqual(try ball("cueBall")["draggable"] as? Bool, true)
        XCTAssertEqual(try ball("_8")["draggable"] as? Bool, false)
        let cueBefore = try world("cueBall"), s = try screen("cueBall")
        try drag("cueBall", to: .init(x: s.x + (s.x < app.frame.midX ? 145 : -145), y: s.y - 60), velocity: 140, clearance: false)
        XCTAssertNotEqual(try world("cueBall"), cueBefore); try assertNodes(16); capture("3d-cue")
        tap("shotCamera.temporaryTopDown")
        wait("temporary view") { (try? self.probe()["temporaryTopDownActive"] as? Bool) == true }
        XCTAssertEqual(try ball("_8")["draggable"] as? Bool, true)
        let targetBefore = try world("_8"), t = try screen("_8")
        try drag("_8", to: .init(x: t.x + (t.x < app.frame.midX ? 110 : -110), y: t.y), velocity: 350)
        XCTAssertNotEqual(try world("_8"), targetBefore); try assertNodes(16); capture("temporary-target")
        let edited = try positions(); tap("shotCamera.temporaryTopDown"); try assertPositions(edited)
        mode("2D"); try assertPositions(edited); assertState(16, true, false)
    }

    func testCompactRailsPaletteAndReverseDrag() throws {
        launch(dark: true); mode("2D"); configure(8, snap: true, show: true)
        print("ANGLE_GRID_RECORD_BEGIN")
        for density in [8, 16] {
            configure(density, snap: true, show: true)
            let step = 2.54 / Double(density), hx = 1.27 - 0.028575, hz = 0.635 - 0.028575
            for (index, point) in [(hx, -step), (-hx, step), (-step, -hz), (step, hz)].enumerated() {
                // On SE the lower rail has less than 52pt of space below it.
                // Approach along the rail after a legal interior staging drag.
                if index == 3 { try drag("cueBall", to: worldScreen(-2 * step, hz - step), velocity: 240) }
                try drag("cueBall", to: worldScreen(point.0, point.1), velocity: index.isMultiple(of: 2) ? 700 : 180)
                let actual = try world("cueBall")
                XCTAssertEqual(actual[0], point.0, accuracy: 0.000002); XCTAssertEqual(actual[2], point.1, accuracy: 0.000002)
                try assertNodes(density); capture("rail-\(density)-\(index)")
            }
        }
        // Corner-adjacent and middle-pocket-adjacent fine nodes, with both ball roles.
        try drag("_8", to: worldScreen(-1.11125, -0.606425), velocity: 240)
        XCTAssertEqual(try world("_8")[0], -1.11125, accuracy: 0.000002)
        XCTAssertEqual(try world("_8")[2], -0.606425, accuracy: 0.000002)
        capture("target-corner-adjacent")
        configure(16, snap: true, show: false)
        let stationary = try world("_8")
        try drag("cueBall", to: worldScreen(0.3175, 0), velocity: 900)
        let a = try world("cueBall")
        try drag("cueBall", to: worldScreen(-0.3175, 0), velocity: 900)
        XCTAssertNotEqual(try world("cueBall"), a); XCTAssertEqual(try world("_8"), stationary)
        let unchanged = try world("cueBall"), start = try screen("cueBall")
        coordinate(start).press(forDuration: 0.1, thenDragTo: coordinate(.init(x: start.x + 20, y: start.y)), withVelocity: .slow, thenHoldForDuration: 0.4)
        XCTAssertEqual(try world("cueBall"), unchanged, "Short drag retains the existing finger-clearance gate")
        try drag("cueBall", to: worldScreen(stationary[0], stationary[2]), velocity: 300)
        XCTAssertEqual(try world("_8"), stationary); try assertNodes(16); capture("hidden-occupied-neighbor")
        tap("paletteBall__1"); try assertNodes(16)
        let palette = app.buttons["paletteBall__2"], cloth = try XCTUnwrap(probe()["displayedCloth"] as? [Double])
        let end = coordinate(.init(x: cloth[0] + (cloth[2] - cloth[0]) * 0.65, y: cloth[1] + (cloth[3] - cloth[1]) * 0.7))
        palette.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).press(forDuration: 0.2, thenDragTo: end, withVelocity: 160, thenHoldForDuration: 1.5)
        XCTAssertTrue(try positions().keys.contains("_2")); try assertNodes(16)
        let preview = try XCTUnwrap(probe()["palettePlacement"] as? [String: Any])
        let expected = try XCTUnwrap(preview["screen"] as? [Double]), actual = try XCTUnwrap(ball("_2")["screen"] as? [Double])
        XCTAssertEqual(actual[0], expected[0], accuracy: 1); XCTAssertEqual(actual[1], expected[1], accuracy: 1)
        capture("palette-committed")
        print("ANGLE_GRID_RECORD_END")
        configure(8, snap: true, show: true); try assertNodes(8); capture("mixed-fine-to-coarse")
        tap("angleDynamic.more"); row("angleDynamic.reset").tap()
        wait("reset menu closed") { !self.app.buttons["angleDynamic.dismissMenu"].exists }
        assertState(8, true, true); try assertNodes(8); XCTAssertEqual(try positions().count, 2); capture("reset")
    }

    func testTabletOrientationAndViews() throws {
        launch(); mode("2D"); configure(16, snap: true, show: true)
        try drag("cueBall", to: worldScreen(-1.241425, 0.15875), velocity: 250)
        let stable = try positions()
        for (orientation, title) in [(UIDeviceOrientation.portrait, "portrait"), (.landscapeLeft, "landscape")] {
            XCUIDevice.shared.orientation = orientation
            wait("window " + title) { let f = self.app.windows.firstMatch.frame; return orientation == .portrait ? f.height > f.width : f.width > f.height }
            for view in ["2D", "3D"] {
                mode(view); try assertPositions(stable); assertState(16, true, true); capture("tablet-" + title + "-" + view)
                if view == "3D" {
                    tap("shotCamera.temporaryTopDown"); try assertPositions(stable); capture("tablet-" + title + "-temporary")
                    tap("shotCamera.temporaryTopDown"); try assertPositions(stable)
                }
            }
        }
        launch(dark: true); assertState(16, true, true); try assertPositions(stable)
        capture("tablet-dark"); configure(8, snap: true, show: false); try assertNodes(8)
    }

    func testMultipleTargetsKeepIndependentPocketsAndAssistVisibility() throws {
        launch(); mode("2D"); configure(16, snap: true, show: true)
        func state() -> String { item("angleDynamic.multiTargetState").value as? String ?? "" }
        XCTAssertTrue(state().contains("enabled=false"))
        tap("angleDynamic.more")
        let camera = row("angleDynamic.cameraMode"), toggle = row("angleDynamic.multipleTargets")
        XCTAssertLessThan(camera.frame.minY, toggle.frame.minY)
        XCTAssertEqual(toggle.value as? String, "否"); toggle.tap()
        XCTAssertEqual(toggle.value as? String, "是")
        XCTAssertLessThan(toggle.frame.minY, row("angleDynamic.gridDensity").frame.minY)
        capture("multi-mode-menu"); closeMenu()
        tap("paletteBall__1")
        try drag("_8", to: worldScreen(0, -0.3175), velocity: 200)
        try drag("_1", to: worldScreen(0.3175, 0.3175), velocity: 200)
        func choose(_ key: String, pocket: Int) throws {
            coordinate(try screen(key)).tap()
            wait("selected " + key) { self.layoutState.contains("target=" + key + " ") }
            let pockets = try XCTUnwrap(probe()["pockets"] as? [[String: Any]])
            let p = try XCTUnwrap(pockets.first { $0["index"] as? Int == pocket }?["screen"] as? [Double])
            let frame = sceneElement.frame
            coordinate(.init(x: frame.minX + p[0], y: frame.minY + p[1])).tap()
            wait("pocket " + key) { self.layoutState.contains("pocket=\(pocket) ") }
        }
        try choose("_1", pocket: 3); try choose("_8", pocket: 1)
        wait("independent pockets") { state().contains("_1:3,_8:1") && state().contains("readings=2 diagrams=1") }
        capture("multi-two-targets")
        coordinate(try screen("_1")).tap()
        wait("selected ball reads its saved pocket") { self.layoutState.contains("target=_1 pocket=3") }
        XCTAssertTrue(state().contains("_1:3,_8:1"))
        capture("multi-line-labels-follow-selection")
        coordinate(try screen("_8")).tap()
        wait("selected ball restores pocket") { self.layoutState.contains("target=_8 pocket=1") }
        tap("angleDynamic.more")
        for id in ["angleDynamic.aimPipe", "angleDynamic.potPipe"] {
            let e = row(id); if e.value as? String != "已选" { e.tap() }
        }
        row("menu.ghostBall").tap()
        for id in ["menu.ghostBall.ring", "menu.ghostBall.sphere"] {
            let e = app.buttons[id]; wait(id) { e.exists && e.isHittable }
            if e.value as? String != "已选" { e.tap() }
        }
        tap("dailyClearance.menuClose")
        wait("all additional assists") {
            guard let extra = try? self.probe()["multiTargetDiagrams"] as? [[String: Any]], let d = extra.first else { return false }
            return ["visible", "aim", "pot", "ring", "sphere", "aimPipe", "potPipe"].allSatisfy { d[$0] as? Bool == true }
        }
        capture("multi-all-assists")
        configure(16, snap: true, show: false)
        try drag("cueBall", to: worldScreen(-0.635, 0.15875), velocity: 300)
        XCTAssertTrue(state().contains("_1:3,_8:1")); try assertNodes(16)
        capture("multi-hidden-grid")
        mode("3D"); capture("multi-3d")
        tap("shotCamera.temporaryTopDown")
        wait("multi temporary") { (try? self.probe()["temporaryTopDownActive"] as? Bool) == true }
        XCTAssertTrue(state().contains("_1:3,_8:1")); capture("multi-temporary")
        if app.frame.height > 600 {
            XCUIDevice.shared.orientation = .portrait
            wait("pad portrait") { self.app.frame.height > self.app.frame.width }
            XCTAssertTrue(state().contains("_1:3,_8:1")); capture("multi-pad-portrait")
            XCUIDevice.shared.orientation = .landscapeLeft
            wait("pad landscape") { self.app.frame.width > self.app.frame.height }
        }
        tap("shotCamera.temporaryTopDown")
        let remembered = try positions()
        launch(dark: true)
        wait("restored all pockets") { state().contains("enabled=true") && state().contains("_1:3,_8:1") }
        try assertPositions(remembered); capture("multi-restored")
        tap("angleDynamic.more"); row("angleDynamic.multipleTargets").tap(); closeMenu()
        wait("back to single target") { state().contains("enabled=false") && state().contains("diagrams=0") }
        try assertPositions(remembered)
        XCTAssertTrue(layoutState.contains("target=_8 pocket=1")); capture("multi-off")
    }

    func testThreeTargetsContinuousNativeDragging() throws {
        launch(); mode("2D"); configure(16, snap: true, show: true)
        tap("angleDynamic.more"); row("angleDynamic.multipleTargets").tap(); closeMenu()
        tap("paletteBall__1"); tap("paletteBall__13")
        // Vacate the default eight-ball position before placing the orange ball there.
        try drag("_8", to: worldScreen(0.47625, 0.15875), velocity: 200)
        try drag("_1", to: worldScreen(-0.79375, -0.3175), velocity: 200)
        try drag("_13", to: worldScreen(0, 0), velocity: 200)
        try drag("cueBall", to: worldScreen(-0.635, 0.47625), velocity: 200)
        let pockets = try XCTUnwrap(probe()["pockets"] as? [[String: Any]])
        // Canonical pocket indices: 4 = top middle, 1 = top right.
        for (key, pocket) in [("_1", 4), ("_13", 1), ("_8", 1)] {
            coordinate(try screen(key)).tap()
            let p = try XCTUnwrap(pockets.first { $0["index"] as? Int == pocket }?["screen"] as? [Double])
            let frame = sceneElement.frame
            coordinate(.init(x: frame.minX + p[0], y: frame.minY + p[1])).tap()
        }
        tap("angleDynamic.more")
        for id in ["angleDynamic.aimLine", "angleDynamic.potLine", "angleDynamic.angle"] {
            let e = row(id); if e.value as? String != "已选" { e.tap() }
        }
        row("menu.ghostBall").tap()
        for id in ["menu.ghostBall.ring", "menu.ghostBall.sphere"] {
            let e = app.buttons[id]; wait(id) { e.exists && e.isHittable }
            if e.value as? String != "已选" { e.tap() }
        }
        tap("dailyClearance.menuClose")
        func assertVisibleAssists(pipes: Bool) throws {
            let extra = try XCTUnwrap(probe()["multiTargetDiagrams"] as? [[String: Any]])
            XCTAssertEqual(extra.count, 2, "Both nonselected targets must remain feasible and actually rendered")
            for d in extra {
                for key in ["visible", "aim", "pot", "ring", "sphere"] { XCTAssertEqual(d[key] as? Bool, true, key) }
                XCTAssertEqual(d["aimPipe"] as? Bool, pipes)
                XCTAssertEqual(d["potPipe"] as? Bool, pipes)
            }
            let main = try XCTUnwrap(probe()["diagram"] as? [String: Any])
            XCTAssertEqual(main["labelHidden"] as? Bool, false)
            XCTAssertEqual(main["arcHidden"] as? Bool, false)
        }
        for pipes in [false, true] {
            tap("angleDynamic.more")
            for id in ["angleDynamic.aimPipe", "angleDynamic.potPipe"] {
                let e = row(id); if e.value as? String != (pipes ? "已选" : "未选") { e.tap() }
            }
            closeMenu()
            if pipes { configure(16, snap: false, show: true) }
            try assertVisibleAssists(pipes: pipes)
            for i in 0..<12 {
                try drag("cueBall", to: worldScreen(i.isMultiple(of: 2) ? -0.79375 : -0.635, 0.47625), velocity: 90)
                try assertVisibleAssists(pipes: pipes)
                try drag("_8", to: worldScreen(i.isMultiple(of: 2) ? 0.635 : 0.47625, 0.15875), velocity: 90)
                try assertVisibleAssists(pipes: pipes)
            }
            capture(pipes ? "stress-three-pipes" : "stress-three-grid")
        }
        tap("angleDynamic.more")
        XCTAssertEqual(row("angleDynamic.multipleTargets").value as? String, "是")
        capture("stress-menu-responsive"); closeMenu()
    }

    func testRailBlockedSingleAndMultiTargetAssistsRecover() throws {
        launch(); mode("2D"); configure(16, snap: true, show: true)
        func choose(_ key: String, pocket: Int) throws {
            coordinate(try screen(key)).tap()
            wait("selected " + key) { self.layoutState.contains("target=" + key + " ") }
            let pockets = try XCTUnwrap(probe()["pockets"] as? [[String: Any]])
            let p = try XCTUnwrap(pockets.first { $0["index"] as? Int == pocket }?["screen"] as? [Double])
            let f = sceneElement.frame
            coordinate(.init(x: f.minX + p[0], y: f.minY + p[1])).tap()
            wait("manual pocket") { self.layoutState.contains("pocket=\(pocket) ") }
        }
        func assertBlocked() throws {
            wait("invalid metrics suppressed") {
                let label = self.item("angleDynamic.metrics").label
                return label.contains("—") && !label.contains("°") && !label.contains("mm")
            }
            let diagram = try XCTUnwrap(probe()["diagram"] as? [String: Any])
            XCTAssertTrue(diagram.isEmpty, "The native diagnostic returns no diagram when label geometry is cleared")
        }
        try drag("cueBall", to: worldScreen(-0.9525, 0.15875), velocity: 200)
        // Approach the bottom rail mostly sideways: the production drag has a
        // 52pt finger offset, so a downward approach would leave a small screen.
        try drag("_8", to: worldScreen(-0.635, 0.3175), velocity: 200)
        try drag("_8", to: worldScreen(0.47625, 0.635 - 0.028575), velocity: 200)
        XCTAssertEqual(try world("_8")[2], 0.635 - 0.028575, accuracy: 0.000002)
        try choose("_8", pocket: 1)
        try assertBlocked(); capture("rail-single-blocked")
        tap("angleDynamic.more"); row("angleDynamic.multipleTargets").tap(); closeMenu()
        tap("paletteBall__1")
        try drag("_1", to: worldScreen(0.47625, 0), velocity: 200)
        try choose("_1", pocket: 1)
        wait("valid selected target metrics") { self.item("angleDynamic.metrics").label.contains("°") }
        XCTAssertTrue(try XCTUnwrap(probe()["multiTargetDiagrams"] as? [[String: Any]]).isEmpty)
        capture("rail-multi-valid-selected")
        try choose("_8", pocket: 1)
        try assertBlocked()
        XCTAssertEqual(try XCTUnwrap(probe()["multiTargetDiagrams"] as? [[String: Any]]).count, 1)
        capture("rail-multi-blocked-selected")
        mode("3D"); try assertBlocked(); capture("rail-multi-3d")
        tap("shotCamera.temporaryTopDown")
        wait("temporary top-down") { (try? self.probe()["temporaryTopDownActive"] as? Bool) == true }
        try assertBlocked(); capture("rail-multi-temporary")
        tap("shotCamera.temporaryTopDown"); mode("2D")
        try drag("_8", to: worldScreen(0.47625, 0.47625), velocity: 200)
        wait("valid metrics restored") { self.item("angleDynamic.metrics").label.contains("°") }
        XCTAssertEqual(try XCTUnwrap(probe()["diagram"] as? [String: Any])["arcHidden"] as? Bool, false)
        XCTAssertTrue(layoutState.contains("pocket=1 "))
        capture("rail-multi-restored")
    }

    func testMinimumRuntimeSmoke() throws {
        launch(); mode("2D"); configure(16, snap: true, show: true)
        try drag("cueBall", to: worldScreen(0.47625, 0.15875), velocity: 300)
        try assertNodes(16); configure(8, snap: true, show: false); try assertNodes(8); capture("minimum-runtime")
    }

    func testSharedConsumersKeepOriginalGridAndPermissions() throws {
        for (route, prefix, extra) in [("separation", "separationAngleAtlas", [String]()),
                                      ("daily", "freeplay", ["-deeplink.dailyClearance", "-dailyClearance.fixture=selection", "-dailyClearance.resetState"]),
                                      ("anglequiz2d", "angleTraining", [String]())] {
            launch(route: route == "daily" ? nil : route, extra: extra)
            if route == "anglequiz2d" { tap("angleTraining.start") }
            let menu = prefix == "freeplay" ? "freeplay.moreMenu" : prefix == "angleTraining" ? "angleTraining.settings" : prefix + ".more"
            tap(menu)
            XCTAssertFalse(app.buttons["angleDynamic.gridDensity"].exists); XCTAssertFalse(app.buttons["angleDynamic.gridSnap"].exists)
            let grid = row("menu.tableGrid"); XCTAssertTrue(grid.label.contains("4×8"))
            let before = grid.value as? String; grid.tap(); XCTAssertNotEqual(grid.value as? String, before)
            capture("shared-" + route + "-menu"); closeMenu(prefix)
            let rendered = try XCTUnwrap(probe()["referenceGrid"] as? [String: Any])
            XCTAssertEqual(rendered["density"] as? Int, 8)
            if rendered["visible"] as? Bool == true { XCTAssertEqual(rendered["lines"] as? Int, 10) }
            if route == "anglequiz2d" {
                let fixed = try balls(); XCTAssertGreaterThanOrEqual(fixed.count, 2)
                XCTAssertTrue(fixed.allSatisfy { $0["draggable"] as? Bool == false })
            }
            capture("shared-" + route + "-table")
        }
    }
}
