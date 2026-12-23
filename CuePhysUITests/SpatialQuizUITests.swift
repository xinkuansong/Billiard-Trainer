import XCTest
import UIKit

final class SpatialQuizUITests: XCTestCase {
    private var app:XCUIApplication!
    private var recordsV79SideCamera = false
    override func setUp() { continueAfterFailure=false }
    override func tearDown() { app?.terminate();XCUIDevice.shared.orientation = .portrait }
    private func element(_ id:String)->XCUIElement { app.descendants(matching:.any).matching(identifier:id).firstMatch }
    private func ready(_ e:XCUIElement) {
        // Avoid repeated full AX descriptions during the shot animation on iOS 17.
        let target = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            e.exists && e.isEnabled && !e.frame.isEmpty && e.isHittable
        }, object: app)
        let result = XCTWaiter.wait(for: [target], timeout: 60)
        XCTAssertEqual(result, .completed, e.debugDescription)
    }
    private func probe(_ id:String)->[String:Any] {
        let text=element(id == "masseJump" ? id+".previewProbe" : id+".probe").value as? String ?? "{}"
        return (try? JSONSerialization.jsonObject(with:Data(text.utf8))) as? [String:Any] ?? [:]
    }
    private func renderer()->[String:Any] {
        let text=element("table.scene").value as? String ?? "{}"
        return (try? JSONSerialization.jsonObject(with:Data(text.utf8))) as? [String:Any] ?? [:]
    }
    private func wait(_ id:String,_ condition:@escaping ([String:Any])->Bool) {
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in condition(self.probe(id)) },object:app)],timeout:90),.completed,probe(id).description)
    }
    private func capture(_ name:String) {
        let a=XCTAttachment(screenshot:XCUIScreen.main.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)
        let camera=element("v63.cameraDiagnostics"),state=element(name.hasPrefix("masse") ? "massePractice.probe" : "jumpPractice.probe")
        let diagnostics=(camera.exists ? camera.value as? String ?? "" : "settings: no scene")+"\n"+(state.exists ? state.value as? String ?? "" : "")
        let d=XCTAttachment(string:diagnostics);d.name=name+"-diagnostics";d.lifetime = .keepAlways;add(d)
        if element("table.scene").exists {
            let r=XCTAttachment(string:element("table.scene").value as? String ?? "")
            r.name=name+"-renderer";r.lifetime = .keepAlways;add(r)
        }
    }
    private func settled(_ id:String) {
        var previous:[CGRect]=[],since=Date()
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in
            let frames=[self.app.windows.firstMatch.frame]+["elevation","strike","replay","retry"].map { self.element(id+"."+$0).frame }
            guard !frames.contains(where: \.isEmpty) else { return false }
            if frames != previous { previous=frames;since=Date();return false }
            return Date().timeIntervalSince(since)>=1
        },object:app)],timeout:30),.completed)
    }
    private func camera(_ mode:String) {
        let value=element("v63.cameraDiagnostics")
        var observed="missing camera"
        // A predicate on XCUIElement asks XCTest to dump the whole hierarchy on
        // every unsuccessful poll. iOS17's runtime-log callback can crash under
        // that volume. Read only the diagnostic value, retaining the same checks.
        let result=XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in
            observed=value.value as? String ?? "missing camera"
            return observed.contains("twoViewMode="+mode) && observed.contains("twoViewMoving=false")
        },object:app)],timeout:40)
        if result != .completed { capture("camera-"+mode+"-failed") }
        XCTAssertEqual(result,.completed,observed)
    }
    private func open(_ title:String,id:String,reference:Bool,miss:Bool=false,search:Bool=true,premium:Bool=true,benchmark:String?=nil,extra:[String]=[],language:SpatialCopy?=nil,beforeStart:(()->Void)?=nil) {
        app=XCUIApplication()
        app.launchEnvironment["SPATIAL_TEST_SESSION"]=UUID().uuidString
        app.launchArguments=["-hasCompletedOnboarding","YES","-firstRun.profileFlow.v1","completed","-v50.inMemoryStore",
            "-freeLayout.ephemeral",premium ? "-forcePremium" : "-forceNonPremium","-spatialQuiz.probe"]
        // Language checks read the exercise probe. Avoid serializing unrelated camera and drag
        // diagnostics on each accessibility query, especially on iOS 17.
        if language == nil { app.launchArguments += ["-v63.cameraDiagnostics", "-3dDrag.probe"] }
        app.launchArguments += extra
        if let benchmark { app.launchEnvironment["SPATIAL_BENCHMARK_MODE"]=benchmark }
        if reference { app.launchArguments.append("-spatialQuiz.referenceInput") }
        if miss { app.launchArguments.append("-spatialQuiz.missInput") }
        app.launch()
        let system = XCUIApplication(bundleIdentifier:"com.apple.springboard")
        let later = system.alerts.buttons["以后"]
        if later.waitForExistence(timeout:2) { later.tap() }
        if let language { spatialTab(language.text("练习", "練習", "Practice")) }
        else { app.switchTab(.angle) }
        if search {
            let field=app.textFields["librarySearchField"];ready(field);field.tap();field.typeText(title)
        } else {
            let advanced=app.buttons["angleHomeTab_进阶"];ready(advanced);advanced.tap()
            // The ordered advanced grid can put the later answer cards below the viewport.
            for _ in 0..<4 {
                if app.buttons[title].exists && app.buttons[title].isHittable { break }
                app.swipeUp()
            }
        }
        ready(app.buttons[title])
        if let language {
            XCTAssertTrue(app.buttons[title].label.contains(language.title(id)), app.buttons[title].label)
        }
        app.buttons[title].tap()
        if id != "masseJump" {
            ready(element(id+".start"));capture(id+"-settings-before-start")
            beforeStart?();element(id+".start").tap()
            wait(id) { $0["phase"] as? String == "aiming" && $0["profile"] as? String == "R" }
        } else { wait(id) { $0["ready"] as? Bool == true } }
        ready(element(id+".elevation"));ready(element(id+".strike"))
        settled(id)
    }
    private func menu(_ id:String,_ item:String) {
        let scroll=app.scrollViews["dailyClearance.menuScroll"]
        if !scroll.exists {
            let more=element(id+".more");ready(more)
            more.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5)).tap()
        }
        XCTAssertTrue(scroll.waitForExistence(timeout:10),app.debugDescription)
        reveal(item).tap()
    }
    private func reveal(_ id:String)->XCUIElement {
        let value=element(id),scroll=app.scrollViews["dailyClearance.menuScroll"]
        for _ in 0..<7 { if value.isHittable { break };scroll.swipeUp() }
        ready(value);return value
    }
    private func cameraEye()->[Double] {
        let text=element("v63.cameraDiagnostics").value as? String ?? ""
        if recordsV79SideCamera {
            let attachment=XCTAttachment(string:text)
            attachment.name="v79-side-eye-read";attachment.lifetime = .keepAlways;add(attachment)
        }
        return ["twoViewEyeX","twoViewEyeY","twoViewEyeZ"].map { key in
            text.split(separator:" ").first(where:{$0.hasPrefix(key+"=")}).flatMap { Double($0.dropFirst(key.count+1)) } ?? .nan
        }
    }
    private func sideSwipe() {
        let scene=element("table.scene")
        scene.coordinate(withNormalizedOffset:.init(dx:0.40,dy:0.30)).press(forDuration:0.1,
            thenDragTo:scene.coordinate(withNormalizedOffset:.init(dx:0.57,dy:0.30)))
    }
    func testV82ThreeSpatialPagesContinuousRulerInBothAimViews() throws {
        for (title,id) in [("扎杆与跳球","masseJump"),("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:false,search:false,extra:["-masseJump.probe"])
            for view in ["thirdPerson","firstPerson"] {
                let button=element("shotCamera."+view);ready(button);button.tap();camera(view)
                let direction=element(id+".aimWheel");ready(direction)
                let initial=try XCTUnwrap(probe(id)["yaw"] as? Double), before=cameraEye()
                let start=direction.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.65))
                let end=direction.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.35))
                start.press(forDuration:0.1,thenDragTo:end,withVelocity:.init(rawValue:15),thenHoldForDuration:0.1)
                wait(id) { $0["yaw"] as? Double != initial }
                condition("Along-cue camera must follow the ruler") { zip(self.cameraEye(),before).contains { abs($0-$1)>0.00001 } }
                capture("v82-"+id+"-"+view+"-forward")
                let forward=try XCTUnwrap(probe(id)["yaw"] as? Double)
                end.press(forDuration:0.1,thenDragTo:start,withVelocity:.init(rawValue:120),thenHoldForDuration:0.1)
                wait(id) { $0["yaw"] as? Double != forward }
                capture("v82-"+id+"-"+view+"-reverse")
            }
            app.terminate()
        }
    }

    func testThreeSpatialPagesDragOnlyObservesAndRulerKeepsSideCamera() throws {
        recordsV79SideCamera=true
        defer { recordsV79SideCamera=false }
        for (title,id) in [("扎杆与跳球","masseJump"),("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:false,search:false,extra:["-masseJump.probe","-v67.cameraBaseline","-v74.cameraTiming"])
            let input=XCTAttachment(string:probe(id).description+"\n"+renderer().description)
            input.name="v79-side-input-"+id;input.lifetime = .keepAlways;add(input)
            if id == "massePractice" { XCTAssertEqual(probe(id)["elevation"] as? Double,25) }
            if id == "jumpPractice" { XCTAssertEqual(probe(id)["elevation"] as? Double,45) }
            camera("thirdPerson")
            let cameraText=try XCTUnwrap(element("v63.cameraDiagnostics").value as? String)
            let encoded=try XCTUnwrap(cameraText.split(separator:" ").first { $0.hasPrefix("v67Baseline=") })
            let data=try XCTUnwrap(Data(base64Encoded:String(encoded.dropFirst("v67Baseline=".count))))
            let baseline=try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
            let p01=try XCTUnwrap(baseline["p01"] as? [String:Any])
            let actual=try XCTUnwrap(p01["state"] as? [String:Any])
            XCTAssertEqual(actual["view"] as? String,"thirdPerson","A remembered lastAimView is not the active view")
            let yaw=try XCTUnwrap(probe(id)["yaw"] as? Double), before=cameraEye()
            sideSwipe()
            condition("Scene drag must change the third-person eye") { zip(self.cameraEye(),before).contains { abs($0-$1)>0.0001 } }
            XCTAssertEqual(probe(id)["yaw"] as? Double,yaw)
            let observed=cameraEye(),direction=element(id+".aimWheel");ready(direction)
            direction.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.6)).press(forDuration:0.1,
                thenDragTo:direction.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.4)))
            wait(id) { $0["yaw"] as? Double != yaw }
            for (a,b) in zip(cameraEye(),observed) { XCTAssertEqual(a,b,accuracy:0.001) }
            capture(id+"-side-observation-ruler")
            app.terminate()
        }
    }
    func testBothFormalPagesControlsCameraAndSettingsCancel() throws {
        for (title,id) in [("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:false)
            let original=probe(id),question=try XCTUnwrap(original["question"] as? String)
            let host=try XCTUnwrap(renderer()["rendererID"] as? String)
            XCTAssertEqual(app.descendants(matching:.any).matching(identifier:"table.scene").count,1)
            let balls=try XCTUnwrap(renderer()["balls"] as? [[String:Any]])
            XCTAssertEqual(balls.count,3);XCTAssertTrue(balls.allSatisfy { $0["draggable"] as? Bool == false })
            XCTAssertEqual(original["recipe"] as? String,"liveReference");XCTAssertEqual(original["p01"] as? Bool,true)
            XCTAssertEqual(original["attempts"] as? Int,0);XCTAssertEqual(original["unlocked"] as? Bool,false)
            XCTAssertFalse(element(id+".retry").isEnabled);XCTAssertFalse(element(id+".replay").isEnabled)
            XCTAssertFalse(element("break.entry").exists)
            let direction=element(id+".aimWheel");ready(direction)
            direction.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.7)).press(forDuration:0.1,thenDragTo:direction.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.3)))
            wait(id) { $0["yaw"] as? Double != original["yaw"] as? Double }
            let power=element("shotStage.powerBar");ready(power)
            power.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.65)).press(forDuration:0.1,thenDragTo:power.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.35)))
            wait(id) { $0["speed"] as? Double != original["speed"] as? Double }
            let spin=element("shotStage.spinEntry");ready(spin);spin.tap()
            let disc=element("spinPad.disc");ready(disc)
            disc.coordinate(withNormalizedOffset:.init(dx:0.58,dy:0.42)).tap()
            wait(id) { abs($0["spinX"] as? Double ?? 0)+abs($0["spinY"] as? Double ?? 0)>0.01 }
            capture(id+"-spin-input")
            app.buttons["关闭打点"].coordinate(withNormalizedOffset:.init(dx:0.05,dy:0.05)).tap()
            XCTAssertTrue(disc.waitForNonExistence(timeout:5))
            let wheel=element(id+".elevation")
            XCTAssertGreaterThan(wheel.frame.width,wheel.frame.height)
            XCTAssertGreaterThanOrEqual(wheel.frame.minX,element(id+".replay").frame.maxX-1)
            let elevation=try XCTUnwrap(original["elevation"] as? Double)
            wheel.coordinate(withNormalizedOffset:.init(dx:0.2,dy:0.5)).press(forDuration:0.05,thenDragTo:wheel.coordinate(withNormalizedOffset:.init(dx:0.8,dy:0.5)))
            wait(id) { ($0["elevation"] as? Double ?? 0)>elevation }
            capture(id+"-four-input-layout")
            ready(element("shotCamera.firstPerson"));element("shotCamera.firstPerson").tap();camera("firstPerson");capture(id+"-first-person")
            ready(element("shotCamera.thirdPerson"));element("shotCamera.thirdPerson").tap();camera("thirdPerson")
            ready(element("shotCamera.temporaryTopDown"));element("shotCamera.temporaryTopDown").tap()
            wait(id) { $0["topDown"] as? Bool == true };capture(id+"-read-only-overhead")
            XCTAssertFalse(element(id+".strike").isEnabled)
            element("shotCamera.temporaryTopDown").tap();wait(id) { $0["topDown"] as? Bool == false }
            XCTAssertEqual(renderer()["rendererID"] as? String,host)
            menu(id,id+".settings");ready(element("training.settingsCancel"));capture(id+"-settings-return")
            element("training.settingsCancel").tap();ready(element(id+".elevation"))
            XCTAssertEqual(probe(id)["question"] as? String,question)
            XCTAssertEqual(probe(id)["attempts"] as? Int,0)
            element("shotCamera.firstPerson").tap();camera("firstPerson")
            ready(element(id+".back"));element(id+".back").tap()
            ready(app.buttons[title]);app.buttons[title].tap()
            wait(id) { $0["phase"] as? String == "aiming" }
            ready(element(id+".elevation"));settled(id);camera("thirdPerson")
            XCTAssertEqual(probe(id)["question"] as? String,question)
            capture(id+"-reentry-default-third-person")
            let resumed=probe(id)
            XCUIDevice.shared.press(.home);app.activate();ready(element(id+".elevation"));settled(id)
            XCTAssertEqual(probe(id)["question"] as? String,question)
            XCTAssertEqual(probe(id)["elevation"] as? Double,resumed["elevation"] as? Double)
            if UIDevice.current.userInterfaceIdiom == .pad {
                for orientation in [UIDeviceOrientation.landscapeLeft,.portrait] {
                    XCUIDevice.shared.orientation=orientation
                    ready(element(id+".strike"));ready(element(id+".elevation"))
                    settled(id)
                    capture(id+"-pad-\(orientation.rawValue)")
                    XCTAssertEqual(probe(id)["question"] as? String,question)
                }
            }
            app.terminate()
        }
    }
    func testBothPagesSuccessfulStrokeReplayDemoAndRetry() throws {
        for (title,id) in [("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            // Keep the camera/UI fixture stable as the production bank expands.
            open(title,id:id,reference:true,benchmark:id)
            capture(id+"-reference-input-before-stroke")
            element(id+".strike").tap()
            wait(id) { $0["phase"] as? String == "result" && $0["activity"] as? String == "idle" }
            let result=probe(id),latest=try XCTUnwrap(result["latest"] as? String)
            XCTAssertEqual(result["successes"] as? Int,1);XCTAssertEqual(result["unlocked"] as? Bool,true)
            XCTAssertEqual(element(id+".result").label,"成功")
            capture(id+"-success-result")
            ready(element("shotCamera.firstPerson"));element("shotCamera.firstPerson").tap();camera("firstPerson")
            capture(id+"-before-demo-first-person")
            menu(id,id+".lastShot");reveal(id+".slow").tap()
            element(id+".more").coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5)).tap()
            ready(element(id+".demonstration"));element(id+".demonstration").tap()
            wait(id) { $0["activity"] as? String == "demonstrating" };camera("thirdPerson")
            let demoEye=cameraEye(),demoInput=probe(id)
            sideSwipe()
            condition("Demonstration must allow side observation") { zip(self.cameraEye(),demoEye).contains { abs($0-$1)>0.0001 } }
            for key in ["yaw","speed","spinX","spinY","elevation"] { XCTAssertEqual(probe(id)[key] as? Double,demoInput[key] as? Double,key) }
            capture(id+"-read-only-demonstration")
            XCTAssertFalse(element(id+".elevation").isEnabled)
            ready(element(id+".strike"));element(id+".strike").tap()
            wait(id) { $0["activity"] as? String == "idle" }
            XCTAssertEqual(probe(id)["latest"] as? String,latest)
            camera("firstPerson")
            menu(id,id+".lastShot");reveal(id+".playerReplay").tap()
            wait(id) { $0["activity"] as? String == "replaying" }
            element(id+".strike").tap();wait(id) { $0["activity"] as? String == "idle" }
            ready(element(id+".retry"));element(id+".retry").tap()
            wait(id) { $0["phase"] as? String == "aiming" }
            XCTAssertEqual(probe(id)["attempts"] as? Int,1);XCTAssertEqual(probe(id)["latest"] as? String,latest)
            capture(id+"-retry-player-input-restored")
            app.terminate()
        }
    }
    func testBothPagesCurrentAimCloseupOnlyDuringDirectionGesture() throws {
        for (title,id,mode) in [("扎杆练习","massePractice","masse"),("跳球练习","jumpPractice","jump")] {
            open(title,id:id,reference:false,search:false,benchmark:mode)
            let original=probe(id)
            // Deterministic frozen board, normal public initial direction toward
            // target. No answer input or injected loupe is used.
            func setCloseup(_ enabled:Bool) {
                let more=element(id+".more");ready(more)
                more.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5)).tap()
                let toggle=reveal("menu.aimCloseup")
                if (toggle.value as? String == "已选") != enabled { toggle.tap() }
                XCTAssertEqual(toggle.value as? String,enabled ? "已选":"未选")
                more.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5)).tap()
            }
            for enabled in [true,false] {
                setCloseup(enabled)
                XCTAssertFalse(element("aimCloseup.hud").exists)
                let wheel=element(id+".aimWheel");ready(wheel)
                FileHandle.standardOutput.write(Data("SPATIAL_CLOSEUP_HOLD \(id)-\(enabled ? "enabled":"disabled")\n".utf8))
                let start=wheel.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5))
                captureStationaryAimHold(wheel, name: id + "-closeup-\(enabled)", travel: .init(dx: 0, dy: enabled ? 2 : -2))
                XCTAssertFalse(element("aimCloseup.hud").exists,"Release must hide the shared loupe")
                capture(id+"-closeup-released-\(enabled)")
            }
            setCloseup(true)
            element("shotStage.spinEntry").tap();ready(element("spinPad.disc"))
            XCTAssertFalse(element("aimCloseup.hud").exists)
            app.buttons["关闭打点"].coordinate(withNormalizedOffset:.init(dx:0.05,dy:0.05)).tap()
            XCUIDevice.shared.press(.home);app.activate();ready(element(id+".elevation"))
            XCTAssertFalse(element("aimCloseup.hud").exists)
            XCTAssertEqual(probe(id)["question"] as? String,original["question"] as? String)
            XCTAssertEqual(probe(id)["attempts"] as? Int,0)
            app.terminate()
        }
    }
    func testBothPagesThreeRealMissesUnlockOnlyOnResult() throws {
        for (title,id) in [("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:false,miss:true)
            var previous=""
            for number in 1...3 {
                ready(element(id+".strike"));element(id+".strike").tap()
                wait(id) { $0["phase"] as? String == "result" && $0["activity"] as? String == "idle" }
                let result=probe(id),latest=try XCTUnwrap(result["latest"] as? String)
                XCTAssertFalse(latest.isEmpty);XCTAssertNotEqual(latest,previous);previous=latest
                XCTAssertEqual(result["lastSucceeded"] as? Bool,false)
                XCTAssertEqual(result["attempts"] as? Int,1)
                XCTAssertEqual(result["unlocked"] as? Bool,number == 3)
                XCTAssertEqual(element(id+".demonstration").exists,number == 3,"Unlocked demonstration must be visible without a menu")
                capture(id+"-real-miss-\(number)")
                if number<3 { ready(element(id+".retry"));element(id+".retry").tap();wait(id) { $0["phase"] as? String == "aiming" } }
            }
            app.terminate()
        }
    }
    func testBothPagesKeepPersonalElevationLayoutWhenUsingDefault() throws {
        for (title,id) in [("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:false)
            let original=probe(id),question=try XCTUnwrap(original["question"] as? String)
            menu(id,"controlLayout.open")
            let key=element("freeLayout.select.shot.elevation");ready(key)
            let originalFrame=key.frame
            key.tap();ready(element("freeLayout.larger"));element("freeLayout.larger").tap()
            let editedFrame=key.frame
            XCTAssertGreaterThan(editedFrame.width,originalFrame.width)
            element("freeLayout.save").tap()
            let field=app.alerts.textFields.firstMatch;ready(field);field.tap()
            if let text=field.value as? String,!text.isEmpty,text != field.placeholderValue {
                field.typeText(String(repeating:XCUIKeyboardKey.delete.rawValue,count:text.count))
            }
            let name=title+"横尺验收";field.typeText(name);app.alerts.buttons["保存"].tap()
            ready(element(id+".elevation"));capture(id+"-personal-layout")
            menu(id,"controlLayout.open");ready(key)
            XCTAssertEqual(key.frame.width,editedFrame.width,accuracy:1)
            element("freeLayout.templates").tap();ready(element("freeLayout.defaultActions"));element("freeLayout.defaultActions").tap()
            ready(element("freeLayout.useDefault"));element("freeLayout.useDefault").tap()
            XCTAssertTrue(element("freeLayout.editor").waitForNonExistence(timeout:10))
            ready(element(id+".elevation"));capture(id+"-default-layout-restored")
            menu(id,"controlLayout.open");ready(key)
            XCTAssertEqual(key.frame.width,originalFrame.width,accuracy:1)
            element("freeLayout.templates").tap()
            let actions=app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@ AND label CONTAINS %@","freeLayout.templateActions.",name)).firstMatch
            ready(actions);actions.tap();ready(element("freeLayout.useTemplate"));element("freeLayout.useTemplate").tap()
            XCTAssertTrue(element("freeLayout.editor").waitForNonExistence(timeout:10))
            menu(id,"controlLayout.open");ready(key)
            XCTAssertEqual(key.frame.width,editedFrame.width,accuracy:1)
            element("freeLayout.cancel").tap();ready(element(id+".elevation"))
            XCTAssertEqual(probe(id)["question"] as? String,question)
            XCTAssertEqual(probe(id)["elevation"] as? Double,original["elevation"] as? Double)
            XCTAssertEqual(probe(id)["attempts"] as? Int,0)
            app.terminate()
        }
    }
    func testBothHistoriesShowFrozenFirstAnswerAfterRetryAndReentry() throws {
        for (title,id) in [("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:true,search:false)
            element(id+".strike").tap()
            wait(id) { $0["phase"] as? String == "result" && $0["activity"] as? String == "idle" }
            XCTAssertEqual(probe(id)["successes"] as? Int,1)
            ready(element(id+".retry"));element(id+".retry").tap()
            wait(id) { $0["phase"] as? String == "aiming" }
            ready(element(id+".back"));element(id+".back").tap()
            capture(id+"-history-navigation-return")
            app.switchTab(.history)
            let row=element("history."+id);ready(row)
            capture(id+"-history-first-answer")
            XCTAssertTrue(row.label.contains(title),row.debugDescription)
            XCTAssertFalse(row.label.contains("模拟练习"),row.debugDescription)
            XCTAssertTrue(row.label.contains("已练1题") && row.label.contains("成功1题"),row.label)
            app.terminate()
        }
    }

    private func condition(_ message:String,timeout:Double=30,_ body:@escaping ()->Bool) {
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in body() },object:app)],timeout:timeout),.completed,message)
    }
    private func runtime()->[String:Any] {
        let text=element("spatial.runtime").value as? String ?? "{}"
        return (try? JSONSerialization.jsonObject(with:Data(text.utf8))) as? [String:Any] ?? [:]
    }
    private func json(_ value:Any,_ name:String) throws {
        let data=try JSONSerialization.data(withJSONObject:value,options:[.prettyPrinted,.sortedKeys])
        let a=XCTAttachment(data:data,uniformTypeIdentifier:"public.json");a.name=name;a.lifetime = .keepAlways;add(a)
    }
    func testBothModesFifthAnswerQuotaAndPurchaseCancellation() throws {
        for (title,id,theme) in [("扎杆练习","massePractice","Dark"),("跳球练习","jumpPractice","Light")] {
            open(title,id:id,reference:false,miss:true,search:false,premium:false,extra:["-v54.force"+theme],beforeStart:{
                let free=self.app.buttons["解锁 Pro"];self.ready(free);free.tap()
                let close=self.element("subscription.close");self.ready(close);close.tap()
                XCTAssertTrue(self.app.staticTexts["每日 5 题"].waitForExistence(timeout: 10))
                XCTAssertFalse(self.app.buttons["15题"].exists)
                self.capture(id+"-purchase-cancel-"+theme)
            })
            XCTAssertEqual(probe(id)["quotaUsed"] as? Int,0)
            for number in 1...5 {
                ready(element(id+".strike"));element(id+".strike").tap()
                wait(id) { $0["phase"] as? String == "result" && $0["activity"] as? String == "idle" }
                XCTAssertEqual(probe(id)["attempts"] as? Int,number)
                XCTAssertEqual(probe(id)["quotaUsed"] as? Int,number)
                if number<5 { element(id+".strike").tap();wait(id) { $0["phase"] as? String == "aiming" } }
            }
            capture(id+"-fifth-result")
            XCTAssertEqual(element(id+".strike").label,"查看总结")
            element(id+".retry").tap();wait(id) { $0["phase"] as? String == "aiming" }
            element(id+".strike").tap();wait(id) { $0["phase"] as? String == "result" && $0["activity"] as? String == "idle" }
            XCTAssertEqual(probe(id)["attempts"] as? Int,5);XCTAssertEqual(probe(id)["quotaUsed"] as? Int,5)
            element(id+".strike").tap();ready(element(id+".summary"));capture(id+"-fifth-summary")
            ready(app.buttons["重新开始"]);app.buttons["重新开始"].tap()
            ready(element(id+".start"));element(id+".start").tap()
            ready(element("subscription.close"));element("subscription.close").tap()
            ready(element("training.settingsCancel"));element("training.settingsCancel").tap()
            XCTAssertEqual(probe(id)["attempts"] as? Int,5);XCTAssertEqual(probe(id)["quotaUsed"] as? Int,5)
            app.terminate()
        }
    }
    func testBothModesHighElevationReadOnlyAndRealPadResize() throws {
        XCTAssertEqual(UIDevice.current.userInterfaceIdiom,.pad)
        for (title,id) in [("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:false,search:false)
            app.maximizeTrainingTestWindow();ready(element(id+".elevation"));settled(id)
            let question=probe(id)["question"] as? String,wheel=element(id+".elevation")
            for _ in 0..<12 where (probe(id)["elevation"] as? Double ?? 0)<75 {
                wheel.coordinate(withNormalizedOffset:.init(dx:0.1,dy:0.5)).press(forDuration:0.05,
                    thenDragTo:wheel.coordinate(withNormalizedOffset:.init(dx:0.9,dy:0.5)))
            }
            XCTAssertEqual(probe(id)["elevation"] as? Double,75)
            element("shotCamera.firstPerson").tap();camera("firstPerson");capture(id+"-pad-75-first-person")
            func cameraNumber(_ key:String)->Double {
                let text=element("v63.cameraDiagnostics").value as? String ?? ""
                return text.split(separator:" ").first(where:{$0.hasPrefix(key+"=")}).flatMap { Double($0.dropFirst(key.count+1)) } ?? .nan
            }
            let eyeKeys=["twoViewEyeX","twoViewEyeY","twoViewEyeZ"],eye=eyeKeys.map(cameraNumber),fov=cameraNumber("twoViewFOV")
            element("table.scene").pinch(withScale:1.25,velocity:1)
            condition("First-person pinch must advance the shared camera") {
                zip(eyeKeys.map(cameraNumber),eye).contains { abs($0-$1)>0.0001 }
            }
            camera("firstPerson");XCTAssertEqual(cameraNumber("twoViewFOV"),fov,accuracy:0.0001)
            element("shotCamera.firstPerson").tap();camera("firstPerson")
            for axis in eye.indices { XCTAssertEqual(cameraNumber(eyeKeys[axis]),eye[axis],accuracy:0.001) }
            XCTAssertEqual(probe(id)["elevation"] as? Double,75)
            element("shotCamera.thirdPerson").tap();camera("thirdPerson")
            element("shotCamera.temporaryTopDown").tap();wait(id) { $0["topDown"] as? Bool == true }
            let before=try XCTUnwrap(renderer()["balls"] as? [[String:Any]])
            let ball=try XCTUnwrap(before.first),screen=try XCTUnwrap(ball["screen"] as? [Double])
            let origin=element("table.scene").coordinate(withNormalizedOffset:.zero)
            let location=origin.withOffset(.init(dx:screen[0],dy:screen[1]))
            location.press(forDuration:0.2,thenDragTo:location.withOffset(.init(dx:40,dy:30)))
            let after=try XCTUnwrap(renderer()["balls"] as? [[String:Any]])
            XCTAssertEqual(before.compactMap {$0["world"] as? [Double]},after.compactMap {$0["world"] as? [Double]})
            XCTAssertEqual(renderer()["grabCount"] as? Int,0)
            element("shotCamera.temporaryTopDown").tap();wait(id) { $0["topDown"] as? Bool == false }
            for orientation in [UIDeviceOrientation.portrait,.landscapeLeft] {
                XCUIDevice.shared.orientation=orientation;ready(wheel);settled(id);capture(id+"-pad-75-\(orientation.rawValue)")
            }
            func viewport()->[Double] { (element(id+".viewport").value as? String ?? "").split(separator:",").compactMap {Double($0)} }
            let window=app.windows.firstMatch,original=window.frame,content=viewport()
            let originalRender=try XCTUnwrap(renderer()["displayedViewport"] as? [Double])
            XCTAssertEqual(content.count,2)
            app.coordinate(withNormalizedOffset:.init(dx:0.985,dy:0.99)).press(forDuration:1,
                thenDragTo:app.coordinate(withNormalizedOffset:.init(dx:0.62,dy:0.72)),withVelocity:.slow,thenHoldForDuration:0.5)
            condition("Actual OS window must resize") { abs(window.frame.width-original.width)>30 || abs(window.frame.height-original.height)>30 }
            condition("Actual SwiftUI viewport must resize") {
                let v=viewport();return v.count==2 && (abs(v[0]-content[0])>30 || abs(v[1]-content[1])>30)
            }
            ready(wheel);settled(id);capture(id+"-pad-real-small-window")
            for key in ["elevation","strike","retry","replay"] { XCTAssertTrue(window.frame.contains(element(id+"."+key).frame),key) }
            XCTAssertEqual(probe(id)["elevation"] as? Double,75);XCTAssertEqual(probe(id)["question"] as? String,question)
            let smallContent=viewport(),smallWindow=window.frame
            app.maximizeTrainingTestWindow();ready(wheel);settled(id)
            capture(id+"-pad-maximized-return")
            let restoredRender=try XCTUnwrap(renderer()["displayedViewport"] as? [Double])
            try json(["originalWindow":NSCoder.string(for:original),"smallWindow":NSCoder.string(for:smallWindow),
                "restoredWindow":NSCoder.string(for:window.frame),"originalContent":content,"smallContent":smallContent,
                "restoredContent":viewport(),"originalRenderer":originalRender,"restoredRenderer":restoredRender],id+"-actual-window-cycle")
            // iPadOS may change the status-bar safe inset after maximizing. The
            // owning OS window and actual SceneKit table viewport must both restore.
            XCTAssertEqual(window.frame.width,original.width,accuracy:1)
            XCTAssertEqual(window.frame.height,original.height,accuracy:1)
            XCTAssertEqual(restoredRender.count,originalRender.count)
            for axis in originalRender.indices { XCTAssertEqual(restoredRender[axis],originalRender[axis],accuracy:1) }
            app.terminate()
        }
    }
    func testBothModesSlowReplayDemoBackgroundAndMenus() throws {
        for (title,id,theme) in [("扎杆练习","massePractice","Light"),("跳球练习","jumpPractice","Dark")] {
            open(title,id:id,reference:true,search:false,extra:["-v54.force"+theme,"-spatialQuiz.metrics","-dailyLayout.probe"])
            menu(id,"menu.tableGrid")
            // Dismiss the retained menu through its original toggle.
            element(id+".more").coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5)).tap()
            ready(element(id+".strike"));element(id+".strike").tap()
            wait(id) { $0["activity"] as? String == "playing" }
            XCTAssertFalse(element(id+".elevation").isEnabled)
            XCUIDevice.shared.press(.home);app.activate()
            wait(id) { $0["activity"] as? String == "idle" && $0["phase"] as? String == "result" }
            let first=probe(id);capture(id+"-stroke-background-return")
            menu(id,id+".lastShot");reveal(id+".slow").tap()
            element(id+".more").coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5)).tap()
            menu(id,id+".lastShot");reveal(id+".playerReplay").tap()
            wait(id) { $0["activity"] as? String == "replaying" }
            XCTAssertEqual(probe(id)["playbackSpeed"] as? Double,0.25)
            capture(id+"-quarter-speed-replay");XCUIDevice.shared.press(.home);app.activate()
            wait(id) { $0["activity"] as? String == "idle" }
            ready(element(id+".demonstration"));element(id+".demonstration").tap()
            wait(id) { $0["activity"] as? String == "demonstrating" }
            XCUIDevice.shared.press(.home);app.activate();wait(id) { $0["activity"] as? String == "idle" }
            XCTAssertEqual(probe(id)["latest"] as? String,first["latest"] as? String)
            XCTAssertEqual(probe(id)["attempts"] as? Int,1)
            ready(element(id+".back"));element(id+".back").tap()
            condition("Quiz VM and detached worker must release") { (self.runtime()["live"] as? [String])?.isEmpty == true }
            try json(runtime(),id+"-released-after-backgrounds")
            app.terminate()
        }
    }
    func testBothModesAlwaysPlayAndShowActualRoutes() throws {
        for (title,id) in [("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:true,search:false,benchmark:id) {
                let form=self.app.collectionViews.firstMatch
                form.swipeUp();form.swipeUp()
                XCTAssertFalse(self.element(id+".playsStroke").exists)
                XCTAssertFalse(self.app.staticTexts["演示"].exists)
                self.capture(id+"-settings-no-demonstration")
            }
            XCTAssertEqual(probe(id)["routeNodes"] as? Int,0)
            ready(element(id+".strike"));element(id+".strike").tap()
            wait(id) { $0["activity"] as? String == "playing" && ($0["routeNodes"] as? Int ?? 0)>0 }
            XCTAssertEqual(probe(id)["routeSolidSegments"] as? Int,1)
            XCTAssertGreaterThanOrEqual(probe(id)["routeDashedSegments"] as? Int ?? 0,2)
            capture(id+"-actual-routes-playing")
            wait(id) { $0["activity"] as? String == "idle" && $0["phase"] as? String == "result" }
            XCTAssertGreaterThan(probe(id)["routeNodes"] as? Int ?? 0,0)
            capture(id+"-actual-routes-result")
            ready(element(id+".retry"));element(id+".retry").tap()
            wait(id) { $0["phase"] as? String == "aiming" }
            XCTAssertGreaterThan(probe(id)["routeNodes"] as? Int ?? 0,0)
            capture(id+"-historical-route-retry")
            ready(element(id+".strike"));element(id+".strike").tap()
            wait(id) { $0["activity"] as? String == "idle" && $0["phase"] as? String == "result" }
            ready(element(id+".strike"));element(id+".strike").tap()
            wait(id) { $0["phase"] as? String == "aiming" && $0["questionIndex"] as? Int == 2 }
            XCTAssertEqual(probe(id)["routeNodes"] as? Int,0)
            app.terminate()
        }
    }
    func testBothModesDisplayAndLastShotMenusPreservePlayerState() throws {
        for (title,id) in [("扎杆练习","massePractice"),("跳球练习","jumpPractice")] {
            open(title,id:id,reference:true,search:false)
            let before=probe(id)
            menu(id,id+".transparency")
            let slider=app.sliders["dailyClearance.spinTransparencySlider"];ready(slider)
            for value in [0.0,1.0,0.5] {
                slider.adjust(toNormalizedSliderPosition:value)
                if value != 0.5 { XCTAssertEqual(slider.value as? String,"\(Int(value*100))%") }
            }
            element("dailyClearance.spinTransparencyDone").tap()
            let close=app.buttons["关闭打点"];ready(close)
            close.coordinate(withNormalizedOffset:.init(dx:0.05,dy:0.05)).tap()
            XCTAssertFalse(element("spinPad.disc").exists)
            for key in ["yaw","speed","spinX","spinY","elevation"] {
                XCTAssertEqual(probe(id)[key] as? Double,before[key] as? Double,key)
            }
            ready(element(id+".strike"));element(id+".strike").tap()
            wait(id) { $0["phase"] as? String == "result" && $0["activity"] as? String == "idle" }
            let latest=probe(id)["latest"] as? String
            wait(id) { ($0["routeNodes"] as? Int ?? 0)>0 }
            menu(id,id+".lastShot");reveal(id+".route").tap()
            wait(id) { $0["routeNodes"] as? Int == 0 }
            reveal(id+".route").tap();wait(id) { ($0["routeNodes"] as? Int ?? 0)>0 }
            reveal(id+".details").tap()
            let closeDetail=app.buttons["关闭上一杆详情"];ready(closeDetail)
            capture(id+"-frozen-player-details")
            closeDetail.coordinate(withNormalizedOffset:.init(dx:0.05,dy:0.05)).tap()
            XCTAssertTrue(closeDetail.waitForNonExistence(timeout:5))
            XCTAssertEqual(probe(id)["latest"] as? String,latest)
            XCTAssertEqual(probe(id)["attempts"] as? Int,1)
            menu(id,id+".lastShot");reveal(id+".normal").tap()
            XCTAssertEqual(probe(id)["playbackSpeed"] as? Double,1)
            element(id+".more").coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5)).tap()
            menu(id,id+".finish");ready(element(id+".summary"))
            XCTAssertEqual(probe(id)["attempts"] as? Int,1)
            app.terminate()
        }
    }
    func testMatchedFreeAndQuizInputRenderIdleAndRelease() throws {
        var reports:[[String:Any]]=[]
        for mode in ["masse","jump"] {
            for free in [false,true] {
                let id=free ? "masseJump" : (mode == "masse" ? "massePractice":"jumpPractice")
                let title=free ? "扎杆与跳球" : (mode == "masse" ? "扎杆练习":"跳球练习")
                open(title,id:id,reference:true,search:false,benchmark:mode,
                    extra:["-spatialQuiz.metrics","-dailyLayout.probe","-masseJump.probe","-masseJump.timing"])
                if UIDevice.current.userInterfaceIdiom == .pad {
                    XCUIDevice.shared.orientation = .landscapeLeft
                    app.maximizeTrainingTestWindow();ready(element(id+".elevation"));settled(id)
                }
                let sampledWindow=app.windows.firstMatch.frame
                condition("Renderer sleeps when stationary",timeout:60) { self.renderer()["rendererActive"] as? Bool == false }
                let baseline=runtime(),initial=probe(id),world=renderer(),began=Date()
                condition("Five-second idle sample",timeout:10) { Date().timeIntervalSince(began)>5 }
                let idle=runtime()
                func rows()->[[String:Double]] {
                    let text=element(id+".timingProbe").value as? String ?? "[]"
                    return (try? JSONSerialization.jsonObject(with:Data(text.utf8))) as? [[String:Double]] ?? []
                }
                let wheel=element(id+".elevation")
                for i in 0..<8 {
                    let count=rows().count,start=wheel.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.5))
                    start.press(forDuration:0.05,thenDragTo:start.withOffset(.init(dx:i.isMultiple(of:2) ? 8:-8,dy:0)))
                    condition("Actual post-input renderer receipt",timeout:60) { rows().count>count }
                    if free { wait(id) { $0["ready"] as? Bool == true } }
                }
                let inputRows=rows()
                let poseText=element(id+".poseTimingProbe").value as? String ?? "[]"
                let poseRows=try XCTUnwrap(JSONSerialization.jsonObject(with:Data(poseText.utf8)) as? [[String:Double]])
                XCTAssertGreaterThanOrEqual(poseRows.count,8)
                // Native touch delivery is continuous, so +/- drags need not
                // cancel bit-for-bit. Re-enter the same frozen fixture for an
                // exact matched strike; never round production input to pass.
                element(id+".back").tap();ready(app.buttons[title]);app.buttons[title].tap()
                ready(element(id+".elevation"));settled(id)
                if free { wait(id) { $0["ready"] as? Bool == true } }
                for key in ["yaw","speed","spinX","spinY","elevation"] {
                    XCTAssertEqual(try XCTUnwrap(probe(id)[key] as? Double),try XCTUnwrap(initial[key] as? Double),accuracy:0.0001,key)
                }
                element(id+".strike").tap()
                if free { wait(id) { $0["phase"] as? String == "playing" } }
                else { wait(id) { $0["activity"] as? String == "playing" || $0["phase"] as? String == "result" } }
                let loaded=runtime()
                if element(id+".strike").label == "停止" { element(id+".strike").tap() }
                ready(element(id+".back"));element(id+".back").tap()
                condition("No retained VM/worker after navigation",timeout:60) { (self.runtime()["live"] as? [String])?.isEmpty == true }
                let released=runtime()
                reports.append(["mode":mode,"page":id,"window":NSCoder.string(for:sampledWindow),
                    "input":initial,"world":world,"baseline":baseline,"idle":idle,"inputs":inputRows,"poseInputs":poseRows,"loaded":loaded,"released":released])
                try json(reports,"b5-matched-runtime-partial")
                app.terminate()
            }
        }
        try json(reports,"b5-matched-runtime-final")
    }

}

