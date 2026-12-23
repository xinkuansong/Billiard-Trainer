import XCTest

final class TrainingViewMergeUITests: XCTestCase {
    func testAccuracyDirectionDragInBothPlayerViews() throws {
        try checkDirectionDrag(route: "mergeAccuracy", prefix: "accuracy", title: "3D准度")
    }

    func testAimPointDirectionDragInBothPlayerViews() throws {
        try checkDirectionDrag(route: "mergeAim", prefix: "aimPointTraining", title: "3D瞄准点")
    }

    func testMultiBallDirectionDragInBothPlayerViews() throws {
        try checkDirectionDrag(route: "multiBall", prefix: "multiBall", title: "3D多球走位")
    }

    private func checkDirectionDrag(route: String, prefix: String, title: String) throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore",
            "-freeLayout.ephemeral", "-trainingMerge.probe", "-v63.cameraDiagnostics", "-dailyLayout.probe",
            "-3dDrag.probe", "-multiBall.fixedSeed", "-pro.route=" + route])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        app.maximizeTrainingTestWindow()
        func ready(_ element: XCUIElement) {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
                NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: element)], timeout: 60), .completed)
        }
        ready(app.buttons[prefix + ".start"])
        if prefix == "multiBall" {
            let choice = app.segmentedControls["multiBall.positionMode"].buttons["自主走位"]
            for _ in 0..<8 where !choice.isHittable { app.swipeUp() }
            ready(choice); choice.tap()
        }
        app.buttons[prefix + ".start"].tap()
        app.selectTrainingView(title)
        let diagnostic = app.descendants(matching: .any).matching(identifier: "v63.cameraDiagnostics").firstMatch
        func field(_ name: String) -> String? {
            (diagnostic.value as? String)?.split(separator: " ").first { $0.hasPrefix(name + "=") }
                .map { String($0.dropFirst(name.count + 1)) }
        }
        func direction() throws -> Double {
            // Camera references may deliberately stay frozen while observing.
            // Read the host's actual shot input, not the camera's last entry aim.
            if prefix == "multiBall" {
                let status = app.descendants(matching: .any).matching(identifier: "dailyLayout.controlsProbe").firstMatch
                let text = try XCTUnwrap(status.value as? String)
                func value(_ name: String) -> Double? {
                    text.split(separator: " ").first { $0.hasPrefix(name + "=") }
                        .flatMap { Double($0.dropFirst(name.count + 1)) }
                }
                return atan2(try XCTUnwrap(value("aimZ")), try XCTUnwrap(value("aimX")))
            }
            let id = prefix == "accuracy" ? "accuracy.mergeState" : "aimPoint.mergeState"
            let status = app.descendants(matching: .any).matching(identifier: id).firstMatch
            let text = try XCTUnwrap(status.value as? String)
            let input = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
            if prefix == "accuracy" {
                return atan2(try XCTUnwrap(input["aimZ"] as? Double), try XCTUnwrap(input["aimX"] as? Double))
            }
            let aim = try XCTUnwrap(input["input"] as? [Double])
            return atan2(aim[1], aim[0])
        }
        func difference(_ a: Double, _ b: Double) -> Double { atan2(sin(a - b), cos(a - b)) }
        let wheel = prefix == "multiBall"
            ? app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "瞄准微调")).firstMatch
            : app.descendants(matching: .any).matching(identifier: prefix + ".aimWheel").firstMatch
        var thirdTravel: Double = 0
        for mode in ["thirdPerson", "firstPerson"] {
            let camera = app.buttons["shotCamera." + mode]
            ready(camera); camera.tap()
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                field("twoViewMode") == mode && field("twoViewMoving") == "false"
            }, object: app)], timeout: 15), .completed)
            ready(wheel)
            let before = try direction()
            let bottom = wheel.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.8))
            let top = wheel.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.2))
            bottom.press(forDuration: 0.05, thenDragTo: top, withVelocity: .slow, thenHoldForDuration: 0.2)
            ready(wheel)
            let after = try direction(), travel = abs(difference(after, before))
            XCTAssertGreaterThan(travel, 0.001, "The full drag must change the actual shot direction")
            if mode == "thirdPerson" { thirdTravel = travel }
            else {
                XCTAssertGreaterThan(travel, thirdTravel * 0.5, "First person must consume the sustained drag, not only its first sample")
                top.press(forDuration: 0.05, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.2)
                ready(wheel)
                XCTAssertLessThan(difference(try direction(), after) * difference(after, before), 0, "Reversing the next drag must reverse the shot direction")
            }
            let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            image.name = prefix + "-continuous-aim-" + mode; image.lifetime = .keepAlways; add(image)
        }
    }

    func testAccuracySwitchKeepsQuestionInputsSceneAndQuota() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-w7.forceDailyLimitNear",
            "-trainingMerge.probe", "-3dDrag.probe", "-appearanceMode", "system", "-freeLayout.ephemeral"])
        app.maximizeTrainingTestWindow()
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        func node(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
        func state() throws -> [String: Any] {
            let data = try XCTUnwrap((node("accuracy.mergeState").value as? String)?.data(using: .utf8))
            return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        }
        func scene() throws -> [String: Any] {
            let data = try XCTUnwrap((node("table.scene").value as? String)?.data(using: .utf8))
            return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        }
        app.switchTab(.angle); app.buttons["angleHomeTab_准度"].tap()
        let card = app.buttons["准度练习"]
        if !card.isHittable { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: 8)); card.tap()
        let start = app.buttons["accuracy.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10)); try auditIfRequested(app); start.tap()
        XCTAssertTrue(app.buttons["accuracy.strike"].waitForExistence(timeout: 40))
        let initial = try state(), renderer = try scene()["rendererID"] as? String
        XCTAssertFalse((initial["question"] as? String ?? "").isEmpty)
        let firstView = try XCTUnwrap(initial["view"] as? String)
        for index in 0..<2 {
            app.buttons["accuracy.more"].tap()
            let mode = node("accuracy.cameraMode")
            XCTAssertTrue(mode.waitForExistence(timeout: 5)); XCTAssertTrue(mode.isEnabled); mode.tap()
            XCTAssertTrue(mode.exists, "Changing a segmented display choice keeps the menu open")
            let expected = index == 0 ? (firstView == "2D" ? "3D" : "2D") : firstView
            expectation(for: NSPredicate { _, _ in (try? state()["view"] as? String) == expected }, evaluatedWith: app)
            waitForExpectations(timeout: 10)
            let next = try state()
            for key in ["session", "question", "phase", "used", "attempts", "velocity", "aimX", "aimZ", "spinX", "spinY", "pocket"] {
                XCTAssertEqual(String(describing: initial[key]), String(describing: next[key]), key)
            }
            XCTAssertEqual(try scene()["rendererID"] as? String, renderer)
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = "accuracy-merged-\(expected)"; shot.lifetime = .keepAlways; add(shot)
            node("accuracy.dismissMenu").tap()
            try auditIfRequested(app)
            if index == 0 { XCUIDevice.shared.orientation = .landscapeLeft }
        }
        try resizeIfRequested(app, state: { try state() as NSDictionary })
    }
    func testAngleSwitch() throws { try switchProject(route: "mergeAngle", prefix: "angleTraining", probe: "angle.mergeState", more: "settings") }
    func testAimPointSwitch() throws { try switchProject(route: "mergeAim", prefix: "aimPointTraining", probe: "aimPoint.mergeState", more: "settings") }
    func testSeparationSwitchPreservesMeasurement() throws { try switchProject(route: "mergeSeparation", prefix: "separation", probe: "separation.probe", measurement: true) }
    func testTwoBallSwitchPreservesMeasurement() throws { try switchProject(route: "mergeTwo", prefix: "twoBall", probe: "twoBall.probe", measurement: true) }
    func testThreeBallSwitchPreservesMeasurement() throws { try switchProject(route: "mergeThree", prefix: "threeBall", probe: "threeBall.probe", measurement: true) }
    func testMultiBallSwitchPreservesRackAndMeasurement() throws { try switchProject(route: "multiBall", prefix: "multiBall", probe: "multiBall.mergeState", measurement: true) }

    private func switchProject(route: String, prefix: String, probe: String, more: String = "more", measurement: Bool = false) throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-v53.authenticatedProfileFixture", "-freeLayout.ephemeral", "-appearanceMode", "system",
            "-trainingMerge.probe", "-separation.probe", "-twoBall.probe", "-threeBall.probe",
            "-separation.fixedSeed", "-twoBall.fixedSeed", "-threeBall.fixedSeed", "-multiBall.fixedSeed", "-pro.route=" + route])
        app.maximizeTrainingTestWindow()
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        func node(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
        func ready(_ e: XCUIElement, _ seconds: TimeInterval = 30) {
            let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: e)], timeout: seconds)
            if result != .completed {
                let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                screen.name = prefix + "-missing-control"; screen.lifetime = .keepAlways; add(screen)
                let hierarchy = XCTAttachment(string: app.debugDescription)
                hierarchy.name = prefix + "-hierarchy"; hierarchy.lifetime = .keepAlways; add(hierarchy)
            }
            XCTAssertEqual(result, .completed, e.debugDescription)
        }
        func state() throws -> NSDictionary {
            let text = try XCTUnwrap(node(probe).value as? String)
            return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? NSDictionary)
        }
        ready(app.buttons[prefix + ".start"])
        try auditIfRequested(app)
        if prefix == "multiBall" {
            let choice = app.segmentedControls["multiBall.positionMode"].buttons["自主走位"]
            for _ in 0..<8 where !choice.isHittable { app.swipeUp() }
            ready(choice); choice.tap()
        }
        // A system banner can cover the navigation-bar start button even while
        // the app reports it as hittable. Wait for the actual obstruction to leave.
        let banner = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            .descendants(matching: .any).matching(identifier: "NotificationShortLookView").firstMatch
        XCTAssertTrue(banner.waitForNonExistence(timeout: 15), "System banner still covers the training entry")
        ready(app.buttons[prefix + ".start"]); app.buttons[prefix + ".start"].tap()
        // Generation and rotation finish before the table's AX activation points exist.
        XCTAssertTrue(app.buttons[prefix + ".start"].waitForNonExistence(timeout: 180))
        let moreID = prefix == "multiBall" ? "freeplay.moreMenu" : prefix + "." + more
        ready(app.buttons[moreID], 180)
        if measurement {
            let button = app.buttons[prefix + ".geometry"]
            ready(button); button.tap(); ready(app.buttons[prefix + ".geometry.3"]); app.buttons[prefix + ".geometry.3"].tap()
        }
        let initial = try state()
        let firstView = try XCTUnwrap(initial["view"] as? String)
        for index in 0..<2 {
            ready(app.buttons[moreID]); app.buttons[moreID].tap()
            let mode = node(prefix == "multiBall" ? "freeplay.cameraMode" : prefix + ".cameraMode")
            ready(mode); mode.tap()
            let expected = index == 0 ? (firstView == "2D" ? "3D" : "2D") : firstView
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (try? state()["view"] as? String) == expected
            }, object: app)], timeout: 12), .completed)
            XCTAssertTrue(mode.exists, "Switching views keeps the display menu open")
            let next = try state()
            for key in ["session", "question", "phase", "used", "quota", "answers", "attempts", "input", "number", "remaining", "scoreCount"] {
                XCTAssertEqual(initial[key] as? NSObject, next[key] as? NSObject, key)
            }
            if measurement {
                let before = try XCTUnwrap(initial["geometry"] as? NSDictionary), after = try XCTUnwrap(next["geometry"] as? NSDictionary)
                for key in ["count", "first", "points", "visible", "frozen"] {
                    XCTAssertEqual(before[key] as? NSObject, after[key] as? NSObject, "geometry." + key)
                }
            }
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = prefix + "-merged-" + expected; attachment.lifetime = .keepAlways; add(attachment)
            let dismiss = node(prefix == "multiBall" ? "dailyClearance.menuClose" : prefix + ".dismissMenu")
            if dismiss.exists { dismiss.tap() }
            else { app.buttons["关闭菜单"].firstMatch.coordinate(withNormalizedOffset: .init(dx: 0.03, dy: 0.7)).tap() }
            try auditIfRequested(app)
            if index == 0 { XCUIDevice.shared.orientation = .landscapeLeft }
        }
        if ProcessInfo.processInfo.environment["MERGE_READABILITY_ACTIONS"] == "1" {
            if prefix == "aimPointTraining" {
                ready(app.buttons["aimPointTraining.angleHint"]); app.buttons["aimPointTraining.angleHint"].tap()
                ready(app.buttons["aimPointTraining.submit"]); app.buttons["aimPointTraining.submit"].tap()
                XCTAssertTrue(app.buttons["aimPointTraining.next"].waitForExistence(timeout: 20))
                try auditIfRequested(app)
                ready(app.buttons["aimPointTraining.next"])
                let finishes = app.buttons["aimPointTraining.next"].label == "总结"
                app.buttons["aimPointTraining.next"].tap()
                ready(app.buttons[finishes ? "training.complete" : "aimPointTraining.submit"])
            } else if prefix == "angleTraining" {
                ready(app.buttons["angleTraining.assist"]); app.buttons["angleTraining.assist"].tap()
                ready(app.buttons["angleTraining.primaryAction"]); app.buttons["angleTraining.primaryAction"].tap()
                ready(app.buttons["2"].firstMatch); app.buttons["2"].firstMatch.tap()
                app.buttons["0"].firstMatch.tap(); app.buttons["提交"].tap()
                XCTAssertTrue(app.staticTexts["angleTraining.result"].waitForExistence(timeout: 20))
                try auditIfRequested(app)
                ready(app.buttons["angleTraining.primaryAction"])
                let finishes = app.buttons["angleTraining.primaryAction"].label == "总结"
                app.buttons["angleTraining.primaryAction"].tap()
                ready(app.buttons[finishes ? "training.complete" : "angleTraining.assist"])
            }
        }
        try resizeIfRequested(app, state: state)
    }

    private func resizeIfRequested(_ app: XCUIApplication, state: () throws -> NSDictionary) throws {
        guard ProcessInfo.processInfo.environment["MERGE_SYSTEM_WINDOW"] == "1" else { return }
        XCTAssertEqual(UIDevice.current.userInterfaceIdiom, .pad)
        let before = try state(), window = app.windows.firstMatch, full = app.windows.firstMatch.frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(.init(dx: full.width - 7, dy: full.height - 7)).press(forDuration: 0.5,
            thenDragTo: origin.withOffset(.init(dx: full.width * 0.7, dy: full.height * 0.78)))
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            window.frame.width < full.width - 80
        }, object: app)], timeout: 10), .completed)
        func verify(_ label: String) throws {
            let after = try state()
            for key in ["session", "question", "phase", "used", "quota", "answers", "attempts", "input", "number", "remaining", "scoreCount", "geometry"] {
                XCTAssertEqual(before[key] as? NSObject, after[key] as? NSObject, key)
            }
            let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screenshot.name = "system-window-" + label; screenshot.lifetime = .keepAlways; add(screenshot)
            let metadata = XCTAttachment(string: "original=\(full) actual=\(window.frame)\n\(app.debugDescription)")
            metadata.name = "system-window-" + label + "-frames"; metadata.lifetime = .keepAlways; add(metadata)
        }
        try verify("small")
        // iPadOS floating windows can retain portrait aspect after device rotation.
        // Resize the actual window to landscape and verify its measured dimensions.
        window.coordinate(withNormalizedOffset: .init(dx: 1, dy: 1)).withOffset(.init(dx: -7, dy: -7))
            .press(forDuration: 0.5, thenDragTo: window.coordinate(withNormalizedOffset: .zero)
                .withOffset(.init(dx: full.width * 0.9, dy: full.height * 0.5)))
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            window.frame.width > window.frame.height + 80
        }, object: app)], timeout: 10), .completed)
        try verify("landscape")
        app.maximizeTrainingTestWindow()
        let restored = window.frame
        for (actual, expected) in zip([restored.minX, restored.minY, restored.width, restored.height],
                                     [full.minX, full.minY, full.width, full.height]) {
            XCTAssertEqual(actual, expected, accuracy: 1)
        }
        try verify("restored")
    }

    private func auditIfRequested(_ app: XCUIApplication) throws {
        let evidence = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        evidence.name = "readability-state"; evidence.lifetime = .keepAlways; add(evidence)
        let auditMode = ProcessInfo.processInfo.environment["MERGE_ACCESSIBILITY_AUDIT"]
        guard auditMode == "1" || auditMode == "all" else { return }
        let previousContinuation = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previousContinuation }
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "accessibility-system-state"; screenshot.lifetime = .keepAlways; add(screenshot)
        let metadata = XCTAttachment(string: "window=\(app.windows.firstMatch.frame)\n\(app.debugDescription)")
        metadata.name = "accessibility-hierarchy"; metadata.lifetime = .keepAlways; add(metadata)
        if #available(iOS 17.0, *) {
            let auditTypes: XCUIAccessibilityAuditType = auditMode == "all" ? .all
                : [.sufficientElementDescription, .trait, .hitRegion, .textClipped]
            try app.performAccessibilityAudit(for: auditTypes) { issue in
                let detail = "\(issue.compactDescription)\n\(issue.detailedDescription)\n\(issue.element?.debugDescription ?? "No associated element")"
                print("MERGE_ACCESSIBILITY_ISSUE " + detail)
                let evidence = XCTAttachment(string: detail)
                evidence.name = "accessibility-issue-detail"; evidence.lifetime = .keepAlways; self.add(evidence)
                return false // Record every issue; do not suppress audit failures.
            }
        }
    }

}

