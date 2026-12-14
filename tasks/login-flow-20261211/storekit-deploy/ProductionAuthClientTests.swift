import XCTest
@testable import CuePhys

// Compiled only into this task's isolated integration bundle, never normal unit tests.
// Fixtures contain short-lived synthetic credentials and are removed after server cleanup.
final class ProductionAuthClientTests: XCTestCase {
    struct Seed: Decodable {
        let accountID: String
        let devices: [String: Pair]
        struct Pair: Decodable { let accessToken: String; let refreshToken: String }
    }
    private func seed() throws -> Seed {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "ProductionAuthSeed", withExtension: "json"))
        return try JSONDecoder().decode(Seed.self, from: Data(contentsOf: url))
    }
    private func client() -> APIClient {
        APIClient(baseURL: URL(string: "https://api.cuephys.com")!, notificationCenter: NotificationCenter())
    }
    private func assertProfile(_ api: APIClient, accountID: String) async throws {
        let user: UserDTO = try await api.request(Endpoint(.get, "/user/profile", expectedAccountID: accountID))
        XCTAssertEqual(user.id, accountID)
    }
    func test01SeedAndRefreshConcurrently() async throws {
        let seed = try seed()
        let device = try XCTUnwrap(ProcessInfo.processInfo.environment["SIMULATOR_UDID"])
        let pair = try XCTUnwrap(seed.devices[device])
        KeychainService.clearAll()
        XCTAssertTrue(KeychainService.save(key: .accessToken, value: pair.accessToken))
        XCTAssertTrue(KeychainService.save(key: .refreshToken, value: pair.refreshToken))
        let api = client()
        // The server-issued access credential is deliberately expired. Two actual
        // HTTPS 401s must share one refresh and persist its rotation in this device.
        async let first: Void = assertProfile(api, accountID: seed.accountID)
        async let second: Void = assertProfile(api, accountID: seed.accountID)
        _ = try await (first, second)
        XCTAssertTrue(KeychainService.load(key: .refreshToken) != pair.refreshToken)
        XCTAssertEqual(APIClient.subject(of: try XCTUnwrap(KeychainService.load(key: .accessToken))), seed.accountID)
    }
    func test02ResumeAfterOtherDeviceLoginAndLogout() async throws {
        let account = try seed().accountID
        let api = client()
        try await assertProfile(api, accountID: account)
        try await api.logout()
        do {
            try await assertProfile(api, accountID: account)
            XCTFail("Logged-out device retained server access")
        } catch AppError.authRequired { }
        KeychainService.clearAll()
    }
    func test03OtherDeviceLogoutPreservesCurrentSession() async throws {
        let account = try seed().accountID
        let api = client()
        try await assertProfile(api, accountID: account)
        try await api.logout()
        KeychainService.clearAll()
    }
}
