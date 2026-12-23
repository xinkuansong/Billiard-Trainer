// Appended to OnboardingProUITests only in a disposable simulator copy.
@MainActor
extension OnboardingProUITests {
    func testMembershipCatalogTimeout() async throws {
        try await verifyCatalogFailure("Stall", messages: [
            "en": "Loading timed out. Check your connection and try again.",
            "zh-Hant": "載入逾時，請檢查網路後再試",
            "zh-Hans": "加载超时，请检查网络后重试"
        ])
    }

    func testMembershipCatalogRequestThrows() async throws {
        try await verifyCatalogFailure("Throw", messages: [
            "en": "Can’t load purchase options. Try again later.",
            "zh-Hant": "暫時無法載入購買方案，請稍後再試",
            "zh-Hans": "暂时无法加载购买方案，请稍后重试"
        ])
    }

    func testMembershipCatalogDeviceEmptyCopy() async throws {
        try await verifyCatalogFailure("Empty", messages: [
            "en": "Can’t load purchase options. Check your connection and try again.",
            "zh-Hant": "暫時無法取得購買方案，請檢查網路後再試",
            "zh-Hans": "暂时无法获取购买方案，请检查网络后重试"
        ])
    }

    private func verifyCatalogFailure(_ mode: String, messages: [String: String]) async throws {
        continueAfterFailure = false
        let session = try storeSession()
        defer {
            session.resetToDefaultState()
            session.clearTransactions()
        }
        for (code, loading, retry, reload, prefix, suffix) in [
            ("en", "Loading membership…", "Reload", "Reload membership", "Unlock Pro · ", " once"),
            ("zh-Hant", "正在載入會員商品…", "重新載入", "重新載入會員商品", "解鎖 Pro · ", " / 一次付清"),
            ("zh-Hans", "正在加载会员商品…", "重新加载", "重新加载会员商品", "解锁 Pro · ", " / 一次性")
        ] {
            let message = try XCTUnwrap(messages[code])
            let key = "catalog-" + mode.lowercased()
            let app = membershipApp(code, ["-subscription.preview", "-v53.authenticatedProfileFixture",
                                           "-catalogProbe", "-catalog" + mode])
            defer { app.terminate() }
            let bar = app.buttons["subscription.purchase"]
            let inline = app.buttons["subscription.retry"]
            let plan = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
            let error = app.staticTexts[message].firstMatch
            let start = ProcessInfo.processInfo.systemUptime
            if mode == "Stall" {
                guard bar.waitForExistence(timeout: 5) else {
                    recordMembership(app, key + "-no-bar", code)
                    return XCTFail("Missing loading bar")
                }
                recordMembership(app, key + "-waiting", code)
                XCTAssertTrue(bar.label.contains(loading), bar.label)
                XCTAssertFalse(bar.isEnabled)
                XCTAssertFalse(plan.exists)
            }
            guard inline.waitForExistence(timeout: 11) else {
                recordMembership(app, key + "-stuck", code)
                return XCTFail("Reload unavailable before the stalled response: \(code), \(mode), \(bar.label)")
            }
            if mode == "Stall" {
                XCTAssertLessThan(ProcessInfo.processInfo.systemUptime - start, 16)
            }
            revealProElement(inline, in: app, including: error)
            recordMembership(app, key + "-retry", code)
            XCTAssertTrue(error.exists && error.isHittable)
            XCTAssertGreaterThanOrEqual(error.frame.minY, app.scrollViews["subscription.scroll"].firstMatch.frame.minY)
            XCTAssertLessThanOrEqual(error.frame.maxY, inline.frame.minY)
            XCTAssertLessThanOrEqual(inline.frame.maxY, bar.frame.minY)
            XCTAssertEqual(inline.label, retry)
            XCTAssertTrue(inline.isHittable && inline.isEnabled)
            XCTAssertTrue(bar.isEnabled && bar.isHittable)
            guard bar.label == reload, !plan.exists else { return XCTFail("Unexpected purchase action") }
            XCTAssertTrue(session.allTransactions().isEmpty)
            (code == "zh-Hant" || mode == "Throw" ? inline : bar).tap()
            let offer = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "enabled == true AND label BEGINSWITH %@ AND label ENDSWITH %@", prefix, suffix),
                object: bar)
            await fulfillment(of: [offer], timeout: 12)
            revealProElement(plan, in: app)
            XCTAssertTrue(plan.exists && plan.isSelected)
            let price = String(bar.label.dropFirst(prefix.count).dropLast(suffix.count))
            XCTAssertTrue(price.contains(where: { $0.isNumber }) && plan.label.contains(price))
            XCTAssertFalse(error.exists || inline.exists)
            recordMembership(app, key + "-offer", code)
            XCTAssertTrue(session.allTransactions().isEmpty)
        }
    }
}
