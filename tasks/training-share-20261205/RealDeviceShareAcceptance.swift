import XCTest
import CryptoKit

/// Explicit, single-case physical-device acceptance. No fixtures or store resets.
final class TrainingShareRealDeviceAcceptanceTests: XCTestCase {
    private let app = XCUIApplication()
    private var env: [String: String] { ProcessInfo.processInfo.environment }

    override func setUpWithError() throws {
        continueAfterFailure = false
        #if targetEnvironment(simulator)
        throw XCTSkip("Physical-device acceptance only")
        #else
        guard env["CUEPHYS_REAL_SHARE_VALIDATION"] == "1" else {
            throw XCTSkip("Real-account acceptance must be explicitly enabled")
        }
        XCTAssertNotNil(env["CUEPHYS_EXPECTED_ACCOUNT_LABEL_SHA256"])
        app.launchArguments = []; app.launchEnvironment = [:]
        #endif
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name + "-private"; attachment.lifetime = .keepAlways; add(attachment)
    }

    private func verifyAccount() {
        app.switchTab(.profile)
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 40))
        let id = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "ID: ")).firstMatch
        XCTAssertTrue(id.waitForExistence(timeout: 15))
        let hash = SHA256.hash(data: Data(id.label.utf8)).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(hash, env["CUEPHYS_EXPECTED_ACCOUNT_LABEL_SHA256"])
        XCTAssertFalse(app.buttons["profile.login"].exists)
        capture("same-account")
        let settings = app.staticTexts["设置"]
        for _ in 0..<6 where !settings.isHittable { app.swipeUp() }
        XCTAssertTrue(settings.isHittable); settings.tap()
        let sync = app.switches["settings.cloudSync"]
        XCTAssertTrue(sync.waitForExistence(timeout: 40))
        XCTAssertEqual(sync.value as? String, env["CUEPHYS_EXPECTED_SYNC"])
        for provider in ["apple", "wechat"] {
            let binding = app.buttons["settings.bind." + provider]
            for _ in 0..<6 where !binding.isHittable { app.swipeUp() }
            XCTAssertTrue(binding.exists); XCTAssertFalse(binding.isEnabled)
            XCTAssertTrue(binding.label.contains("已绑定"))
        }
        capture("bindings-and-sync")
    }

    private func openSavedShare() {
        app.terminate(); app.launch(); app.switchTab(.history)
        XCTAssertTrue(app.staticTexts["history.monthReady"].waitForExistence(timeout: 40))
        let month = env["CUEPHYS_HISTORY_MONTH"]!
        XCTAssertTrue(app.staticTexts["history.monthReady"].label.contains(month), "Use the verified month only")
        let day = env["CUEPHYS_HISTORY_DAY"]!
        let dayButton = app.buttons.containing(.staticText, identifier: day).firstMatch
        XCTAssertTrue(dayButton.waitForExistence(timeout: 8)); XCTAssertTrue(dayButton.isHittable)
        dayButton.tap()
        let title = app.staticTexts["history.dayReady"]
        XCTAssertTrue(title.waitForExistence(timeout: 40))
        XCTAssertTrue(title.label.contains(day + "日"))
        let record = app.buttons["history.drill"].firstMatch
        for _ in 0..<6 where !record.isHittable { app.swipeUp() }
        XCTAssertTrue(record.isHittable); record.tap()
        let more = app.buttons["更多操作"]
        XCTAssertTrue(more.waitForExistence(timeout: 20)); more.tap()
        let share = app.buttons["生成分享图"]
        XCTAssertTrue(share.waitForExistence(timeout: 8)); share.tap()
        XCTAssertTrue(app.buttons["shareWeChatFriend"].waitForExistence(timeout: 8))
        capture("saved-record-share-preview")
    }

    func test01AccountAndColdLaunch() {
        app.terminate(); app.launch(); verifyAccount()
        app.terminate(); app.launch(); verifyAccount()
        print("SHARE_ACCEPTANCE accountColdLaunch=passed")
    }

    private func compose(_ id: String, marker: String) {
        openSavedShare()
        let button = app.buttons[id]
        XCTAssertTrue(button.isHittable); button.tap()
        let wx = XCUIApplication(bundleIdentifier: "com.tencent.xin")
        XCTAssertTrue(wx.wait(for: .runningForeground, timeout: 30), "WeChat must actually open")
        print("SHARE_ACCEPTANCE NEEDS_USER_" + marker)
        // A transient foreground state during the handoff is not a return.
        // Wait for the actual CuePhys action to be visible and usable again.
        let returned = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.app.state == .runningForeground && button.exists && button.isHittable && button.isEnabled
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [returned], timeout: 600), .completed,
                       "Waiting for owner to return to the usable CuePhys share page")
        XCTAssertFalse(app.alerts["分享提示"].exists)
        capture("returned-from-" + marker)
        print("SHARE_ACCEPTANCE openedAndReturned=" + marker + " deliveryRequiresOwnerReport")
    }

    func test02FriendComposeAndReturn() { compose("shareWeChatFriend", marker: "FRIEND") }
    func test03TimelineComposeAndReturn() { compose("shareWeChatTimeline", marker: "TIMELINE") }

    func test05VerifyExistingShareReturn() {
        // Resume the owner's current share page without launching or dismissing WeChat.
        let button = app.buttons["shareWeChatFriend"]
        let returned = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.app.state == .runningForeground && button.exists && button.isHittable && button.isEnabled
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [returned], timeout: 600), .completed)
        XCTAssertFalse(app.alerts["分享提示"].exists)
        capture("existing-share-return-usable")
        print("SHARE_ACCEPTANCE existingShareReturn=passed deliveryRequiresOwnerReport")
    }

    func test04SavePhotoAndColdLaunch() {
        openSavedShare()
        let save = app.buttons["shareSaveToPhotos"]
        save.tap()
        let prompt = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if prompt.waitForExistence(timeout: 3) {
            let allow = prompt.buttons.matching(NSPredicate(format: "label IN %@", ["允许添加照片", "允许", "好", "Allow Adding Photos", "Allow", "OK"])).firstMatch
            XCTAssertTrue(allow.exists); allow.tap()
        }
        XCTAssertTrue(save.waitForNonExistence(timeout: 15))
        XCTAssertFalse(app.alerts["保存失败"].exists)
        capture("photo-save-returned-to-record")
        app.terminate(); app.launch(); verifyAccount()
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(app.switches["settings.cloudSync"].waitForExistence(timeout: 30))
        print("SHARE_ACCEPTANCE photoSaveAndColdLaunch=passed")
    }
}
