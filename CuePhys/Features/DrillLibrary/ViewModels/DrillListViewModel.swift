import Foundation
import SwiftData
import Combine
import SwiftUI

/// Both pickers index lowercase titles, including English aliases regardless of the device region.
struct DrillNameQuery {
    private let original: String
    private let lowercase: String
    private let locale: Locale

    init(_ text: String, locale: Locale = .current) {
        original = text
        lowercase = text.lowercased()
        self.locale = locale
    }

    func matches(_ indexedNames: [String]) -> Bool {
        // Always accept the same fold used to build the index (e.g. English I in Türkiye).
        // Also keep the device's casing rules for text entered on a local keyboard.
        original.isEmpty || indexedNames.contains {
            $0.contains(lowercase) || $0.range(of: original, options: .caseInsensitive, locale: locale) != nil
        }
    }
}

enum BallTypeFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case chinese8 = "中式台球"
    case nineBall = "9球"
    case universal = "通用"

    var id: String { rawValue }

    static let displayCases: [BallTypeFilter] = [.all, .chinese8, .nineBall]

    func matches(_ drill: DrillContent) -> Bool {
        switch self {
        case .all:
            return true
        case .chinese8:
            return drill.ballType.contains("chinese8") || drill.ballType.contains("universal")
        case .nineBall:
            return drill.ballType.contains("nineBall") || drill.ballType.contains("universal")
        case .universal:
            return drill.ballType.contains("universal")
        }
    }
}

/// Level chips for the drill library — labels / mapping aligned with Training Tab
/// `PlanLevelFilter`（入门/初级/中级/高级 ≈ L0–L3；高级含 L4）。
enum DrillLevelFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case beginner = "入门"
    case elementary = "初级"
    case intermediate = "中级"
    case advanced = "高级"

    var id: String { rawValue }

    func matches(_ level: String) -> Bool {
        switch self {
        case .all:
            return true
        case .beginner:
            return level == "L0"
        case .elementary:
            return level == "L1"
        case .intermediate:
            return level == "L2"
        case .advanced:
            return level == "L3" || level == "L4"
        }
    }
}

/// Corner-badge filters (E19 → v26 W0 → DR-067): tutorial template kind.
/// 「有精讲」已移除：全库 drill 均有精讲，该筛选项无区分度。
enum DrillBadgeFilter: String, CaseIterable, Identifiable {
    case all = "全部角标"
    case singleShotTutorial = "单杆技术课"
    case multiShotTutorial = "应用课"
    case rulesetTutorial = "规则流程课"

    var id: String { rawValue }

    /// Labels for the search-bar filter Menu (R2).
    var menuLabel: String {
        switch self {
        case .all: return "全部角标"
        case .singleShotTutorial: return DrillTutorialKind.singleShot.filterLabel
        case .multiShotTutorial: return DrillTutorialKind.multiShot.filterLabel
        case .rulesetTutorial: return DrillTutorialKind.ruleset.filterLabel
        }
    }

    /// Short label kept for tests / accessibility aliases.
    var chipLabel: String { menuLabel }

    func matches(_ drill: DrillContent) -> Bool {
        let kind = DrillTutorialKindResolver.resolve(for: drill)
        switch self {
        case .all:
            return true
        case .singleShotTutorial:
            return kind == .singleShot
        case .multiShotTutorial:
            return kind == .multiShot
        case .rulesetTutorial:
            return kind == .ruleset
        }
    }
}

@MainActor
final class DrillListViewModel: ObservableObject {
    @Published var drillsByCategory: [(category: DrillCategory, drills: [DrillContent])] = []
    @Published var searchText: String = ""
    @Published var ballTypeFilter: BallTypeFilter = .all
    @Published var categoryFilter: DrillCategory? = nil
    @Published var levelFilter: DrillLevelFilter = .all
    @Published var badgeFilter: DrillBadgeFilter = .all
    /// Counts distinct saved entry identities, including repeats in one session.
    @Published private(set) var practiceCounts: [String: Int] = [:]
    @Published var isLoading = true

    // Built from the loaded DTOs once, so typing does not decode lesson packets.
    private var searchNames: [String: [String]] = [:]

    static func searchableNames(_ drill: DrillContent) -> [String] {
        var names = [drill.nameZh, drill.nameEn]
        #if DEBUG
        names += CueDrillText.searchAliases(drill)
        #endif
        return names.map { $0.lowercased() }
    }

