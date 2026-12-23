import Foundation
import OSLog

enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case delete = "DELETE"
}

struct Endpoint {
    let path: String
    let method: HTTPMethod
    let body: (any Encodable)?
    let queryItems: [URLQueryItem]
    let expectedAccountID: String?

    init(_ method: HTTPMethod, _ path: String, body: (any Encodable)? = nil, query: [URLQueryItem] = [], expectedAccountID: String? = nil) {
        self.method = method
        self.path = path
        self.body = body
        self.queryItems = query
        self.expectedAccountID = expectedAccountID
    }
}

struct EmptyResponse: Decodable {}
// Identity decisions depend on a stable code even when the server omits its display text.
struct APIErrorBody: Decodable {
    let message: String?
    let code: String?
    private enum CodingKeys: CodingKey { case message, code }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        // The optional description is not part of the stable identity code contract.
        code = try fields.decodeIfPresent(String.self, forKey: .code)
        message = try? fields.decodeIfPresent(String.self, forKey: .message)
    }
}

protocol APITokenStore: Sendable {
    func load(_ key: KeychainService.Key) -> String?
    @discardableResult func save(_ value: String, for key: KeychainService.Key) -> Bool
}

struct KeychainAPITokenStore: APITokenStore {
    func load(_ key: KeychainService.Key) -> String? { KeychainService.load(key: key) }
    func save(_ value: String, for key: KeychainService.Key) -> Bool {
        KeychainService.save(key: key, value: value)
    }
}

/// 日期编解码口径（v36 W3）。
///
/// 上行用 `.iso8601`（无小数秒），Mongoose 能解析。**下行不能也用 `.iso8601`**：
/// 后端 `res.json()` 序列化 Date 走 `toJSON()`，产出带毫秒的
/// `2026-08-12T03:00:00.000Z`，而 `JSONDecoder.DateDecodingStrategy.iso8601`
/// 只认无小数秒形式 —— 用它会让**每一个**含日期的响应整条解码失败。
/// 故解码侧同时接受两种写法；解析不了时抛带 `codingPath` 的 `dataCorrupted`
/// 而不是静默给个默认时间（FL-029）。
enum APIDateCoding {
    private static let withFractionalSeconds: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let withoutFractionalSeconds: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static let decodingStrategy: JSONDecoder.DateDecodingStrategy = .custom { decoder in
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if let date = withFractionalSeconds.date(from: raw) ?? withoutFractionalSeconds.date(from: raw) {
            return date
        }
        throw DecodingError.dataCorrupted(
            DecodingError.Context(
                codingPath: decoder.codingPath,
                debugDescription: "无法按 ISO8601（含/不含小数秒）解析日期：\"\(raw)\""
            )
        )
    }
}

final class APIClient: Sendable {
    static let shared = APIClient(loginSession: URLSession(configuration: loginConfiguration()))

    // Wait for the first connection after switching back from the provider.
    // A one-use code must never be replayed by application-level retry logic.
    static func loginConfiguration() -> URLSessionConfiguration {
        let config = URLSessionConfiguration.ephemeral
        config.waitsForConnectivity = true
        config.timeoutIntervalForResource = 30
        return config
    }
    // A sync operation's opt-in follows child calls, including an automatic 401 retry.
    @TaskLocal static var syncIsCurrent: (@MainActor @Sendable () -> Bool)?

    private func checkSyncConsent() async throws {
        if let isCurrent = Self.syncIsCurrent, !(await isCurrent()) { throw CancellationError() }
    }

    private let baseURL: URL?
    private let session: URLSession
    private let loginSession: URLSession
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let tokenStore: any APITokenStore
    private let notificationCenter: NotificationCenter
    private let refreshGate = TokenRefreshGate()

    init(baseURL: URL? = AppConfig.apiBaseURL,
         session: URLSession = .shared,
         loginSession: URLSession? = nil,
         tokenStore: any APITokenStore = KeychainAPITokenStore(),
         notificationCenter: NotificationCenter = .default) {
        self.baseURL = baseURL
        self.session = session
        self.loginSession = loginSession ?? session
        self.tokenStore = tokenStore
        self.notificationCenter = notificationCenter

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = APIDateCoding.decodingStrategy
        self.decoder = dec
    }

    // MARK: - Public

    func logout() async throws {
        struct Body: Encodable { let refreshToken: String? }
        // The refresh credential can revoke this session even after access expires.
        let body = Body(refreshToken: tokenStore.load(.refreshToken))
        let _: EmptyResponse = try await request(Endpoint(.delete, "/auth/logout", body: body))
    }

    func request<T: Decodable>(_ endpoint: Endpoint) async throws -> T {
        let data = try await requestData(endpoint)
        if T.self == EmptyResponse.self {
            return EmptyResponse() as! T
        }
        return try decoder.decode(T.self, from: data)
    }