/// Regression for the central 2D table viewport, exercised through real pinch gestures.
final class TableViewportUITests: XCTestCase {
    func testSeparation() throws { try check(route: "mergeSeparation", prefix: "separation") }
    func testAccuracy() throws { try check(route: "mergeAccuracy", prefix: "accuracy") }
    func testTwoBall() throws { try check(route: "mergeTwo", prefix: "twoBall") }
    func testThreeBall() throws { try check(route: "mergeThree", prefix: "threeBall") }
    func testKBall() throws { try check(route: "kBall", prefix: "kBall") }
    func testKick() throws { try check(route: "kick", prefix: "kick") }
    func testBank() throws { try check(route: "bankPractice", prefix: "bank") }
    func testDefense() throws { try check(route: "defensePractice", prefix: "defense") }
    func testAngle() throws { try check(route: "mergeAngle", prefix: "angleTraining") }
    func testAimPoint() throws { try check(route: "mergeAim", prefix: "aimPointTraining") }
    func testMultiBall() throws { try check(route: "multiBall", prefix: "multiBall") }
    func testSeparationPortrait() throws { try check(route: "mergeSeparation", prefix: "separation", portrait: true) }
    func testAnglePortrait() throws { try check(route: "mergeAngle", prefix: "angleTraining", portrait: true) }
    func testMultiBallPortrait() throws { try check(route: "multiBall", prefix: "multiBall", portrait: true) }

