import XCTest

final class PocketToleranceUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { app?.terminate(); XCUIDevice.shared.orientation = .portrait }
    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier:id).firstMatch }
    private func ready(_ e: XCUIElement) { XCTAssertTrue(e.waitForExistence(timeout:60)) }
    private func waitProbe(_ text: String) {
        let e = element("pocketTolerance.probe")
        let compact = text
            .replacingOccurrences(of: "target=", with: "t=")
            .replacingOccurrences(of: "pocket=", with: "p=")
            .replacingOccurrences(of: "count=", with: "c=")
            .replacingOccurrences(of: "edges=", with: "e=")
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"value CONTAINS %@",compact),object:e)],timeout:30),.completed)
    }
    private func waitCamera(overview: Bool = false) throws {
        let diagnostic = element("v63.cameraDiagnostics")
        ready(diagnostic)
        let settled = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value CONTAINS %@", "twoViewMoving=false"),object:diagnostic)
        let settledResult = XCTWaiter.wait(for:[settled],timeout:30)
        let text = XCTAttachment(string: diagnostic.value as? String ?? "missing"); text.name = "camera-diagnostic"; text.lifetime = .keepAlways; add(text)
        XCTAssertEqual(settledResult,.completed)
        if overview {
            let data = try tableData()
            let t = try XCTUnwrap(data["displayedTable"] as? [Double])
            let v = try XCTUnwrap(data["displayedViewport"] as? [Double])
            capture("overview-bounds")
            XCTAssertGreaterThanOrEqual(t[0],v[0]-2)
            XCTAssertGreaterThanOrEqual(t[1],v[1]-2)
            XCTAssertLessThanOrEqual(t[2],v[0]+v[2]+2)
            XCTAssertLessThanOrEqual(t[3],v[1]+v[3]+2)
        }
    }
    private func capture(_ name: String) {
        let a = XCTAttachment(screenshot:XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private func open(formal: Bool = false, language: String? = nil) {
        XCUIDevice.shared.orientation = .landscapeLeft
        // The page already has a production deep-link used by menu tests. Use it
        // here so a transient tab-bar AX snapshot cannot hide the SceneKit page
        // that this test is meant to inspect.
        var args = ["-v50.inMemoryStore","-3dDrag.probe","-pocketTolerance.probe","-v63.cameraDiagnostics","-freeLayout.ephemeral"]
        if !formal { args.append("-dailyInteraction.sharedPage=pocketTolerance") }
        if let language { args += ["-app.language.v1", language] }
        app = XCUIApplication.launchClean(extraArgs: args)
        if formal {
            app.switchTab(.angle)
            let search = app.textFields["librarySearchField"]; ready(search)
            search.tap(); search.typeText("进球容错角")
            let card = app.buttons["进球容错角"]; ready(card); card.tap()
        }
        ready(app.buttons["pocketTolerance.more"])
        app.buttons["pocketTolerance.more"].tap()
        let reset = app.buttons["pocketTolerance.reset"]
        ready(reset); reset.tap(); ready(app.buttons["pocketTolerance.more"])
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in
            let window = self.app.windows.firstMatch.frame
            return window.width > window.height && self.app.buttons["pocketTolerance.more"].isHittable
        },object:app)],timeout:20),.completed)
    }
    private func tableData() throws -> [String:Any] {
        let t = element("table.scene"); ready(t)
        return try XCTUnwrap(JSONSerialization.jsonObject(with:Data(try XCTUnwrap(t.value as? String).utf8)) as? [String:Any])
    }
    private func tapPocket(_ index: Int) throws {
        let entries = try XCTUnwrap(try tableData()["pockets"] as? [[String:Any]])
        let p = try XCTUnwrap(entries.first { $0["index"] as? Int == index }?["screen"] as? [Double])
        element("table.scene").coordinate(withNormalizedOffset:.zero).withOffset(.init(dx:p[0],dy:p[1])).tap()
        waitProbe("pocket=\(index)")
    }
    private func view(_ mode: String) {
        app.buttons["pocketTolerance.more"].tap()
        let row = app.buttons["pocketTolerance.cameraMode"]; ready(row)
        if row.value as? String != mode { row.tap() }
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@",mode),object:row)],timeout:20),.completed)
        capture("pocket-menu-" + mode)
        XCTAssertFalse(app.buttons["controlLayout.open"].exists)
        app.buttons["pocketTolerance.dismissMenu"].tap()
    }
    func testProductionEntrySelectionDragAndBothViews() throws { try verifySelectionAndViews(formal: false) }
    func testV79FormalHomeSelectionDragAndBothViews() throws { try verifySelectionAndViews(formal: true) }
    private func verifySelectionAndViews(formal: Bool) throws {
        open(formal: formal); view("2D")
        waitProbe("target=_3 pocket=-1 count=1 edges=0")
        capture("pocket-empty-selection")
        try tapPocket(4); waitProbe("edges=2")
        capture("pocket-2D-window")
        let initial = element("pocketTolerance.angle").value as? String
        let balls = try XCTUnwrap(try tableData()["balls"] as? [[String:Any]])
        let p = try XCTUnwrap(balls.first { $0["key"] as? String == "_3" }?["screen"] as? [Double])
        let origin = element("table.scene").coordinate(withNormalizedOffset:.zero)
        origin.withOffset(.init(dx:p[0],dy:p[1])).press(forDuration:0.15,
            thenDragTo:origin.withOffset(.init(dx:p[0]+65,dy:p[1]+25)),withVelocity:XCUIGestureVelocity(rawValue:150),thenHoldForDuration:0.2)
        waitProbe("pocket=4");waitProbe("edges=2")
        XCTAssertNotEqual(element("pocketTolerance.angle").value as? String, initial)
        capture("pocket-dragged")
        app.buttons["paletteBall__1"].tap();waitProbe("target=_1 pocket=-1 count=2 edges=0")
        try tapPocket(2); waitProbe("edges=2")
        app.buttons["paletteBall__3"].tap();waitProbe("target=_3 pocket=4 count=2 edges=2")
        let before = element("pocketTolerance.angle").value as? String
        view("3D");waitProbe("target=_3 pocket=4 count=2 edges=2")
        XCTAssertEqual(element("pocketTolerance.angle").value as? String,before)
        XCTAssertTrue(app.buttons["shotCamera.firstPerson"].exists)
        XCTAssertFalse(app.buttons["shotCamera.firstPerson"].isEnabled)
        let targetCamera = app.buttons["shotCamera.thirdPerson"]
        ready(targetCamera); try waitCamera()
        XCTAssertEqual(targetCamera.value as? String, "已选中")
        capture("pocket-3D-window")
        let peek = app.buttons["shotCamera.temporaryTopDown"]
        ready(peek); peek.tap()
        XCTAssertEqual(peek.value as? String, "已选中")
        waitProbe("target=_3 pocket=4 count=2 edges=2")
        peek.tap(); try waitCamera()
        XCTAssertEqual(targetCamera.value as? String, "已选中")
        targetCamera.tap(); try waitCamera(); capture("pocket-3D-target")
        app.buttons["paletteBall__1"].tap();waitProbe("target=_1 pocket=2 count=2 edges=2")
        XCTAssertFalse(app.buttons["dailyClearance.observeTable"].exists)
        targetCamera.tap(); try waitCamera(); capture("pocket-3D-selected-target")
        view("2D"); waitProbe("target=_1 pocket=2 count=2 edges=2")
    }

    func testNearRailReferencePipeUsesZeroToleranceVisual() throws {
        open(); view("2D")
        waitProbe("target=_3 pocket=-1 count=1 edges=0")
        let table = element("table.scene")
        let start = table.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        let nearLowerRail = table.coordinate(withNormalizedOffset: .init(dx: 0.36, dy: 0.94))
        start.press(forDuration: 0.15, thenDragTo: nearLowerRail,
            withVelocity: XCUIGestureVelocity(rawValue: 150), thenHoldForDuration: 0.2)
        waitProbe("target=_3 pocket=-1 count=1 edges=0")
        try tapPocket(2)
        waitProbe("pocket=2")
        waitProbe("e=2 m=1 d=2")
        XCTAssertEqual(element("pocketTolerance.angle").value as? String, "0°")
        XCTAssertFalse(element("pocketTolerance.status").exists)
        capture("pocket-near-rail-zero-tolerance")
    }

    func testIntermediateRailPositionKeepsMeasuredToleranceAngle() throws {
        open(); view("2D")
        waitProbe("target=_3 pocket=-1 count=1 edges=0")
        let table = element("table.scene")
        let start = table.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        let intermediate = table.coordinate(withNormalizedOffset: .init(dx: 0.66, dy: 0.57))
        start.press(forDuration: 0.15, thenDragTo: intermediate,
            withVelocity: XCUIGestureVelocity(rawValue: 150), thenHoldForDuration: 0.2)
        waitProbe("target=_3 pocket=-1 count=1 edges=0")
        try tapPocket(2)
        waitProbe("e=2 m=1 d=2")
        let angle = try XCTUnwrap(element("pocketTolerance.angle").value as? String)
        XCTAssertNotEqual(angle, "0°")
        XCTAssertNotEqual(angle, "—")
        XCTAssertFalse(element("pocketTolerance.status").exists)
        capture("pocket-intermediate-measured-angle")
    }

    func testRemovalBackgroundAndReentry() throws {
        open(); view("2D");try tapPocket(4);waitProbe("edges=2")
        let before = element("pocketTolerance.probe").value as? String
        XCUIDevice.shared.press(.home);app.activate()
        waitProbe("target=_3 pocket=4 count=1 edges=2")
        XCTAssertEqual(element("pocketTolerance.probe").value as? String,before)
        let balls = try XCTUnwrap(try tableData()["balls"] as? [[String:Any]])
        let p = try XCTUnwrap(balls.first { $0["key"] as? String == "_3" }?["screen"] as? [Double])
        element("table.scene").coordinate(withNormalizedOffset:.zero).withOffset(.init(dx:p[0],dy:p[1]))
            .press(forDuration:0.2,thenDragTo:app.buttons["paletteBall__3"].coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5)),
                withVelocity:XCUIGestureVelocity(rawValue:150),thenHoldForDuration:0.2)
        waitProbe("target=none pocket=-1 count=0 edges=0")
        view("3D");try waitCamera(overview:true)
        XCTAssertFalse(app.buttons["shotCamera.thirdPerson"].isEnabled)
        capture("pocket-no-balls-3D")
        app.buttons["paletteBall__3"].tap();waitProbe("target=_3 pocket=-1 count=1 edges=0")
        XCTAssertTrue(app.buttons["shotCamera.thirdPerson"].isEnabled)
        app.buttons["pocketTolerance.back"].tap()
        let card = app.buttons["进球容错角"];ready(card);card.tap()
        waitProbe("target=_3 pocket=-1 count=1 edges=0")
        capture("pocket-reentry")
    }
    func testPadRotationAndMenuState() throws {
        open(); view("2D"); try tapPocket(4);waitProbe("edges=2")
        for mode in ["2D","3D"] {
            view(mode)
            for direction in [UIDeviceOrientation.landscapeLeft,.portrait] {
                XCUIDevice.shared.orientation = direction
                let isPad = UIDevice.current.userInterfaceIdiom == .pad
                if isPad {
                    XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in
                        let f = self.app.windows.firstMatch.frame
                        return direction == .portrait ? f.height > f.width : f.width > f.height
                    },object:app)],timeout:15),.completed)
                }
                waitProbe("target=_3 pocket=4 count=1 edges=2")
                XCTAssertTrue(app.windows.firstMatch.frame.contains(element("pocketTolerance.angle").frame))
                if mode == "3D" { try waitCamera(); XCTAssertTrue(app.buttons["shotCamera.thirdPerson"].isEnabled) }
                capture("pocket-\(mode)-\(direction.rawValue)")
            }
        }
        app.buttons["pocketTolerance.more"].tap();let grid = app.buttons["menu.tableGrid"];ready(grid)
        let before = grid.value as? String;grid.tap();XCTAssertNotEqual(grid.value as? String,before)
        capture("pocket-grid-menu");app.buttons["pocketTolerance.dismissMenu"].tap();capture("pocket-grid-visible")
    }
}

