import XCTest
@testable import CuePhys

final class StartupProgressTests: XCTestCase {
    func testHomeNeedsEveryRealReceiptAndLocalServices() {
        var progress = StartupProgress()
        let home = StartupProgress.Destination.home(owner: "guest")
        XCTAssertEqual(progress.percentage(for: home, servicesReady: false), 0)
        XCTAssertEqual(progress.percentage(for: home, servicesReady: true), 25)
        progress.record(.presented, for: home)
        XCTAssertEqual(progress.percentage(for: home, servicesReady: true), 50)
        progress.record(.overviewLoaded, for: home)
        XCTAssertEqual(progress.percentage(for: home, servicesReady: true), 75)
        XCTAssertFalse(progress.canEnter(home, servicesReady: true))
        // Repeated view/summary callbacks do not stand in for missing content.
        for _ in 0..<20 { progress.record(.overviewLoaded, for: home) }
        XCTAssertEqual(progress.percentage(for: home, servicesReady: true), 75)
        progress.record(.contentLoaded, for: home)
        XCTAssertEqual(progress.percentage(for: home, servicesReady: true), 100)
        XCTAssertTrue(progress.canEnter(home, servicesReady: true))
        XCTAssertFalse(progress.canEnter(home, servicesReady: false))
    }

    func testOldOwnerCannotCompleteNewOwnerEntry() {
        var progress = StartupProgress()
        let guest = StartupProgress.Destination.home(owner: "guest")
        let account = StartupProgress.Destination.home(owner: "account")
        for event in [StartupProgress.Event.contentLoaded, .overviewLoaded, .presented] {
            progress.record(event, for: guest)
        }
        progress.record(.presented, for: account)
        XCTAssertEqual(progress.percentage(for: account, servicesReady: true), 50)
        XCTAssertFalse(progress.canEnter(account, servicesReady: true))
    }

    func testReadFailureRevealsRecoveryWithoutClaimingFullLoad() {
        var progress = StartupProgress()
        let home = StartupProgress.Destination.home(owner: "guest")
        progress.record(.failed, for: home)
        XCTAssertFalse(progress.canEnter(home, servicesReady: true))
        progress.record(.presented, for: home)
        XCTAssertTrue(progress.canEnter(home, servicesReady: true))
        XCTAssertEqual(progress.percentage(for: home, servicesReady: true), 50)
    }

    func testFirstRunAndNotificationDoNotWaitForHiddenHomeData() {
        for destination in [StartupProgress.Destination.introduction,
                            .profile(owner: "guest"), .routed(owner: "guest")] {
            var progress = StartupProgress()
            XCTAssertFalse(progress.canEnter(destination, servicesReady: true))
            progress.record(.presented, for: destination)
            XCTAssertEqual(progress.percentage(for: destination, servicesReady: true), 100)
            XCTAssertTrue(progress.canEnter(destination, servicesReady: true))
        }
        var resolving = StartupProgress()
        resolving.record(.presented, for: .resolvingFirstRun)
        XCTAssertFalse(resolving.canEnter(.resolvingFirstRun, servicesReady: true))
        XCTAssertEqual(resolving.percentage(for: .resolvingFirstRun, servicesReady: true), 50)
    }
}