    private func check(route: String, prefix: String, portrait: Bool = false) throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore",
            "-freeLayout.ephemeral", "-trainingMerge.probe", "-3dDrag.probe", "-dailyLayout.probe",
            "-separation.fixedSeed", "-twoBall.fixedSeed", "-threeBall.fixedSeed", "-multiBall.fixedSeed",
            "-pro.route=" + route])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        app.maximizeTrainingTestWindow()
        func node(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
        func ready(_ element: XCUIElement) {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
                NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: element)], timeout: 90), .completed)
        }
        let sceneID = ["angleTraining", "aimPointTraining"].contains(prefix) ? prefix + ".scene" : "table.scene"
        func scene() throws -> [String: Any] {
            let text = try XCTUnwrap(node(sceneID).value as? String)
            return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        }
        func waitFor(_ description: String, _ condition: @escaping () -> Bool) {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: app)], timeout: 20), .completed, description)
        }
        func capture(_ name: String) throws {
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = prefix + "-" + name; shot.lifetime = .keepAlways; add(shot)
            let probe = XCTAttachment(data: try JSONSerialization.data(withJSONObject: scene(), options: .prettyPrinted), uniformTypeIdentifier: "public.json")
            probe.name = prefix + "-" + name + "-geometry"; probe.lifetime = .keepAlways; add(probe)
        }
        func tableAxisMatchesWindow() -> Bool {
            guard let data = try? scene(), let pockets = data["pockets"] as? [[String: Any]],
                  let a = pockets.first(where: { ($0["index"] as? Int) == 0 })?["screen"] as? [Double],
                  let b = pockets.first(where: { ($0["index"] as? Int) == 1 })?["screen"] as? [Double] else { return false }
            let dx = abs(b[0] - a[0]), dy = abs(b[1] - a[1])
            return portrait ? dy > max(100, dx * 10) : dx > max(100, dy * 10)
        }
        func select(_ expected: String) {
            let moreID = prefix == "multiBall" ? "freeplay.moreMenu" : prefix + (["angleTraining", "aimPointTraining"].contains(prefix) ? ".settings" : ".more")
            ready(app.buttons[moreID]); app.buttons[moreID].tap()
            let mode = node((prefix == "multiBall" ? "freeplay" : prefix) + ".cameraMode")
            ready(mode)
            if mode.value as? String != expected { mode.tap() }
            waitFor("Switch camera mode") { mode.value as? String == expected }
            let close = node(prefix == "multiBall" ? "dailyClearance.menuClose" : prefix + ".dismissMenu")
            if prefix == "multiBall", !close.exists {
                let backdrop = app.buttons["关闭菜单"].firstMatch
                ready(backdrop); backdrop.coordinate(withNormalizedOffset: .init(dx: 0.03, dy: 0.7)).tap()
            } else { ready(close); close.tap() }
            XCTAssertTrue(mode.waitForNonExistence(timeout: 5))
        }
        ready(app.buttons[prefix + ".start"])
        if prefix == "multiBall" {
            let choice = app.segmentedControls["multiBall.positionMode"].buttons["自主走位"]
            for _ in 0..<8 where !choice.isHittable { app.swipeUp() }
            ready(choice); choice.tap()
        }
        app.buttons[prefix + ".start"].tap()
        XCTAssertTrue(app.buttons[prefix + ".start"].waitForNonExistence(timeout: 180))
        // Phone pages own a landscape-right request after their first rendered frame.
        // Do not inject a competing device rotation while that entry is in flight.
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = portrait ? .portrait : .landscapeRight
        }
        waitFor("Table entry orientation has settled before menu input") {
            guard let text = node("dailyLayout.entryProbe").value as? String,
                  let snapshot = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
                  let layout = snapshot["orientation.layout"] as? [String: Any],
                  let orientation = layout["orientation"] as? Int,
                  let data = try? scene(), let view = data["readableViewport"] as? [Double], view.count == 4 else { return false }
            if UIDevice.current.userInterfaceIdiom == .phone,
               orientation != UIInterfaceOrientation.landscapeRight.rawValue { return false }
            return portrait ? (app.frame.height > app.frame.width && view[3] > view[2]) : (app.frame.width > app.frame.height && view[2] > view[3])
        }
        select("2D")
        waitFor("Measured central table") { (try? scene()["hasMeasuredStage"] as? Bool) == true }
        waitFor("2D table long axis follows window orientation", tableAxisMatchesWindow)
        let initial = try scene()
        let renderer = try XCTUnwrap(initial["rendererID"] as? String)
        let viewport = try XCTUnwrap(initial["displayedViewport"] as? [Double])
        let readable = try XCTUnwrap(initial["readableViewport"] as? [Double])
        try capture("fit")
        XCTAssertEqual(viewport.count, 4); XCTAssertEqual(readable.count, 4)
        for i in 0..<4 { XCTAssertEqual(viewport[i], readable[i], accuracy: 1, "2D must use the reserved table stage") }
        XCTAssertLessThan(viewport[2] * viewport[3], app.frame.width * app.frame.height * 0.95)
        let initialBalls = try XCTUnwrap(initial["balls"] as? [[String: Any]])
        let worlds = initialBalls.compactMap { $0["world"] as? [Double] }
        node(sceneID).pinch(withScale: 2, velocity: 1)
        waitFor("Real pinch must zoom the camera") { ((try? scene()["topDownZoom"] as? Double) ?? 0) > 1.3 }
        try capture("zoom")
        let zoomed = try scene()
        XCTAssertEqual(zoomed["rendererID"] as? String, renderer)
        let zoomedViewport = try XCTUnwrap(zoomed["displayedViewport"] as? [Double])
        for i in 0..<4 { XCTAssertEqual(zoomedViewport[i], viewport[i], accuracy: 1, "Zoom must not expand the rendering view") }
        XCTAssertEqual((zoomed["balls"] as? [[String: Any]])?.compactMap { $0["world"] as? [Double] }, worlds)
        if prefix == "separation" {
            // Pick an empty cloth point, away from the ball/pocket double-tap exclusions.
            let balls = (zoomed["balls"] as? [[String: Any]])?.compactMap { $0["screen"] as? [Double] } ?? []
            let pockets = (zoomed["pockets"] as? [[String: Any]])?.compactMap { $0["screen"] as? [Double] } ?? []
            let obstacles = balls + pockets
            let candidates = [0.25, 0.5, 0.75].flatMap { x in [0.25, 0.5, 0.75].map { y in CGPoint(x: x, y: y) } }
            func clearance(_ point: CGPoint) -> Double {
                obstacles.map { hypot(Double(point.x) * viewport[2] - $0[0], Double(point.y) * viewport[3] - $0[1]) }.min() ?? 1000
            }
            let resetPoint = try XCTUnwrap(candidates.max { clearance($0) < clearance($1) })
            XCTAssertGreaterThan(clearance(resetPoint), 50)
            node(sceneID).coordinate(withNormalizedOffset: .init(dx: resetPoint.x, dy: resetPoint.y)).doubleTap()
            waitFor("Double tap empty cloth restores fit") { abs(((try? scene()["topDownZoom"] as? Double) ?? 0) - 1) < 0.001 }
            try capture("reset")
        }
        select("3D")
        try capture("3d")
        XCTAssertEqual(try scene()["rendererID"] as? String, renderer)
        select("2D")
        waitFor("Returning to 2D preserves table long-axis orientation", tableAxisMatchesWindow)
        try capture("returned")
        let returned = try scene()
        XCTAssertEqual(returned["rendererID"] as? String, renderer)
        let returnedViewport = try XCTUnwrap(returned["displayedViewport"] as? [Double])
        for i in 0..<4 { XCTAssertEqual(returnedViewport[i], viewport[i], accuracy: 1) }
        XCTAssertEqual((returned["balls"] as? [[String: Any]])?.compactMap { $0["world"] as? [Double] }, worlds)
    }
}

