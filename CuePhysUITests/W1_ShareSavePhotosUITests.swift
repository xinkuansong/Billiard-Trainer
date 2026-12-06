import XCTest

/// W1 / 问题集合_v9：训练分享「保存相册」模拟器冒烟（完整路径截图落盘）。
///
/// W1 返工第 1 轮：跑之前须 `simctl privacy reset photos-add`（禁止 grant 预授权），
/// 走真实 TCC 弹框路径——弹框出现、点「允许」、关闭分享页，全程不崩。
final class W1_ShareSavePhotosUITests: XCTestCase {
    var app: XCUIApplication!
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-v51.activeTraining"])
    }

    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let att = XCTAttachment(screenshot: shot)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
    }

    @discardableResult
    private func tapLabel(_ label: String, timeout: TimeInterval = 6) -> Bool {
        let button = app.buttons[label]
        if button.waitForExistence(timeout: timeout) {
            button.tap()
            return true
        }
        // Some chrome exposes the label on staticTexts / otherElements.
        let text = app.staticTexts[label]
        if text.waitForExistence(timeout: 1) {
            text.tap()
            return true
        }
        return false
    }

    func testW1_saveShareCardToPhotos_dismissesAfterSaving() throws {
        let timer = app.buttons["activeTraining.timerToggle"]
        XCTAssertTrue(timer.waitForExistence(timeout: 12))
        let end = app.buttons["activeTraining.end"]
        if end.exists { end.tap() } else {
            app.buttons["activeTraining.more"].tap()
            app.buttons["结束训练"].tap()
        }
        let confirmation = app.alerts["结束训练？"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        let confirmEnd = confirmation.buttons["结束"]
        XCTAssertTrue(confirmEnd.isHittable)
        confirmEnd.tap()
        XCTAssertTrue(confirmation.waitForNonExistence(timeout: 5), "The end confirmation must close before entering notes")
        let hideKeyboard = app.buttons["trainingNote.dismissKeyboard"]
        if hideKeyboard.waitForExistence(timeout: 3) { hideKeyboard.tap() }
        app.buttons["跳过"].tap()
        snap("w1-02-summary")

        guard tapLabel("生成分享图", timeout: 6) else {
            snap("w1-03-no-share-entry")
            XCTFail("未见生成分享图")
            return
        }
        sleep(2)
        snap("w1-04-share-sheet")

        let saveById = app.buttons["shareSaveToPhotos"]
        let saveByLabel = app.buttons["保存相册"]
        if saveById.waitForExistence(timeout: 4), saveById.isHittable {
            saveById.tap()
        } else if saveByLabel.waitForExistence(timeout: 2), saveByLabel.isHittable {
            saveByLabel.tap()
        } else if saveById.exists {
            saveById.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else {
            snap("w1-05-no-save-button")
            XCTFail("未见保存相册按钮")
            return
        }

        // Observe saving, permission feedback, or return to the summary.
        usleep(400_000)
        snap("w1-06-saving-or-feedback")

        let summaryShareButton = app.buttons["生成分享图"]
        func returnedToSummary() -> Bool {
            !saveById.exists && summaryShareButton.exists && summaryShareButton.isHittable
        }
        let saveFailAlert = app.alerts["保存失败"]

        var sawDismissal = false
        var sawFailAlert = false
        var sawSystemAlert = false

        // The TCC photo prompt is hosted by SpringBoard, not the app.
        func systemPhotoAlert() -> XCUIElement? {
            for host: XCUIApplication in [springboard, app] {
                let alert = host.alerts.firstMatch
                if alert.exists,
                   alert.label.contains("照片") || alert.label.contains("相册")
                    || alert.buttons["允许添加照片"].exists
                    || alert.buttons["允许"].exists
                    || alert.buttons["好"].exists {
                    return alert
                }
            }
            return nil
        }

        var permissionAlert: XCUIElement?
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if returnedToSummary() { sawDismissal = true; break }
            if saveFailAlert.exists { sawFailAlert = true; break }
            if let alert = systemPhotoAlert() {
                sawSystemAlert = true
                permissionAlert = alert
                break
            }
            usleep(200_000)
        }

        // App must still be alive at this point (the pre-fix crash was an
        // immediate TCC kill on requestAuthorization).
        XCTAssertEqual(app.state, .runningForeground, "点保存后 App 不得被 TCC 强杀")

        if sawSystemAlert, let alert = permissionAlert {
            snap("w1-07-permission-alert")
            let allowButtons = ["允许添加照片", "允许", "好", "Allow Adding Photos", "Allow", "OK"]
            for title in allowButtons where alert.buttons[title].exists {
                alert.buttons[title].tap()
                break
            }
            // Saving must finish before the share sheet closes.
            let dismissDeadline = Date().addingTimeInterval(8)
            while Date() < dismissDeadline {
                if returnedToSummary() {
                    sawDismissal = true
                    snap("w1-08-dismissed-after-permission")
                    break
                }
                if saveFailAlert.exists {
                    sawFailAlert = true
                    snap("w1-08-fail-alert-after-permission")
                    break
                }
                usleep(100_000)
            }
            XCTAssertTrue(
                sawDismissal || sawFailAlert,
                "点「允许」后应关闭分享页或出现保存失败 alert"
            )
        }

        snap("w1-09-final")
        XCTAssertEqual(app.state, .runningForeground, "保存流程结束后 App 仍应存活")
        XCTAssertTrue(
            sawDismissal,
            "允许保存后必须关闭分享页并返回训练总结；保存中、权限提示或失败弹框均不算保存成功"
        )
    }
}

