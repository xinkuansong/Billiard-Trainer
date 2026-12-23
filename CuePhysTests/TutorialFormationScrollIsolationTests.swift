import XCTest
import SwiftUI
@testable import CuePhys

/// DR-076：多球形精讲分段在滚动外；单球形不出分段。
/// 滚动隔离本身靠各球形自带 ScrollView（退出即清），此处锁住「分段是否上屏」这条布局契约。
final class TutorialFormationScrollIsolationTests: XCTestCase {

    @MainActor
    func test_multiFormation_showsSegmentedPickerOnFirstPaint() {
        let host = hosted(Self.twoFormationDrill())
        let picker = Self.firstSegmentedControl(in: host.view)
        XCTAssertNotNil(picker, "多球形精讲必须在首屏画出球形分段（不得埋进未访问页的 ScrollView）")
        XCTAssertEqual(picker?.numberOfSegments, 2)
        XCTAssertEqual(
            Self.hostingScrollViewCount(in: host.view), 1,
            "首访只建当前球形的 ScrollView；未打开过的不预建"
        )
    }

    @MainActor
    func test_singleFormation_hidesSegmentedPicker() {
        let host = hosted(Self.singleFormationDrill())
        XCTAssertNil(
            Self.firstSegmentedControl(in: host.view),
            "单球形精讲不应出现球形分段"
        )
        XCTAssertEqual(Self.hostingScrollViewCount(in: host.view), 1)
    }

    @MainActor
    func test_reader_languageChange_keepsSelectedAndVisitedFormations() throws {
        let drill = Self.twoFormationDrill()
        let host = hosted(drill)
        let control = try XCTUnwrap(Self.firstSegmentedControl(in: host.view))
        XCTAssertEqual(control.selectedSegmentIndex, 0)
        control.selectedSegmentIndex = 1
        control.sendActions(for: .valueChanged)
        let visited = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            MainActor.assumeIsolated { Self.hostingScrollViewCount(in: host.view) == 2 }
        }, object: host)
        XCTAssertEqual(XCTWaiter.wait(for: [visited], timeout: 3), .completed)

        for language in [CueLanguage.english, .traditional, .simplified] {
            host.rootView.language = language
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            XCTAssertNotNil(host.view.window, language.rawValue)
            let selected = try XCTUnwrap(Self.firstSegmentedControl(in: host.view))
            XCTAssertEqual(selected.selectedSegmentIndex, 1, language.rawValue)
            XCTAssertEqual(Self.hostingScrollViewCount(in: host.view), 2, language.rawValue)
        }
    }

    #if DEBUG
    @MainActor
    func test_mediaItems_languageChange_keepsPageIdentityAndUpdatesCaptionAndReadout() throws {
        let root = try XCTUnwrap(Bundle.main.resourceURL)
        let data = try Data(contentsOf: root.appendingPathComponent("Drills/fundamentals/drill_c010.json"))
        let drill = try JSONDecoder().decode(DrillContent.self, from: data)
        let original = TutorialReader.mediaItems(for: try XCTUnwrap(drill.tutorial?.sections), artwork: .init(drill: drill))
        XCTAssertEqual(original.count, 8)
        let index = try XCTUnwrap(original.firstIndex { $0.id == "drill_c010_s05" })
        XCTAssertEqual(index, 5)
        for language in [CueLanguage.english, .traditional, .simplified] {
            let text = CueDrillText.resolve(drill: drill, language: language)
            let pages = TutorialReader.mediaItems(for: try XCTUnwrap(text.sections), artwork: .init(drill: drill))
            XCTAssertEqual(pages.map(\.id), original.map(\.id))
            let page = try XCTUnwrap(pages.indices.contains(index) ? pages[index] : nil)
            let caption: String? = switch language {
            case .english: "Shot 5 · Cut angle ≈ 0.3°"
            case .traditional: "第 5 桿 · 切角約 0.3°"
            case .simplified: original[index].caption
            }
            XCTAssertEqual(page.caption, caption)
            let params = try XCTUnwrap(page.params)
            XCTAssertEqual(TutorialReadout.tip(params, language: language), language == .english ? "Low 63%" : "低63%")
            XCTAssertEqual(TutorialReadout.speed(params, language: language),
                           language == .english ? "Medium · 2.2 m/s" : "中 · 2.2 m/s")
        }
    }
    #endif

    /// 免费夹具也会经过 ProAccessGate。每个宿主独立注入，切语言时沿用同一个实例。
    @MainActor
    private struct HostedReader: View {
        let drill: DrillContent
        let subscription = SubscriptionManager(
            entitlementLoader: { [] }, listenForUpdates: false, useDebugOverrides: false
        )
        var language: CueLanguage = .simplified

        var body: some View {
            DrillTutorialView(drill: drill)
                .environmentObject(subscription)
                .environment(\.cueLanguage, language)
        }
    }

    @MainActor
    private func hosted(_ drill: DrillContent) -> UIHostingController<HostedReader> {
        let host = UIHostingController(rootView: HostedReader(drill: drill))
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow()
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 1200)
        window.rootViewController = host
        let previous = scene?.keyWindow
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in
            window.isHidden = true
            previous?.makeKey()
        }
        host.view.frame = window.bounds
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        XCTAssertTrue(host.view.window === window, "精讲测试必须挂载至测试窗口")
        return host
    }

    private static func firstSegmentedControl(in view: UIView) -> UISegmentedControl? {
        if let control = view as? UISegmentedControl { return control }
        for child in view.subviews {
            if let found = firstSegmentedControl(in: child) { return found }
        }
        return nil
    }

    private static func hostingScrollViewCount(in view: UIView) -> Int {
        let here = String(describing: type(of: view)).contains("HostingScrollView") ? 1 : 0
        return here + view.subviews.reduce(0) { $0 + hostingScrollViewCount(in: $1) }
    }

    private static func twoFormationDrill() -> DrillContent {
        fixture(tutorial: DrillTutorial(
            tutorialKind: .multiShot,
            formations: [
                TutorialFormation(
                    id: "f1", title: "球形 1",
                    sections: [TutorialSection(title: "第1杆·球形1独有", content: "球形1开篇")]
                ),
                TutorialFormation(
                    id: "f2", title: "球形 2",
                    sections: [TutorialSection(title: "第1杆·球形2独有", content: "球形2开篇")]
                ),
            ]
        ))
    }

    private static func singleFormationDrill() -> DrillContent {
        fixture(tutorial: DrillTutorial(
            tutorialKind: .multiShot,
            sections: [TutorialSection(title: "单球形正文", content: "只有一页")]
        ))
    }

    private static func fixture(tutorial: DrillTutorial) -> DrillContent {
        DrillContent(
            id: "drill_test_formation_scroll",
            nameZh: "滚动隔离夹具",
            nameEn: "Scroll Isolation Fixture",
            category: "accuracy",
            subcategory: "straight",
            ballType: ["chinese8"],
            level: "L0",
            difficulty: 1,
            isPremium: false,
            description: "test",
            coachingPoints: ["test"],
            standardCriteria: "test",
            sets: .init(defaultSets: 1, defaultBallsPerSet: 1),
            animation: DrillAnimation(
                cueBall: BallAnimation(start: CanvasPoint(x: 0.5, y: 0.25), path: []),
                targetBall: BallAnimation(start: CanvasPoint(x: 0.5, y: 0.43), path: []),
                pocket: "bottomCenter",
                cueDirection: CanvasPoint(x: 0.5, y: 0.0)
            ),
            tutorial: tutorial
        )
    }
}
