import Foundation
import Combine

/// Two independent appearances; "none" is derived, never a third stored flag.
/// This is page-only and intentionally absent from TablePreferenceField.allCases.
struct GhostBallStyle: Equatable {
    var ring = true
    var sphere = false
    static let `default` = Self()
    static let none = Self(ring: false, sphere: false)

    enum Choice: String, CaseIterable {
        case none, ring, sphere
        var title: String {
            switch self {
            case .none: return "无假想球"
            case .ring: return "2D 虚线圈"
            case .sphere: return "3D 半透明球"
            }
        }
    }
    func isSelected(_ choice: Choice) -> Bool {
        switch choice {
        case .none: return !ring && !sphere
        case .ring: return ring
        case .sphere: return sphere
        }
    }
    func selecting(_ choice: Choice) -> Self {
        switch choice {
        case .none: return .none
        case .ring: return Self(ring: !ring, sphere: sphere)
        case .sphere: return Self(ring: ring, sphere: !sphere)
        }
    }
    var summary: String {
        switch (ring, sphere) {
        case (false, false): return "无"
        case (true, false): return "2D"
        case (false, true): return "3D"
        case (true, true): return "2D＋3D"
        }
    }
}

extension TablePreferencePage {
    /// Explicit opt-in prevents assessment, template and export routes gaining answers.
    var ghostBallPage: Self? {
        switch self {
        case .multiBallPractice3D: return .multiBallPractice
        case .sceneAiming3D: return .sceneAiming2D
        case .sceneAiming2D: return self
        case .accuracy3D: return .accuracy2D
        case .accuracy2D: return self
        case .separationPractice3D: return .separationPractice2D
        case .twoBallPractice3D: return .twoBallPractice2D
        case .threeBallPractice3D: return .threeBallPractice2D
        case .kBallPractice3D: return .kBallPractice2D
        case .separationAngleAtlas, .cushionEnglishAtlas, .separationPractice2D,
             .twoBallPractice2D, .threeBallPractice2D, .kBallPractice2D: return self
        case .angleDynamic, .dailyClearance, .composer, .snakePractice,
             .multiBallPractice, .customFormationPractice, .drillTryout,
             .silu, .planThree, .bankShot, .diamondSystem, .masseJump: return self
        default: return nil
        }
    }
    var ghostBallReference: String {
        switch self {
        case .dailyClearance, .composer, .snakePractice, .multiBallPractice,
             .multiBallPractice3D, .customFormationPractice, .drillTryout,
             .silu, .planThree, .bankShot, .diamondSystem, .masseJump: return "预测碰撞位置"
        default: return "几何接触参考"
        }
    }

    /// The two multi-ball routes share the same display choice, even before the
    /// training-view migration. Other routes without this aid keep their own visuals.
    var targetContactPointPage: Self? {
        switch self {
        case .multiBallPractice3D: return .multiBallPractice
        case .dailyClearance, .snakePractice, .multiBallPractice, .composer, .drillTryout,
             .customFormationPractice, .bankShot, .diamondSystem, .silu, .planThree,
             .angleDynamic, .separationAngleAtlas, .cushionEnglishAtlas: return self
        default: return nil
        }
    }

    var fields: Set<TablePreferenceField> {
        switch self {
        case .massePractice, .jumpPractice: return [.grid, .transparency, .closeup]
        case .masseJump: return [.grid, .transparency, .trajectory, .shows3DTrajectory]
        case .diamondSystem: return Set(TablePreferenceField.allCases).subtracting([.closeup, .separation])
        case .multiBallPractice, .multiBallPractice3D: return Set(TablePreferenceField.allCases)
        case .sceneAiming2D, .sceneAiming3D: return [.view3D, .grid]
        case .separationPractice2D, .separationPractice3D, .kickPractice2D, .kickPractice3D, .kBallPractice2D, .kBallPractice3D, .twoBallPractice2D, .twoBallPractice3D, .threeBallPractice2D, .threeBallPractice3D: return [.view3D, .grid, .transparency]
        case .defensePractice2D, .defensePractice3D, .accuracy2D, .accuracy3D, .bankPractice2D, .bankPractice3D: return [.view3D, .grid, .transparency, .closeup]
        case .aimPointScene2D, .aimPointScene3D: return [.view3D, .grid, .closeup]
        case .pocketTolerance, .angleDynamic, .separationAngleAtlas, .cushionEnglishAtlas,
             .drillDetailPreview, .drillRecordPreview: return [.view3D, .grid]
        default: return Set(TablePreferenceField.allCases)
        }
    }
}