extension SpatialQuizUITests {
    private func v79SpatialStroke(_ title:String,id:String,mode:String) throws {
        open(title,id:id,reference:true,search:false,benchmark:mode,extra:["-masseJump.probe","-v67.cameraBaseline","-v79.cameraEvents"])
        ready(element("shotCamera.firstPerson"));element("shotCamera.firstPerson").tap();camera("firstPerson")
        capture("v79-"+id+"-ordinary-before")
        let before=XCTAttachment(string:probe(id).description);before.name="v79-"+id+"-input";before.lifetime = .keepAlways;add(before)
        ready(element(id+".strike"));element(id+".strike").tap()
        if id == "masseJump" {
            wait(id) { $0["phase"] as? String == "ready" && ($0["historyID"] as? String ?? "").isEmpty == false }
        } else {
            wait(id) { $0["phase"] as? String == "result" && $0["activity"] as? String == "idle" }
            XCTAssertEqual(probe(id)["attempts"] as? Int,1)
        }
        camera("thirdPerson")
        let actual = try v79CameraState(in: app)
        try attachV79CameraState(actual, name: "v79-" + id + "-actual-after")
        let p01 = try XCTUnwrap(actual["p01"] as? [String: Any])
        let state = try XCTUnwrap(p01["state"] as? [String: Any])
        capture("v79-"+id+"-ordinary-after")
        XCTAssertEqual(state["view"] as? String, "thirdPerson")
        XCTAssertEqual(actual["playerView"] as? String, "thirdPerson")
        let events = try XCTUnwrap(actual["v79CameraEvents"] as? [[String:Any]])
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events.first?["event"] as? String, "begin")
        let expectedReason = mode == "v79-firstCushion" ? "targetCushion" : mode == "v79-targetRest" ? "targetRest" : "targetPocket"
        XCTAssertEqual(events.last?["reason"] as? String, expectedReason)
        let applied = try XCTUnwrap(events.last?["appliedSimulationTimes"] as? [String:Double])
        let planned = try XCTUnwrap(events.last?["plannedSimulationTime"] as? Double)
        for target in try XCTUnwrap(events.last?["targets"] as? [String]) {
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(applied[target]), planned)
        }
        XCTAssertEqual(element("shotCamera.thirdPerson").value as? String, "已选中")
        XCTAssertEqual(element("shotCamera.firstPerson").value as? String, "未选中")
        try verifyV79PadRotationAndWindow(in: app, page: id)
        XCTAssertTrue(element(id+".retry").isEnabled)
    }
    func testV79FreeFirstCushionNativeEvent() throws { try v79SpatialStroke("扎杆与跳球",id:"masseJump",mode:"v79-firstCushion") }
    func testV79FreeTargetRestNativeEvent() throws { try v79SpatialStroke("扎杆与跳球",id:"masseJump",mode:"v79-targetRest") }
    func testV79FreeOrdinaryFirstPersonShot() throws { try v79SpatialStroke("扎杆与跳球",id:"masseJump",mode:"masse") }
    func testV79MasseOrdinaryFirstPersonShot() throws { try v79SpatialStroke("扎杆练习",id:"massePractice",mode:"masse") }
    func testV79JumpOrdinaryFirstPersonShot() throws { try v79SpatialStroke("跳球练习",id:"jumpPractice",mode:"jump") }
    func testV79FreeTemporaryEditCommitsThirdPerson() throws {
        let id="masseJump"
        open("扎杆与跳球",id:id,reference:false,search:false,extra:["-masseJump.probe"])
        ready(element("shotCamera.firstPerson"));element("shotCamera.firstPerson").tap();camera("firstPerson")
        element("shotCamera.temporaryTopDown").tap();wait(id) { $0["temporaryTopDown"] as? Bool == true }
        element("shotCamera.temporaryTopDown").tap();wait(id) { $0["temporaryTopDown"] as? Bool == false };camera("firstPerson")
        element("shotCamera.temporaryTopDown").tap();wait(id) { $0["temporaryTopDown"] as? Bool == true }
        let ball=try XCTUnwrap((renderer()["balls"] as? [[String:Any]])?.first { $0["key"] as? String == "_1" })
        XCTAssertEqual(ball["draggable"] as? Bool,true)
        let point=try XCTUnwrap(ball["screen"] as? [Double]),world=try XCTUnwrap(ball["world"] as? [Double])
        capture("v79-free-temporary-before")
        let origin=element("table.scene").coordinate(withNormalizedOffset:.zero)
        let start=origin.withOffset(.init(dx:point[0],dy:point[1]))
        start.press(forDuration:0.2,thenDragTo:start.withOffset(.init(dx:80,dy:0)))
        condition("Actual object ball position must change") {
            let changed=(self.renderer()["balls"] as? [[String:Any]])?.first { $0["key"] as? String == "_1" }
            return changed?["world"] as? [Double] != world
        }
        capture("v79-free-temporary-edited")
        element("shotCamera.temporaryTopDown").tap();wait(id) { $0["temporaryTopDown"] as? Bool == false }
        camera("thirdPerson");capture("v79-free-temporary-committed")
    }
}