/// Uses in-memory training fixtures and the real share sheet from both entries.
final class TrainingShareFlowUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func launch(_ route: String, largeText: Bool = false) -> XCUIApplication {
        var arguments = ["-v50.inMemoryStore", route,
                         ProcessInfo.processInfo.environment["CUEPHYS_SHARE_DARK"] == "1" ? "-v49.forceDark" : "-v49.forceLight"]
        if largeText {
            arguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        return XCUIApplication.launchClean(extraArgs: arguments)
    }

    private func capture(_ name: String) {
        let title = XCUIApplication().navigationBars.staticTexts["分享训练"].firstMatch
        let visibleTitle = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            title.exists && title.frame.height >= 17 && title.frame.width >= 60
        }, object: title)
        XCTAssertEqual(XCTWaiter.wait(for: [visibleTitle], timeout: 5), .completed,
                       "Share navigation title must have a visible frame before capture")
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = name; image.lifetime = .keepAlways; add(image)
    }

    private func openCurrentShare(_ app: XCUIApplication) {
        XCTAssertTrue(app.buttons["activeTraining.timerToggle"].waitForExistence(timeout: 12))
        let end = app.buttons["activeTraining.end"]
        if end.exists { end.tap() } else {
            app.buttons["activeTraining.more"].tap(); app.buttons["结束训练"].tap()
        }
        let confirmation = app.alerts["结束训练？"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        let confirmEnd = confirmation.buttons["结束"]
        XCTAssertTrue(confirmEnd.isHittable)
        confirmEnd.tap()
        XCTAssertTrue(confirmation.waitForNonExistence(timeout: 5), "The end confirmation must close before entering notes")
        let keyboard = app.buttons["trainingNote.dismissKeyboard"]
        if keyboard.waitForExistence(timeout: 3) { keyboard.tap() }
        app.buttons["跳过"].tap()
        let share = app.buttons["生成分享图"]
        XCTAssertTrue(share.waitForExistence(timeout: 8)); share.tap()
        XCTAssertTrue(app.buttons["shareSaveToPhotos"].waitForExistence(timeout: 8))
    }

    private func openHistoryShare(_ app: XCUIApplication) {
        let more = app.buttons["更多操作"]
        XCTAssertTrue(more.waitForExistence(timeout: 12)); more.tap()
        let share = app.buttons["生成分享图"]
        XCTAssertTrue(share.waitForExistence(timeout: 5)); share.tap()
        XCTAssertTrue(app.buttons["shareSaveToPhotos"].waitForExistence(timeout: 8))
    }

    private func reveal(_ id: String, app: XCUIApplication) -> XCUIElement {
        let button = app.buttons[id]
        let panel = app.scrollViews["shareControls"]
        for _ in 0..<8 {
            if button.exists && button.isHittable { return button }
            panel.swipeUp()
        }
        XCTFail("Share control not reachable: " + id)
        return button
    }

    private func assertWeChatUnavailable(_ id: String, app: XCUIApplication) {
        reveal(id, app: app).tap()
        let alert = app.alerts["分享提示"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts.containing(NSPredicate(format: "label CONTAINS '未安装微信'")).firstMatch.exists)
        XCTAssertFalse(XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch.exists,
                       "WeChat sharing must not request photo access")
        alert.buttons["确定"].tap()
        XCTAssertTrue(reveal(id, app: app).isEnabled)
    }

    func testCurrentTrainingShareChoicesAndRepeatAfterUnavailable() {
        let app = launch("-v51.activeTraining")
        openCurrentShare(app)
        capture("current-paper-default")
        for label in ["浅色", "炭灰", "黑白", "暗夜蓝", "深紫"] {
            XCTAssertTrue(app.buttons[label].isHittable, "Theme label must fit")
        }
        assertWeChatUnavailable("shareWeChatFriend", app: app)
        assertWeChatUnavailable("shareWeChatTimeline", app: app)
        app.buttons["暗夜蓝"].tap()
        app.buttons["圆角字体"].tap()
        app.buttons["隐藏成功率"].tap()
        XCTAssertEqual(app.buttons["隐藏成功率"].value as? String, "已开启")
        let preview = app.scrollViews["sharePreview"]
        preview.swipeUp()
        capture("current-night-rounded-footer")
        assertWeChatUnavailable("shareWeChatFriend", app: app)
        app.buttons["返回"].tap()
        XCTAssertTrue(app.buttons["生成分享图"].waitForExistence(timeout: 5))
    }

    func testHistoryShareUsesPersistedStatisticsAndReturns() {
        let app = launch("-v54.historySource=official")
        openHistoryShare(app)
        let preview = app.scrollViews["sharePreview"]
        XCTAssertTrue(preview.staticTexts["38"].firstMatch.exists)
        XCTAssertTrue(preview.staticTexts["70%"].firstMatch.exists)
        XCTAssertTrue(preview.staticTexts["7/10"].firstMatch.exists)
        capture("history-paper-default")
        assertWeChatUnavailable("shareWeChatTimeline", app: app)
        capture("history-after-alert")
        app.buttons["返回"].tap()
        XCTAssertTrue(app.buttons["更多操作"].waitForExistence(timeout: 5))
    }

    func testLargeTextKeepsPreviewAndAllExportActionsReachable() {
        let app = launch("-v54.historySource=official", largeText: true)
        openHistoryShare(app)
        let preview = app.scrollViews["sharePreview"]
        XCTAssertGreaterThan(preview.frame.height, 80)
        capture("large-text-controls-top")
        assertWeChatUnavailable("shareWeChatFriend", app: app)
        assertWeChatUnavailable("shareWeChatTimeline", app: app)
        XCTAssertTrue(reveal("shareSaveToPhotos", app: app).isEnabled)
        capture("large-text-actions")
        app.buttons["返回"].tap()
    }
}
