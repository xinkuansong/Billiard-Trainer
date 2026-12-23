import Foundation
import OSLog
import WechatOpenSDK
import UIKit

@MainActor
public final class WeChatClient: NSObject, WXApiDelegate {
    public static let shared = WeChatClient()
    private let logger = Logger(subsystem: "com.youbilliards.cuephys", category: "Auth")
    private var pending: (state: String, continuation: CheckedContinuation<String, Error>)?
    private var timeout: Task<Void, Never>?
    private var registeredID: String?
    private var callbackBase: URL?
    private let transport: WeChatTransport
    let sharing = WeChatShareSession()

    init(transport: WeChatTransport = .live) {
        self.transport = transport
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(enteredBackground),
            name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(becameActive),
            name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func enteredBackground() { sharing.enteredBackground() }
    @objc private func becameActive() { sharing.becameActive() }

    /// Query installation without registering the app or starting authorization.
    public var isInstalled: Bool { transport.isInstalled() }

    private func prepare(appID: String, link: String) throws {
        guard Self.configured(appID: appID, link: link) else { throw Failure.unavailable }
        guard pending == nil, !sharing.isBusy else { throw Failure.busy }
        if registeredID != appID || callbackBase?.absoluteString != link {
            guard transport.register(appID, link) else { throw Failure.unavailable }
            registeredID = appID
            callbackBase = URL(string: link)
        }
        guard isInstalled else { throw Failure.notInstalled }
    }

    /// Returns after returning to this app, not after proof of delivery.
    public func share(image: WeChatShareImage, destination: WeChatShareDestination,
                      appID: String, link: String) async throws {
        do { try prepare(appID: appID, link: link) }
        catch Failure.notInstalled { throw WeChatShareError.notInstalled }
        catch Failure.busy { throw WeChatShareError.busy }
        catch { throw WeChatShareError.unavailable }
        let request = SendMessageToWXReq()
        request.bText = false
        request.scene = destination.rawValue
        let media = WXImageObject()
        media.imageData = image.data
        let message = WXMediaMessage()
        message.mediaObject = media
        message.thumbData = image.thumbnail
        request.message = message
        try await sharing.send { completion in
            self.transport.send(request, completion)
        }
    }

    public nonisolated static func configured(appID: String, link: String) -> Bool {
        guard appID.range(of: #"^wx[0-9a-fA-F]{16}$"#, options: .regularExpression) != nil,
              let url = URL(string: link), url.scheme == "https", url.host != nil,
              url.host != "yourdomain.com", url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil, link.hasSuffix("/") else { return false }
        return true
    }

    public func authorize(appID: String, link: String) async throws -> String {
        try prepare(appID: appID, link: link)
        let state = UUID().uuidString
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                pending = (state, continuation)
                timeout = Task {
                    do { try await Task.sleep(for: .seconds(120)) } catch { return }
                    finish(state, .failure(Failure.expired))
                }
                let request = SendAuthReq()
                request.scope = "snsapi_userinfo"
                request.state = state
                transport.send(request) { sent in
                    if !sent { Task { @MainActor in self.finish(state, .failure(Failure.unavailable)) } }
                }
            }
        } onCancel: {
            Task { @MainActor in self.finish(state, .failure(CancellationError())) }
        }
    }

    private var callbackRouter: WeChatCallbackRouter? {
        guard let appID = registeredID, let link = callbackBase else { return nil }
        return WeChatCallbackRouter(appID: appID, universalLink: link,
            openURL: { self.transport.openURL($0, self) },
            openUniversalLink: { self.transport.openActivity($0, self) })
    }

    public func handle(url: URL) {
        guard pending != nil || sharing.isBusy, let callbackRouter else { return }
        // SwiftUI delivers both custom schemes and Universal Links through
        // onOpenURL. Adapt HTTPS callbacks to the SDK's UIKit activity API.
        let handled = callbackRouter.handle(url: url)
        logger.notice("WeChat URL callback handled: \(handled, privacy: .public)")
    }

    public func handle(activity: NSUserActivity) {
        guard pending != nil || sharing.isBusy, let callbackRouter else { return }
        let handled = callbackRouter.handle(activity: activity)
        logger.notice("WeChat activity callback handled: \(handled, privacy: .public)")
    }

    public nonisolated func onResp(_ response: BaseResp) {
        if response is SendMessageToWXResp {
            // No request identifier is returned for image sharing. A late
            // response must never finish another share or an authorization.
            // Foreground return releases the share; no delivery claim is made.
            return
        }
        guard let auth = response as? SendAuthResp, let state = auth.state else { return }
        let code = auth.code
        let result = auth.errCode
        Task { @MainActor in
            if result == -2 { self.finish(state, .failure(CancellationError())) }
            else if result == 0, let code, !code.isEmpty { self.finish(state, .success(code)) }
            else { self.finish(state, .failure(Failure.denied)) }
        }
    }

    private func finish(_ state: String, _ result: Result<String, Error>) {
        guard let active = pending, active.state == state else { return }
        pending = nil
        timeout?.cancel()
        timeout = nil
        active.continuation.resume(with: result)
    }

    public enum Failure: LocalizedError {
        case unavailable, notInstalled, busy, expired, denied
        public var errorDescription: String? {
            switch self {
            case .unavailable: return "微信登录暂不可用"
            case .notInstalled: return "请先安装微信，再回来授权"
            case .busy: return "微信授权正在进行"
            case .expired: return "微信授权已超时，请重新尝试"
            case .denied: return "微信未授权，请重新尝试"
            }
        }
    }
}

/// Preserve the existing login API while both features use one SDK delegate.
public typealias WeChatAuthorization = WeChatClient

@MainActor
struct WeChatTransport {
    var register: (String, String) -> Bool
    var isInstalled: () -> Bool
    var send: (BaseReq, @escaping (Bool) -> Void) -> Void
    var openURL: (URL, WXApiDelegate) -> Bool
    var openActivity: (NSUserActivity, WXApiDelegate) -> Bool

    static let live = WeChatTransport(
        register: { WXApi.registerApp($0, universalLink: $1) },
        isInstalled: { WXApi.isWXAppInstalled() },
        send: { WXApi.send($0, completion: $1) },
        openURL: { WXApi.handleOpen($0, delegate: $1) },
        openActivity: { WXApi.handleOpenUniversalLink($0, delegate: $1) })
}


/// Both lifecycle entry points share the same strict callback boundary. The SDK
/// handlers are injected so regression tests can verify the actual dispatch
/// without opening WeChat or consuming an authorization code.
@MainActor
struct WeChatCallbackRouter {
    let appID: String
    let universalLink: URL
    let openURL: (URL) -> Bool
    let openUniversalLink: (NSUserActivity) -> Bool

    @discardableResult
    func handle(url: URL) -> Bool {
        if url.scheme == appID { return openURL(url) }
        // NSUserActivity rejects non-web schemes; reject before constructing it.
        guard url.scheme == "https" else { return false }
        let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
        activity.webpageURL = url
        return handle(activity: activity)
    }

    @discardableResult
    func handle(activity: NSUserActivity) -> Bool {
        guard activity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = activity.webpageURL,
              url.scheme == "https", url.host == universalLink.host,
              url.port == universalLink.port, url.user == nil, url.password == nil,
              url.path == universalLink.path || url.path.hasPrefix(
                universalLink.path.hasSuffix("/") ? universalLink.path : universalLink.path + "/")
        else { return false }
        return openUniversalLink(activity)
    }
}