extension SpatialQuizUITests {
    func testW14D01() throws {
        open("扎杆与跳球", id: "masseJump", reference: true, search: false, benchmark: "masse", extra: ["-masseJump.probe", "-v67.cameraBaseline"])
        try verifyW14Observation(app, "D01")
    }
    func testW14D02() throws {
        open("扎杆练习", id: "massePractice", reference: true, search: false, benchmark: "masse", extra: ["-masseJump.probe", "-v67.cameraBaseline"])
        try verifyW14Observation(app, "D02")
    }
    func testW14D03() throws {
        open("跳球练习", id: "jumpPractice", reference: true, search: false, benchmark: "jump", extra: ["-masseJump.probe", "-v67.cameraBaseline"])
        try verifyW14Observation(app, "D03")
    }
}

// MARK: - B5 localized presentation, using the native free table and both quiz banks.
extension SpatialQuizUITests {
    @MainActor
    func testSpatialLanguageHans() throws { try exerciseSpatialLanguage("zh-Hans") }
    @MainActor
    func testSpatialLanguageHant() throws { try exerciseSpatialLanguage("zh-Hant") }
    @MainActor
    func testSpatialLanguageEnglish() throws { try exerciseSpatialLanguage("en") }

    private struct SpatialCopy {
        let code: String
        func text(_ hans: String, _ hant: String, _ english: String) -> String {
            code == "en" ? english : code == "zh-Hant" ? hant : hans
        }
        func title(_ id: String) -> String {
            switch id {
            case "masseJump": text("扎杆与跳球", "扎桿與跳球", "Massé and jump shots")
            case "massePractice": text("扎杆练习", "扎桿練習", "Massé practice")
            default: text("跳球练习", "跳球練習", "Jump shot practice")
            }
        }
    }