extension TrainingViewMergeUITests {
    func testAccuracyLanguagesKeepFixtureAngleAndFirstAnswer() throws {
        continueAfterFailure = false
        var fixedOutcome: String?
        for (code, title, retryLabel, aim, object) in [
            ("zh-Hans", "准度练习", "重打", "瞄准线", "进球线"),
            ("zh-Hant", "準度練習", "重打", "瞄準線", "進球線"),
            ("en", "Accuracy practice", "Retry", "Aim line", "Object ball line")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral", "-app.language.v1", code,
                "-trainingMerge.probe", "-accuracy.answerReviewFixture", "-pro.route=mergeAccuracy"
            ])
            defer { app.terminate() }
            app.maximizeTrainingTestWindow()
            func element(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
            func info() throws -> [String: Any] {
                let data = try XCTUnwrap((element("accuracy.mergeState").value as? String)?.data(using: .utf8))
                return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            }
            func waitPhase(_ phase: String) throws -> [String: Any] {
                let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    (try? info()["phase"] as? String) == phase
                }, object: app)
                XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 90), .completed)
                return try info()
            }
            func evidence(_ stage: String) {
                let name = "language-accuracy-" + code + "-" + stage
                if stage == "aiming" || stage == "result" || stage == "retry" {
                    let tray = element("dailyClearance.singleRowPalette")
                    XCTAssertTrue(tray.waitForExistence(timeout: 5))
                    XCTAssertEqual(tray.label, code == "en" ? "Ball tray" : (code == "zh-Hant" ? "球列區域" : "球库区域"))
                }
                let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                screen.name = name
                screen.lifetime = .keepAlways
                add(screen)
                let tree = XCTAttachment(string: app.debugDescription)
                tree.name = name + "-tree"
                tree.lifetime = .keepAlways
                add(tree)
            }
            let start = app.buttons["accuracy.start"]
            XCTAssertTrue(start.waitForExistence(timeout: 40))
            evidence("settings")
            start.tap()
            let strike = app.buttons["accuracy.strike"]
            XCTAssertTrue(strike.waitForExistence(timeout: 90))
            let initial = try waitPhase("aiming")
            let question = try XCTUnwrap(initial["question"] as? String)
            XCTAssertEqual(initial["pocket"] as? Int, 1)
            XCTAssertEqual(initial["standardAnswer"] as? Bool, false)
            let page = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: 8))
            evidence("aiming")
            strike.tap()
            let shown = element("accuracy.result")
            XCTAssertTrue(shown.waitForExistence(timeout: 75))
            let notice = shown.label
            let answer = try waitPhase("result")
            let outcome = try XCTUnwrap(answer["outcome"] as? String)
            XCTAssertTrue(outcome.hasPrefix("完成："))
            if let fixedOutcome { XCTAssertEqual(outcome, fixedOutcome) } else { fixedOutcome = outcome }
            let angle = outcome.filter(\.isNumber)
            XCTAssertFalse(angle.isEmpty)
            XCTAssertEqual(notice, code == "en" ? "Made · \(angle)°" : (code == "zh-Hant" ? "完成 · \(angle)°" : outcome))
            XCTAssertEqual(answer["attempts"] as? Int, 1)
            XCTAssertEqual(answer["standardAnswer"] as? Bool, true)
            evidence("result")
            let retry = app.buttons["accuracy.retry"]
            XCTAssertEqual(retry.label, retryLabel)
            retry.tap()
            let again = try waitPhase("aiming")
            XCTAssertEqual(again["question"] as? String, question)
            XCTAssertEqual(again["used"] as? Int, answer["used"] as? Int)
            XCTAssertEqual(again["attempts"] as? Int, 1)
            XCTAssertEqual(again["standardAnswer"] as? Bool, false)
            evidence("retry")
            app.buttons["accuracy.more"].tap()
            XCTAssertTrue(app.buttons["accuracy.aimLine"].waitForExistence(timeout: 8))
            XCTAssertEqual(app.buttons["accuracy.aimLine"].label, aim)
            XCTAssertEqual(app.buttons["accuracy.pocketLine"].label, object)
            evidence("review-lines")
        }
    }
}