    /// Raw response/upload path used by authenticated binary resources such as avatars.
    /// JSON endpoints continue to use `request(_:)`, so Views never construct URLRequests.
    func requestData(
        _ endpoint: Endpoint,
        rawBody: Data? = nil,
        contentType: String? = nil
    ) async throws -> Data {
        #if DEBUG
        // The identity-only UI fixture has no server credentials. Keep its local
        // presentation offline instead of sending synthetic identity to production
        // and allowing a real 401 to invalidate the fixture during screenshot tests.
        if ProcessInfo.processInfo.arguments.contains("-v53.authenticatedProfileFixture") {
            throw URLError(.notConnectedToInternet)
        }
        #endif
        let loginPath = ["/auth/login-apple", "/auth/login-wechat"].contains(endpoint.path)
        if loginPath || ["/auth/bind-apple", "/auth/bind-wechat"].contains(endpoint.path) {
            var request = try buildRequest(endpoint)
            guard request.url?.scheme?.lowercased() == "https" else {
                throw AppError.networkError("授权需要加密连接，请检查服务器网址")
            }
            if endpoint.path.hasPrefix("/auth/bind-") {
                guard endpoint.expectedAccountID != nil else { throw AppError.authRequired }
                try authorize(&request, expectedAccountID: endpoint.expectedAccountID)
            }
            // A single-use authorization code must not be forwarded by a redirect or retried after a 401.
            try Task.checkCancellation()
            let data: Data, response: URLResponse
            let log = Logger(subsystem: "com.youbilliards.cuephys", category: "Auth")
            do {
                (data, response) = try await (loginPath ? loginSession : session)
                    .data(for: request, delegate: APIRedirectDelegate())
            } catch {
                if loginPath {
                    log.error("Login transport failed, code=\(String((error as NSError).code), privacy: .public)")
                    // A cancelled task is an explicit exit. A cancelled connection
                    // without a cancelled task needs a visible, retryable notice.
                    try Task.checkCancellation()
                    if (error as? URLError)?.code == .cancelled || error is CancellationError {
                        throw URLError(.networkConnectionLost)
                    }
                }
                throw error
            }
            try Task.checkCancellation()
            if loginPath, let http = response as? HTTPURLResponse {
                log.info("Login exchange HTTP \(http.statusCode, privacy: .public)")
            }
            let operation: IdentityRequest? = endpoint.method == .post ? (loginPath ? .login : .binding) : nil
            return try validatedData(data, response, identity: operation)
        }
        try await checkSyncConsent()
        let requestRefreshToken = tokenStore.load(.refreshToken)
        var request = try buildRequest(endpoint, rawBody: rawBody, contentType: contentType)
        try authorize(&request, expectedAccountID: endpoint.expectedAccountID)
        // Account editors distinguish cancellation, offline and timeout. Preserve the
        // existing transport contract for sync, token refresh and all other endpoints.
        let profileRequest = endpoint.path == "/user/profile" || endpoint.path == "/user/avatar"
        let (data, response) = try await perform(request, preserveURLFailure: profileRequest)

        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            try await checkSyncConsent()
            let refreshedToken: String?
            if let original = requestRefreshToken {
                refreshedToken = try await refreshGate.refresh(original: original) {
                    try await self.refreshToken(expected: original)
                }
            } else {
                refreshedToken = nil
            }
            guard let refreshedToken else {
                let invalidated = await MainActor.run {
                    guard tokenStore.load(.refreshToken) == requestRefreshToken else { return false }
                    notificationCenter.post(name: .authSessionInvalidated, object: nil)
                    return true
                }
                guard invalidated else { throw CancellationError() }
                throw AppError.authRequired
            }
            // A shared refresh may finish after logout or a different interactive login.
            guard tokenStore.load(.refreshToken) == refreshedToken else { throw CancellationError() }
            try await checkSyncConsent()
            var retry = try buildRequest(endpoint, rawBody: rawBody, contentType: contentType)
            try authorize(&retry, expectedAccountID: endpoint.expectedAccountID)
            let (retryData, retryResponse) = try await perform(retry, preserveURLFailure: profileRequest)
            return try validatedData(retryData, retryResponse)
        }
        return try validatedData(data, response)
    }

    // MARK: - Internals

    private func buildRequest(
        _ endpoint: Endpoint,
        rawBody: Data? = nil,
        contentType: String? = nil
    ) throws -> URLRequest {
        guard let baseURL,
              var components = URLComponents(url: baseURL.appendingPathComponent(endpoint.path), resolvingAgainstBaseURL: false) else {
            throw AppError.networkError("云服务地址尚未正确配置")
        }
        if !endpoint.queryItems.isEmpty {
            components.queryItems = endpoint.queryItems
        }
        guard let url = components.url else {
            throw AppError.networkError("Invalid URL")
        }
        var req = URLRequest(url: url)
        // Older servers allowed long-lived URL caching for /user/avatar?v=…
        // Revisions are unique only within an account. AvatarStore owns offline copies.
        if endpoint.expectedAccountID != nil || endpoint.path.hasPrefix("/user/") || endpoint.path.hasPrefix("/auth/") {
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        }
        req.httpMethod = endpoint.method.rawValue
        req.setValue(contentType ?? "application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 30
        if let rawBody {
            req.httpBody = rawBody
        } else if let body = endpoint.body {
            req.httpBody = try encoder.encode(AnyEncodable(body))
        }
        return req
    }

    private func authorize(_ request: inout URLRequest, expectedAccountID: String?) throws {
        // Bind private sync requests to their original account even if login changes
        // between the caller's check and this request (or a 401 retry).
        if let expectedAccountID {
            guard let token = tokenStore.load(.accessToken),
                  Self.subject(of: token) == expectedAccountID else { throw CancellationError() }
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            return
        }
        if let token = tokenStore.load(.accessToken) {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
    }

    static func subject(of token: String) -> String? {
        claims(of: token)?["sub"] as? String
    }

    static func hasAgeDeclaration(_ token: String) -> Bool {
        claims(of: token)?["age14"] as? Bool == true
    }

    private static func claims(of token: String) -> [String: Any]? {
        let pieces = token.split(separator: ".")
        guard pieces.count == 3 else { return nil }
        var payload = String(pieces[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload) else { return nil }
        do { return try JSONSerialization.jsonObject(with: data) as? [String: Any] }
        catch { return nil }
    }

    private func perform(_ request: URLRequest, preserveURLFailure: Bool = false) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request, delegate: APIRedirectDelegate())
        } catch {
            let code = (error as NSError).code
            Logger(subsystem: "com.youbilliards.cuephys", category: "Auth")
                .error("API transport failed; code=\(String(code), privacy: .public)")
            if preserveURLFailure, error is URLError || error is CancellationError { throw error }
            throw AppError.networkError("网络连接失败，请检查网络后重试")
        }
    }

    private enum IdentityRequest { case login, binding }

    private func validatedData(_ data: Data, _ response: URLResponse, identity: IdentityRequest? = nil) throws -> Data {
        guard let http = response as? HTTPURLResponse else {
            throw AppError.networkError("无效的服务器响应")
        }
        guard (200..<300).contains(http.statusCode) else {
            let errBody = try? decoder.decode(APIErrorBody.self, from: data)
            // Other 403s (including birthday restrictions) do not imply a missing declaration.
            switch (identity, http.statusCode, errBody?.code) {
            case (.login, 403, "AGE_CONFIRMATION_REQUIRED"):
                throw AccountIdentityError.ageConfirmationRequired
            case (.login, 409, "IDENTITY_NOT_REGISTERED"):
                throw AccountIdentityError.unregistered
            case (.binding, 409, "IDENTITY_CONFLICT"):
                throw AccountIdentityError.conflict
            default:
                break
            }
            throw AppError.serverError(
                statusCode: http.statusCode,
                message: errBody?.message ?? "服务器错误 (\(http.statusCode))"
            )
        }
        return data
    }

    private func refreshToken(expected refresh: String) async throws -> String? {
        guard tokenStore.load(.refreshToken) == refresh else { throw CancellationError() }

        struct Req: Encodable { let refreshToken: String }
        struct Res: Decodable { let accessToken: String; let refreshToken: String }

        let endpoint = Endpoint(.post, "/auth/refresh", body: Req(refreshToken: refresh))
        let req = try buildRequest(endpoint)
        let (data, response) = try await perform(req)
        guard tokenStore.load(.refreshToken) == refresh else { throw CancellationError() }

        guard let http = response as? HTTPURLResponse else {
            throw AppError.networkError("无效的服务器响应")
        }
        if http.statusCode == 401 || http.statusCode == 403 {
            return nil
        }
        _ = try validatedData(data, response)
        let res = try decoder.decode(Res.self, from: data)
        return try await MainActor.run {
            guard tokenStore.load(.refreshToken) == refresh else { throw CancellationError() }
            guard tokenStore.save(res.accessToken, for: .accessToken),
                  tokenStore.save(res.refreshToken, for: .refreshToken) else {
                throw AppError.networkError("无法保存登录凭据，请稍后重试")
            }
            return res.refreshToken
        }
    }
}

/// One rotation per credential, including late 401 responses for that credential.
/// Keep the last result so these responses can retry without reusing a spent token.
private actor TokenRefreshGate {
    private var original: String?
    private var pending: Task<String?, Error>?

    func refresh(original token: String,
                 operation: @escaping @Sendable () async throws -> String?) async throws -> String? {
        if original == token, let pending { return try await pending.value }
        let task = Task { try await operation() }
        original = token
        pending = task
        do { return try await task.value }
        catch {
            if original == token { original = nil; pending = nil }
            throw error
        }
    }
}

// Type-erased Encodable wrapper
private struct AnyEncodable: Encodable {
    private let _encode: (Encoder) throws -> Void
    init(_ value: any Encodable) {
        self._encode = { try value.encode(to: $0) }
    }
    func encode(to encoder: Encoder) throws {
        try _encode(encoder)
    }
}

private final class APIRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