    private var allDrills: [DrillContent] = []
    private var cancellables = Set<AnyCancellable>()

    init() {
        let primary = Publishers.CombineLatest3($searchText, $ballTypeFilter, $categoryFilter)
        let secondary = Publishers.CombineLatest($levelFilter, $badgeFilter)
        primary.combineLatest(secondary)
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _, _ in
                self?.applyFilters()
            }
            .store(in: &cancellables)
    }

    func loadDrills() async {
        // 二次 .task 禁止出骨架：骨架与网格互斥会拆掉 ScrollView，返回后滚回顶部。
        if !allDrills.isEmpty { return }
        isLoading = true
        let service = DrillContentService.shared
        let drills = await service.loadFallbackDrills()
        searchNames = drills.reduce(into: [:]) { names, drill in
            names[drill.id] = Self.searchableNames(drill)
        }
        allDrills = drills
        applyFilters()
        // F-ST-03: drive the opacity transition declared on DrillListView.
        withAnimation(BTMotion.easeFast) {
            isLoading = false
        }
    }

    // A clear must publish the unsearched groups in the same update as the field.
    // The existing debounce always reads current filters, never a captured query.
    func setEnglishSearchText(_ text: String) {
        guard searchText != text else { return }
        searchText = text
        if text.isEmpty { applyFilters() }
    }

    func updatePracticeCounts(_ counts: [String: Int]) {
        guard counts != practiceCounts else { return }
        practiceCounts = counts
    }

    #if DEBUG
    func applyFiltersSync() { applyFilters() }
    #endif

    private func applyFilters() {
        var filtered = allDrills

        if !searchText.isEmpty {
            let query = DrillNameQuery(searchText)
            filtered = filtered.filter { query.matches(searchNames[$0.id] ?? []) }
        }

        filtered = filtered.filter { ballTypeFilter.matches($0) }

        if let categoryFilter {
            // 筛选命中主 ∪ 副（契约 §3.3 硬约束 2）；下面的分组仍只按主分类。
            filtered = filtered.filter { drill in
                drill.category == categoryFilter.rawValue
                    || (drill.secondaryCategories?.contains(categoryFilter.rawValue) ?? false)
            }
        }

        if levelFilter != .all {
            filtered = filtered.filter { levelFilter.matches($0.level) }
        }

        if badgeFilter != .all {
            filtered = filtered.filter { badgeFilter.matches($0) }
        }

        let grouped = Dictionary(grouping: filtered) { $0.category }

        drillsByCategory = DrillCategory.allCases.compactMap { cat in
            guard let drills = grouped[cat.rawValue], !drills.isEmpty else { return nil }
            return (category: cat, drills: drills)
        }
    }
}

/// The caller supplies saved sessions; owner filtering is also enforced here.
@MainActor
enum DrillPracticeCounts {
    static func make(sessions: [TrainingSession], ownerKey: String) -> [String: Int] {
        var seen: Set<UUID> = []
        var counts: [String: Int] = [:]
        for session in sessions where session.ownerKey == ownerKey {
            for entry in session.drillEntries where !entry.drillId.isEmpty {
                guard seen.insert(entry.id).inserted else { continue }
                counts[entry.drillId, default: 0] += 1
            }
        }
        return counts
    }
}

extension CueLanguage {
    func libraryCategory(_ category: DrillCategory) -> String {
        switch category {
        case .fundamentals: text(.historyBasicsShort)
        case .accuracy: text(.libraryAccuracy)
        case .cueAction: text(.libraryStroke)
        case .separation: text(.libraryAngles)
        case .positioning: text(.libraryPosition)
        case .forceControl: text(.librarySpeed)
        case .specialShots: text(.librarySpecial)
        case .combined: text(.libraryMixed)
        }
    }

    func libraryLevel(_ level: DrillLevel) -> String {
        switch level {
        case .L0: text(.summaryLevel0)
        case .L1: text(.summaryLevel1)
        case .L2: text(.summaryLevel2)
        case .L3: text(.summaryLevel3)
        case .L4: text(.summaryLevel4)
        }
    }

    func libraryTitle(_ key: Key, _ title: String) -> String {
        text(key).replacingOccurrences(of: "{title}", with: title)
    }
}