extension PocketToleranceUITests {
    func testPocketMarginLanguagesKeepMeasuredDegreesAndPocket() throws {
        var fixedAngle: String?
        for (code, title, target, pocket, prompt) in [
            ("zh-Hans", "进球容错角", "3号", "上中袋", "点击袋口选择目标"),
            ("zh-Hant", "進球容許角度", "3 號", "上中袋", "點選目標袋口"),
            ("en", "Pocketing margin", "3 ball", "top side pocket", "Tap a pocket to select it.")
        ] {
            open(language: code)
            defer { app.terminate() }
            view("2D")
            func evidence(_ stage: String) {
                let name = "language-tolerance-" + code + "-" + stage
                capture(name)
                let tree = XCTAttachment(string: app.debugDescription)
                tree.name = name + "-tree"
                tree.lifetime = .keepAlways
                add(tree)
            }
            waitProbe("target=_3 pocket=-1 count=1 edges=0")
            let page = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: 8))
            XCTAssertEqual(element("pocketTolerance.ball").value as? String, target)
            XCTAssertEqual(element("pocketTolerance.angle").value as? String, "—")
            XCTAssertEqual(element("pocketTolerance.status").label, prompt)
            evidence("empty")
            try tapPocket(4)
            waitProbe("edges=2")
            XCTAssertEqual(element("pocketTolerance.pocket").value as? String, pocket)
            let angle = try XCTUnwrap(element("pocketTolerance.angle").value as? String)
            XCTAssertTrue(angle.hasSuffix("°"))
            let name = code == "en" ? "Margin" : (code == "zh-Hant" ? "容許角度" : "容错角")
            XCTAssertEqual(element("pocketTolerance.angle").label, name)
            if let fixedAngle { XCTAssertEqual(angle, fixedAngle) } else { fixedAngle = angle }
            evidence("measured")
        }
    }
}
