import XCTest
import UIKit
import WechatOpenSDK
@testable import CuePhysWeChat

@MainActor
final class WeChatSharingTests: XCTestCase {
    private let appID = "wx661c44520e8c8063"
    private let link = "https://youbilliards.com/cuephys/wechat/"

    private func picture() throws -> WeChatShareImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let image = UIGraphicsImageRenderer(size: CGSize(width: 375, height: 2400), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 375, height: 2400))
            UIColor.green.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 375, height: 30))
            UIColor.blue.setFill()
            ctx.fill(CGRect(x: 0, y: 2370, width: 375, height: 30))
        }
        return try WeChatShareImage(image: image)
    }

    private func waitForBusy(_ session: WeChatShareSession) async {
        for _ in 0..<100 where !session.isBusy { await Task.yield() }
        XCTAssertTrue(session.isBusy)
    }

    func testLongImagePreservesFullPixelDimensionsAndSDKByteLimits() throws {
        let payload = try picture()
        let image = try XCTUnwrap(UIImage(data: payload.data)?.cgImage)
        XCTAssertEqual(image.width, 1125)
        XCTAssertEqual(image.height, 7200)
        XCTAssertLessThanOrEqual(payload.data.count, 25 * 1024 * 1024)
        let thumbnail = try XCTUnwrap(UIImage(data: payload.thumbnail)?.cgImage)
        XCTAssertEqual(thumbnail.height, 256)
        XCTAssertLessThanOrEqual(abs(Double(thumbnail.width) / Double(thumbnail.height) - 375.0 / 2400), 1.0 / 256)
        XCTAssertLessThanOrEqual(payload.thumbnail.count, 64 * 1024)
    }

    func testEmptyImageIsRejected() {
        XCTAssertThrowsError(try WeChatShareImage(image: UIImage())) {
            XCTAssertEqual($0 as? WeChatShareError, .invalidImage)
        }
    }

    func testCardTransparencySurvivesEncoding() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let source = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 5, y: 5, width: 30, height: 30))
        }
        let payload = try WeChatShareImage(image: source)
        let decoded = try XCTUnwrap(UIImage(data: payload.data)?.cgImage)
        var pixels = [UInt8](repeating: 0, count: 40 * 40 * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: 40, height: 40,
            bitsPerComponent: 8, bytesPerRow: 160, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(decoded, in: CGRect(x: 0, y: 0, width: 40, height: 40))
        XCTAssertEqual(pixels[3], 0, "The transparent corner must not become opaque black")
        XCTAssertEqual(pixels[(20 * 40 + 20) * 4 + 3], 255)
    }

    func testAcceptedRequestWaitsForActualBackgroundAndReturn() async throws {
        let session = WeChatShareSession()
        let task = Task { try await session.send { $0(true) } }
        await waitForBusy(session)
        session.becameActive() // An unrelated activation cannot finish a share.
        XCTAssertTrue(session.isBusy)
        session.enteredBackground()
        session.becameActive()
        try await task.value
        XCTAssertFalse(session.isBusy)
    }

    func testReturnBeforeSendCompletionStillWaitsForAcceptance() async throws {
        let session = WeChatShareSession()
        var completion: ((Bool) -> Void)?
        let task = Task { try await session.send { completion = $0 } }
        await waitForBusy(session)
        session.enteredBackground()
        session.becameActive()
        XCTAssertTrue(session.isBusy)
        completion?(true)
        try await task.value
        XCTAssertFalse(session.isBusy)
    }

    func testFailedLaunchReleasesRequestAndAllowsRetry() async throws {
        let session = WeChatShareSession()
        do { try await session.send { $0(false) }; XCTFail("Expected launch failure") }
        catch { XCTAssertEqual(error as? WeChatShareError, .unavailable) }
        XCTAssertFalse(session.isBusy)
        let retry = Task { try await session.send { $0(true) } }
        await waitForBusy(session)
        session.enteredBackground()
        session.becameActive()
        try await retry.value
    }

    func testConcurrentRequestIsRejectedAndCancellationReleasesSlot() async {
        let session = WeChatShareSession()
        let task = Task { try await session.send { _ in } }
        await waitForBusy(session)
        do { try await session.send { _ in XCTFail("Must not send twice") }; XCTFail("Expected busy") }
        catch { XCTAssertEqual(error as? WeChatShareError, .busy) }
        task.cancel()
        do { try await task.value; XCTFail("Expected cancellation") }
        catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertFalse(session.isBusy)
    }

    func testTimeoutAndStaleCompletionCannotAffectRetry() async throws {
        let session = WeChatShareSession()
        var oldCompletion: ((Bool) -> Void)?
        do { try await session.send(timeout: .milliseconds(10)) { oldCompletion = $0 }; XCTFail("Expected timeout") }
        catch { XCTAssertEqual(error as? WeChatShareError, .unconfirmed) }
        let retry = Task { try await session.send { $0(true) } }
        await waitForBusy(session)
        oldCompletion?(false)
        await Task.yield()
        XCTAssertTrue(session.isBusy)
        session.enteredBackground()
        session.becameActive()
        try await retry.value
    }

    func testBothScenesRegisterWithoutLoginAndDispatchStrictCallbacks() async throws {
        var requests: [SendMessageToWXReq] = []
        var registrations = 0
        var callbackURLs: [URL] = []
        let client = WeChatClient(transport: .init(register: { _, _ in registrations += 1; return true },
            isInstalled: { true }, send: { request, completion in
                requests.append(request as! SendMessageToWXReq)
                completion(true)
            }, openURL: { url, _ in callbackURLs.append(url); return true },
            openActivity: { activity, _ in callbackURLs.append(activity.webpageURL!); return true }))
        let payload = try picture()
        for scene in [WeChatShareDestination.friend, .timeline] {
            let task = Task { try await client.share(image: payload, destination: scene, appID: appID, link: link) }
            await waitForBusy(client.sharing)
            let callback = URL(string: link + "response?fixture=1")!
            client.handle(url: callback)
            client.handle(url: URL(string: "https://example.com/cuephys/wechat/")!)
            XCTAssertEqual(callbackURLs.last, callback)
            XCTAssertEqual(requests.last?.scene, scene.rawValue)
            XCTAssertEqual((requests.last?.message.mediaObject as? WXImageObject)?.imageData, payload.data)
            XCTAssertEqual(requests.last?.message.thumbData, payload.thumbnail)
            XCTAssertFalse(try XCTUnwrap(requests.last).bText)
            let stale = SendMessageToWXResp()
            stale.errCode = -2
            client.onResp(stale)
            await Task.yield()
            XCTAssertTrue(client.sharing.isBusy, "Uncorrelated responses cannot finish this request")
            client.sharing.enteredBackground()
            client.sharing.becameActive()
            try await task.value
        }
        XCTAssertEqual(registrations, 1)
        XCTAssertEqual(callbackURLs.count, 2)
    }

    func testSharingDoesNotConsumeAuthResponseAndAuthStateStillMatches() async throws {
        var request: SendAuthReq?
        let client = WeChatClient(transport: .init(register: { _, _ in true }, isInstalled: { true },
            send: { req, complete in request = req as? SendAuthReq; complete(true) },
            openURL: { _, _ in true }, openActivity: { _, _ in true }))
        let auth = Task { try await client.authorize(appID: appID, link: link) }
        for _ in 0..<100 where request == nil { await Task.yield() }
        let state = try XCTUnwrap(request?.state)
        let payload = try picture()
        do { try await client.share(image: payload, destination: .friend, appID: appID, link: link); XCTFail("Busy") }
        catch { XCTAssertEqual(error as? WeChatShareError, .busy) }
        let wrong = SendAuthResp()
        wrong.state = "wrong"
        wrong.code = "wrong-code"
        wrong.errCode = 0
        client.onResp(wrong)
        client.onResp(SendMessageToWXResp())
        let correct = SendAuthResp()
        correct.state = state
        correct.code = "fixture-code"
        correct.errCode = 0
        client.onResp(correct)
        let code = try await auth.value
        XCTAssertEqual(code, "fixture-code")
    }

    func testMissingWeChatDoesNotSendOrRequireLogin() async throws {
        let client = WeChatClient(transport: .init(register: { _, _ in true }, isInstalled: { false },
            send: { _, _ in XCTFail("Must not send") }, openURL: { _, _ in false }, openActivity: { _, _ in false }))
        do { try await client.share(image: picture(), destination: .friend, appID: appID, link: link); XCTFail("Expected missing app") }
        catch { XCTAssertEqual(error as? WeChatShareError, .notInstalled) }
    }
}