enum TablePreferenceField: String, CaseIterable, Codable {
    case view3D, grid, closeup, transparency, trajectory, shows3DTrajectory, separation, rehearsal
    var title: String {
        switch self {
        case .view3D: return "默认视图"
        case .grid: return "台面网格 4×8"
        case .closeup: return "瞄准特写"
        case .transparency: return "打点盘透明度"
        case .trajectory: return "轨迹档位"
        case .shows3DTrajectory: return "3D 显示轨迹"
        case .separation: return "分离角辅助线"
        case .rehearsal: return "运杆演示"
        }
    }
    var initialValue: Double { self == .transparency ? 0.5 : (self == .shows3DTrajectory ? 1 : 0) }
    func initialValue(for page: TablePreferencePage?) -> Double {
        if page == .masseJump, self == .view3D { return 1 }
        guard self == .closeup else { return initialValue }
        switch page {
        case .massePractice, .jumpPractice, .aimPointScene2D, .aimPointScene3D, .accuracy2D, .accuracy3D,
             .bankPractice2D, .bankPractice3D, .defensePractice2D, .defensePractice3D,
             .multiBallPractice, .multiBallPractice3D, .snakePractice, .composer,
             .customFormationPractice, .silu, .bankShot:
            return 1
        default:
            return initialValue
        }
    }
    func validated(_ value: Double) -> Double {
        guard value.isFinite else { return initialValue }
        if self == .transparency { return min(1, max(0, value)) }
        if self == .trajectory { return [0, 1, 2].contains(value) ? value : initialValue }
        return value == 1 ? 1 : 0
    }
}

/// Visibility of standard-answer lines after a successful accuracy shot.
struct AccuracyReviewLines: Equatable {
    var aim = true
    var pocket = true
}

/// A value snapshot can be held by a scene throughout an active shot. Applying it
/// never loads a board, touches scores, or restarts a physics/playback operation.
struct TablePreferenceSnapshot: Equatable {
    /// Nil keeps the page's existing teaching, assessment or preview contract.
    var showsTargetContactPoint: Bool?
    var ghostBallStyle: GhostBallStyle?
    /// Page-only answer preferences; never enable an assessment's live assists.
    var accuracyReviewLines: AccuracyReviewLines?
    var values: [TablePreferenceField: Double] = [:]
    subscript(_ field: TablePreferenceField) -> Double { values[field] ?? field.initialValue }
    func enabled(_ field: TablePreferenceField) -> Bool { self[field] == 1 }
    var trajectoryDetail: TrajectoryDetail { TrajectoryDetail(rawValue: Int(self[.trajectory])) ?? .full }
}

@MainActor
final class TablePreferencesStore: ObservableObject {
    static let shared: TablePreferencesStore = {
        #if DEBUG
        if let domain = ProcessInfo.processInfo.environment["TABLE_PREFERENCES_TEST_DOMAIN"],
           let defaults = UserDefaults(suiteName: "TablePreferencesTests." + domain) {
            return TablePreferencesStore(defaults: defaults)
        }
        #endif
        return TablePreferencesStore()
    }()
    static let storageKey = "tablePreferences.v1"
    /// Kept outside the general archive so a damaged page setting cannot reset other pages.
    static let angleGridStorageKey = "angleDynamic.grid.v1"
    private static let angleMultipleTargetsKey = "angleDynamic.multipleTargets"
    var angleMultipleTargetsEnabled: Bool { defaults.bool(forKey: Self.angleMultipleTargetsKey) }
    func setAngleMultipleTargetsEnabled(_ enabled: Bool) {
        guard angleMultipleTargetsEnabled != enabled else { return }
        defaults.set(enabled, forKey: Self.angleMultipleTargetsKey)
        revision &+= 1
    }

