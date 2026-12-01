import XCTest
@testable import CuePhys

final class UserNoticePolicyTests: XCTestCase {
    func testReadStatusConsumerKeepsRefreshSilentAndFailureActionable() {
        XCTAssertEqual(TrainingReadStatus(isPending: true, failed: false, hasUsableContent: true, retry: {}).surface, .silent)
        XCTAssertEqual(TrainingReadStatus(isPending: false, failed: false, retry: {}).surface, .silent)
        XCTAssertEqual(TrainingReadStatus(isPending: true, failed: false, retry: {}).surface, .loading)
        XCTAssertEqual(TrainingReadStatus(isPending: true, failed: true, hasUsableContent: true, retry: {}).surface, .inline)
    }

    @MainActor func testExistingNoticePriorityRetainsImportantFeedback() {
        let center = BTRuleNoticeCenter()
        center.show("当前操作未完成", tone: .error, priority: .terminal)
        center.show("普通操作", tone: .info, priority: .mode)
        XCTAssertEqual(center.message?.text, "当前操作未完成")
        center.clear()
        XCTAssertNil(center.message)
    }
    func testBackgroundWorkHasNoPresentationEvenWithoutCachedContent() {
        for reason in [UserNoticePolicy.Reason.contentUpdated, .compatibleMigration, .backgroundRefresh] {
            XCTAssertEqual(UserNoticePolicy.surface(for: reason), .silent)
        }
    }
    func testExistingContentDoesNotShowPreparationButFailuresRemainVisible() {
        let context = UserNoticePolicy.Context(hasUsableContent: true)
        XCTAssertEqual(UserNoticePolicy.surface(for: .initialRead, context: context), .silent)
        XCTAssertEqual(UserNoticePolicy.surface(for: .initialRead), .loading)
        XCTAssertEqual(UserNoticePolicy.surface(for: .readFailed, context: context), .inline)
        XCTAssertEqual(UserNoticePolicy.surface(for: .saveFailed, context: context), .blocking)
    }
    func testUnrelatedHistoryAndHiddenPagesDoNotInterrupt() {
        XCTAssertEqual(UserNoticePolicy.surface(for: .incompleteHistory,
            context: .init(affectsCurrentTask: false)), .silent)
        XCTAssertEqual(UserNoticePolicy.surface(for: .cannotResume,
            context: .init(isVisible: false)), .silent)
        XCTAssertEqual(UserNoticePolicy.surface(for: .incompleteHistory), .silent)
        XCTAssertEqual(UserNoticePolicy.surface(for: .cannotResume), .decision)
    }
    func testRefreshDoesNotRepeatAndOldScopeCannotDeliver() {
        var delivery = UserNoticeDelivery()
        let old = delivery.ticket
        XCTAssertTrue(delivery.shouldPresent("record:version1", ticket: old, reason: .cannotResume))
        XCTAssertFalse(delivery.shouldPresent("record:version1", ticket: old, reason: .cannotResume))
        delivery.resetScope()
        XCTAssertFalse(delivery.shouldPresent("record:version2", ticket: old, reason: .cannotResume))
        XCTAssertTrue(delivery.shouldPresent("record:version2", ticket: delivery.ticket, reason: .cannotResume))
    }
    func testSaveFailureCannotBePermanentlyDismissedByDeduplication() {
        var delivery = UserNoticeDelivery()
        for _ in 0..<2 {
            XCTAssertTrue(delivery.shouldPresent("sameSave", ticket: delivery.ticket, reason: .saveFailed))
        }
        XCTAssertFalse(delivery.shouldPresent("refresh", ticket: delivery.ticket, reason: .backgroundRefresh))
    }
}