    private func spatialTab(_ label: String) {
        let matches = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@", label, label))
        XCTAssertTrue(matches.firstMatch.waitForExistence(timeout: 10))
        guard let tab = matches.allElementsBoundByIndex.first(where: { $0.isHittable }) else {
            return XCTFail("Tab unavailable: \(label)")
        }
        tab.tap()
    }

    private func spatialEvidence(_ copy: SpatialCopy, _ id: String, _ stage: String) {
        let name = "language-spatial-" + id + "-" + stage + "-" + copy.code
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func spatialContains(_ text: String) {
        let match = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 5), text)
    }

    @MainActor
    private func exerciseSpatialLanguage(_ code: String) throws {
        let copy = SpatialCopy(code: code)
        for (source, id) in [("扎杆与跳球", "masseJump"), ("扎杆练习", "massePractice"), ("跳球练习", "jumpPractice")] {
            XCUIDevice.shared.orientation = .portrait
            let free = id == "masseJump"
            open(source, id: id, reference: !free, search: false, benchmark: free ? nil : id,
                 extra: ["-app.language.v1", code, "-auth.deviceGuestID", UUID().uuidString, "-v54.forceLight", "-masseJump.probe"]
                    + (free ? [] : ["-3dDrag.probe"]),
                 language: copy) {
                let hint = id == "massePractice"
                    ? copy.text("让母球沿弧线绕过黑八", "讓母球走弧線繞過 8 號球", "curve the cue ball around the 8 ball")
                    : copy.text("让母球跳起越过黑八", "讓母球跳過 8 號球", "jump the cue ball over the 8 ball")
                self.spatialContains(hint)
                self.spatialContains(copy.text("母球或黑八落袋、任意球飞出台面都算失败", "母球或 8 號球入袋，或任何球飛出檯面", "pocketing the 8 ball or driving any ball off the table"))
                XCTAssertEqual(self.element(id + ".start").label, copy.text("开始训练", "開始訓練", "Start"))
                self.spatialEvidence(copy, id, "settings")
            }
            XCTAssertEqual(element(id + ".template").label, copy.title(id))
            XCTAssertEqual(element(id + ".elevation").label, copy.text("抬杆角度", "抬桿角度", "Cue elevation"))
            XCTAssertEqual(app.buttons[id + ".retry"].label, copy.text("重打", "重打", "Retry shot"))
            XCTAssertEqual(element(id + ".replay").label, copy.text("回放", "重播", "Replay"))
            spatialEvidence(copy, id, "ready")
            if free { try verifyFreeTable(copy, id) }
            else { try verifySpatialQuiz(copy, source, id) }
            app.terminate()
        }
    }

    private func openSpatialDetails(_ copy: SpatialCopy, _ id: String) {
        menu(id, id + ".lastShot")
        let item = reveal(id + ".details")
        XCTAssertTrue(item.label.contains(copy.text("上一杆详情", "上一桿詳情", "Previous shot details")), item.label)
        item.tap()
        let close = element("scoreDetails.dismissOutside")
        ready(close)
        XCTAssertEqual(close.label, copy.text("关闭上一杆详情", "關閉上一桿詳情", "Close previous shot details"))
        spatialContains(copy.text("最高离台", "母球離檯最高點", "Peak height"))
        if id == "masseJump" {
            spatialContains(copy.text("首次落台", "母球首次落檯", "First landing"))
            spatialContains(copy.text("进袋球", "入袋球", "Pocketed"))
        } else {
            spatialContains("m/s")
            spatialContains(copy.text("打点 · 横向", "擊球點 · 水平", "Tip position · X"))
            spatialContains(copy.text("打点 · 纵向", "擊球點 · 垂直", "Tip position · Y"))
        }
        spatialEvidence(copy, id, "details")
        close.coordinate(withNormalizedOffset: .init(dx: 0.05, dy: 0.05)).tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
    }

    private func verifyFreeTable(_ copy: SpatialCopy, _ id: String) throws {
        XCTAssertEqual(element("break.entry").label, copy.text("开球", "開球", "Break"))
        let initial = try XCTUnwrap(probe(id)["onTable"] as? Int)
        element(id + ".strike").tap()
        ready(app.buttons[id + ".retry"])
        openSpatialDetails(copy, id)
        ready(app.buttons[id + ".retry"])
        app.buttons[id + ".retry"].tap()
        wait(id) { $0["onTable"] as? Int == initial && $0["phase"] as? String == "ready" }
        ready(element(id + ".strike"))
        menu(id, id + ".clear")
        let prompt = app.staticTexts[copy.text("清空桌面？", "清空檯面？", "Clear the table?")].firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 5))
        let clear = app.buttons[copy.text("清空桌面", "清空球檯", "Clear table")].firstMatch
        XCTAssertTrue(clear.isHittable)
        spatialEvidence(copy, id, "clear")
        let cancel = app.buttons[copy.text("取消", "取消", "Cancel")].firstMatch
        if cancel.exists {
            ready(cancel)
            cancel.tap()
        } else {
            // The iOS 26 landscape popover omits the cancel row. Only dismiss
            // through its system region, never by tapping the table blindly.
            let popover = app.popovers.firstMatch
            let outside = app.otherElements["PopoverDismissRegion"].firstMatch
            XCTAssertTrue(popover.exists && outside.exists)
            XCTAssertTrue(popover.frame.contains(clear.frame))
            let point = outside.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.15))
            XCTAssertFalse(popover.frame.contains(point.screenPoint))
            point.tap()
        }
        XCTAssertTrue(prompt.waitForNonExistence(timeout: 5))
        ready(element(id + ".strike"))
        XCTAssertEqual(probe(id)["onTable"] as? Int, initial)
    }

    @MainActor
    private func verifySpatialQuiz(_ copy: SpatialCopy, _ source: String, _ id: String) throws {
        let initial = probe(id)
        let question = try XCTUnwrap(initial["question"] as? String)
        XCTAssertEqual(initial["attempts"] as? Int, 0)
        XCTAssertFalse(app.buttons[id + ".retry"].isEnabled)
        element(id + ".strike").tap()
        wait(id) { $0["phase"] as? String == "result" && $0["activity"] as? String == "idle" }
        XCTAssertEqual(element(id + ".result").label, copy.text("成功", "成功", "Success"))
        let result = probe(id)
        let latest = try XCTUnwrap(result["latest"] as? String)
        XCTAssertEqual(result["successes"] as? Int, 1)
        XCTAssertEqual(result["unlocked"] as? Bool, true)
        spatialEvidence(copy, id, "result")
        try assertNoticeClearsBalls(app, id: id + ".result", name: "language-spatial-" + id + "-" + copy.code)
        openSpatialDetails(copy, id)
        ready(app.buttons[id + ".retry"])
        app.buttons[id + ".retry"].tap()
        wait(id) { $0["phase"] as? String == "aiming" }
        let restored = probe(id)
        XCTAssertEqual(restored["question"] as? String, question)
        XCTAssertEqual(restored["latest"] as? String, latest)
        XCTAssertEqual(restored["attempts"] as? Int, 1)
        XCTAssertEqual(restored["successes"] as? Int, 1)
        for key in ["speed", "yaw", "spinX", "spinY", "elevation"] {
            let original = try XCTUnwrap(initial[key] as? Double)
            XCTAssertEqual(try XCTUnwrap(restored[key] as? Double), original, accuracy: 0.000001, key)
        }
        ready(element(id + ".back"))
        element(id + ".back").tap()
        // On iPhone SE the landscape-to-portrait transition can recycle the
        // previous card in the lazy grid. Find it again in the active category.
        let advanced = app.buttons["angleHomeTab_进阶"]
        ready(advanced)
        XCTAssertTrue(advanced.isSelected)
        let card = app.buttons[source]
        for _ in 0..<8 {
            if card.exists && card.isHittable { break }
            let upward = !card.exists || card.frame.midY > app.windows.firstMatch.frame.midY
            let start = app.coordinate(withNormalizedOffset: .init(dx: 0.70, dy: upward ? 0.75 : 0.30))
            start.press(forDuration: 0.08, thenDragTo: app.coordinate(withNormalizedOffset:
                .init(dx: 0.70, dy: upward ? 0.30 : 0.75)), withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        ready(card)
        XCTAssertTrue(card.label.contains(copy.title(id)), card.label)
        spatialTab(copy.text("记录", "紀錄", "History"))
        let row = element("history." + id)
        try revealHistoryCard(row, in: app)
        let expected = copy.text("已练1题 · 成功1题 · 成功率 100.0%",
                                 "已練習 1 題 · 成功 1 題 · 成功率 100.0%",
                                 "1 question · 1 successful · Success rate 100.0%")
        let label = row.label
        XCTAssertTrue(label.contains(copy.title(id)), label)
        XCTAssertTrue(label.contains(expected), label)
        spatialEvidence(copy, id, "history")
    }
}