    private(set) var angleGridConfiguration = AngleGridConfiguration()
    private struct Archive: Codable {
        var version = 1
        var general: [String: Double] = [:]
        var pages: [String: [String: Double]] = [:]
        var automaticRecommendations: [String: Bool]?
        var mergedTraining: [String: [String: Double]]?
    }
    private let defaults: UserDefaults
    private var archive: Archive
    @Published private(set) var revision: UInt64 = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(Archive.self, from: data), saved.version == 1 {
            archive = saved
        } else {
            archive = Self.migrate(defaults)
            persist()
        }
        migrateGhostBallStyle()
        if defaults.object(forKey: Self.angleGridStorageKey) != nil {
            do {
                guard let data = defaults.data(forKey: Self.angleGridStorageKey) else { throw CocoaError(.coderReadCorrupt) }
                angleGridConfiguration = try JSONDecoder().decode(AngleGridConfiguration.self, from: data)
            }
            catch { PracticeRecoveryDiagnostics.record(error, stage: "angleGrid.preferences") }
        }
    }

    func setAngleGridConfiguration(_ configuration: AngleGridConfiguration) {
        guard let data = try? JSONEncoder().encode(configuration) else { return }
        defaults.set(data, forKey: Self.angleGridStorageKey)
        angleGridConfiguration = configuration
        revision &+= 1
    }

    /// Choose a source once; keep both legacy dictionaries as a reversible backup.
    func beginTraining(_ project: TrainingProject, source3D: Bool) -> Bool {
        if archive.mergedTraining?[project.rawValue] == nil {
            let source = source3D ? project.page3D : project.page2D
            var values = archive.pages[source.rawValue] ?? [:]
            values[TablePreferenceField.view3D.rawValue] = source3D ? 1 : (archive.general[TablePreferenceField.view3D.rawValue] ?? 0)
            if archive.mergedTraining == nil { archive.mergedTraining = [:] }
            archive.mergedTraining?[project.rawValue] = values
            persist()
        }
        return snapshot(for: project.page2D).enabled(.view3D)
    }

    // This is a page-only preference. The two multi-ball entry views share one key.
    func automaticRecommendation(for page: TablePreferencePage) -> Bool {
        let key = page == .multiBallPractice3D ? TablePreferencePage.multiBallPractice : page
        return archive.automaticRecommendations?[key.rawValue] ?? true
    }

    func setAutomaticRecommendation(_ enabled: Bool, for page: TablePreferencePage) {
        let key = page == .multiBallPractice3D ? TablePreferencePage.multiBallPractice : page
        if archive.automaticRecommendations == nil { archive.automaticRecommendations = [:] }
        archive.automaticRecommendations?[key.rawValue] = enabled
        persist()
        revision &+= 1
    }

    func setTargetContactPoint(_ enabled: Bool, for page: TablePreferencePage) {
        guard let key = page.targetContactPointPage else { return }
        archive.pages[key.rawValue, default: [:]]["targetContactPoint"] = enabled ? 1 : 0
        persist()
        revision &+= 1
    }

    func setGhostBallStyle(_ style: GhostBallStyle, for page: TablePreferencePage) {
        guard let key = page.ghostBallPage,
              snapshot(for: page).ghostBallStyle != style else { return }
        archive.pages[key.rawValue, default: [:]]["ghostRing"] = style.ring ? 1 : 0
        archive.pages[key.rawValue, default: [:]]["ghostSphere"] = style.sphere ? 1 : 0
        persist()
        revision &+= 1
    }

    func resetGhostBallStyle(for page: TablePreferencePage) {
        setGhostBallStyle(.default, for: page)
    }

    func setAccuracyReviewLines(_ lines: AccuracyReviewLines, for page: TablePreferencePage) {
        guard page == .accuracy2D || page == .accuracy3D else { return }
        let key = TablePreferencePage.accuracy2D.rawValue
        archive.pages[key, default: [:]]["reviewAimLine"] = lines.aim ? 1 : 0
        archive.pages[key, default: [:]]["reviewPocketLine"] = lines.pocket ? 1 : 0
        persist()
        revision &+= 1
    }

    /// Migrate even when the main archive already exists. Missing legacy keys use
    /// independent defaults; explicit false/false must remain none. Keep old keys.
    private func migrateGhostBallStyle() {
        let key = TablePreferencePage.angleDynamic.rawValue
        guard archive.pages[key]?["ghostStyleMigrated"] != 1 else { return }
        if archive.pages[key]?["ghostRing"] == nil {
            let enabled = defaults.object(forKey: "angleDynamic.showsGhost") as? Bool ?? true
            archive.pages[key, default: [:]]["ghostRing"] = enabled ? 1 : 0
        }
        if archive.pages[key]?["ghostSphere"] == nil {
            let enabled = defaults.object(forKey: "angleDynamic.showsGhost3D") as? Bool ?? false
            archive.pages[key, default: [:]]["ghostSphere"] = enabled ? 1 : 0
        }
        archive.pages[key, default: [:]]["ghostStyleMigrated"] = 1
        persist()
    }

    var general: TablePreferenceSnapshot { snapshot(page: nil) }
    func snapshot(for page: TablePreferencePage) -> TablePreferenceSnapshot { snapshot(page: page) }
    private func snapshot(page: TablePreferencePage?) -> TablePreferenceSnapshot {
        var result = TablePreferenceSnapshot()
        if page == .accuracy2D || page == .accuracy3D {
            let values = archive.pages[TablePreferencePage.accuracy2D.rawValue]
            result.accuracyReviewLines = .init(
                aim: values?["reviewAimLine"].map { $0 == 1 } ?? true,
                pocket: values?["reviewPocketLine"].map { $0 == 1 } ?? true)
        }
        if let key = page?.targetContactPointPage {
            result.showsTargetContactPoint = archive.pages[key.rawValue]?["targetContactPoint"] == 1
        }
        if let key = page?.ghostBallPage {
            result.ghostBallStyle = GhostBallStyle(
                ring: archive.pages[key.rawValue]?["ghostRing"].map { $0 == 1 } ?? true,
                sphere: archive.pages[key.rawValue]?["ghostSphere"].map { $0 == 1 } ?? false)
        }
        for field in TablePreferenceField.allCases {
            guard page == nil || page!.fields.contains(field) else { continue }
            // Rehearsal is controlled only by My → Settings; ignore legacy page overrides.
            let local = field == .rehearsal ? nil : page.flatMap { page in
                if let project = page.trainingProject, let values = archive.mergedTraining?[project.rawValue] {
                    return values[field.rawValue]
                }
                return archive.pages[page.rawValue]?[field.rawValue]
            }
            result.values[field] = field.validated(local ?? archive.general[field.rawValue] ?? field.initialValue(for: page))
        }
        return result
    }

    /// Explicit user action: same-value applications intentionally publish too.
    func apply(_ field: TablePreferenceField, value: Double, to page: TablePreferencePage? = nil) {
        guard page == nil || (field != .rehearsal && page!.fields.contains(field)) else { return }
        write(field, value: field.validated(value), page: page)
        if field == .trajectory { write(.shows3DTrajectory, value: 1, page: page) }
        persist()
        revision &+= 1
    }
    func reapply(_ field: TablePreferenceField) { apply(field, value: general[field]) }
    private func write(_ field: TablePreferenceField, value: Double, page: TablePreferencePage?) {
        if let page {
            if let project = page.trainingProject, archive.mergedTraining?[project.rawValue] != nil {
                archive.mergedTraining?[project.rawValue]?[field.rawValue] = value
            } else { archive.pages[page.rawValue, default: [:]][field.rawValue] = value }
        } else {
            archive.general[field.rawValue] = value
            for project in TrainingProject.allCases { archive.mergedTraining?[project.rawValue]?[field.rawValue] = nil }
            for page in TablePreferencePage.allCases where page.fields.contains(field) {
                archive.pages[page.rawValue]?[field.rawValue] = nil
            }
        }
    }
    private func persist() {
        guard let data = try? JSONEncoder().encode(archive) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    /// Read old values once; do not rewrite/delete them or invoke a global action.
    private static func migrate(_ defaults: UserDefaults) -> Archive {
        var result = Archive()
        let globals: [(TablePreferenceField, String)] = [(.grid, "showTableGrid"),
            (.closeup, PracticeStorageKey.showAimCloseup), (.trajectory, "trajectoryDetail"),
            (.separation, "showSeparationAngle"), (.rehearsal, "cueRehearsalEnabled")]
        for (field, key) in globals {
            if let value = defaults.object(forKey: key) as? NSNumber {
                result.general[field.rawValue] = field.validated(value.doubleValue)
            }
        }
        let legacy: [(TablePreferencePage, String, String)] = [
            (.dailyClearance, "dailyClearance.spinDiscTransparency", "dailyClearance.3DTrajectoryHidden"),
            (.freePlay, "freePlay.spinDiscTransparency", "freePlay.3DTrajectoryHidden"),
            (.shotSimulation, "shotSimulation.spinDiscTransparency", "shotSimulation.3DTrajectoryHidden"),
            (.snakePractice, "snakePractice.spinDiscTransparency", "snakePractice.3DTrajectoryHidden"),
            (.composer, "composer.spinDiscTransparency", "composer.3DTrajectoryHidden"),
            (.drillTryout, "composer.spinDiscTransparency", "composer.3DTrajectoryHidden"),
            (.bankShot, "bankKick.spinTransparency", "bankKick.hides3DAssists"),
            (.diamondSystem, "bankKick.spinTransparency", "bankKick.hides3DAssists"),
            (.silu, "silu.spinTransparency", "silu.hides3DAssists"),
            (.planThree, "planthree.spinTransparency", "planthree.hides3DAssists")]
        for (page, opacity, hidden) in legacy {
            if let value = defaults.object(forKey: opacity) as? NSNumber {
                result.pages[page.rawValue, default: [:]][TablePreferenceField.transparency.rawValue] = TablePreferenceField.transparency.validated(value.doubleValue)
            }
            if let value = defaults.object(forKey: hidden) as? Bool {
                result.pages[page.rawValue, default: [:]][TablePreferenceField.shows3DTrajectory.rawValue] = value ? 0 : 1
            }
        }
        if let view3D = defaults.object(forKey: "snakePractice.view3D") as? Bool {
            result.pages[TablePreferencePage.snakePractice.rawValue, default: [:]][TablePreferenceField.view3D.rawValue] = view3D ? 1 : 0
        }
        return result
    }
}
