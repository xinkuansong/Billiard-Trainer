import Foundation
import SwiftUI
import SwiftData
import UIKit
import AudioToolbox

// MARK: - Supporting Types

struct ActiveDrill: Identifiable {
    let id: UUID
    let drillId: String
    let nameZh: String
    let description: String
    let coachingPoints: [String]
    /// 展开后的组序列（球形 1 轮 1 → … → 球形 N 轮 M，v31 R6）。异构多球形时逐组球数不同。
    let plannedSets: [PlannedTrainingSet]
    let phaseType: String
    let phaseZh: String
    let animation: DrillAnimation?
    let level: DrillLevel?
    /// 内容分类，决定录入单位语义（契约 §5.2）。内容缺失时为空串。
    let category: String
    let subcategory: String
    /// 达标说明原文，保存时快照进 `DrillEntry.criteriaText`（契约 §6.5）。
    let standardCriteria: String

    /// made/target 的单位（契约 §5.2："球" | "局" | "次"）。
    var unitLabel: String {
        DrillUnitLabel.label(category: category, subcategory: subcategory)
    }

    /// 组数 = 展开后的组序列长度。
    var sets: Int { plannedSets.count }
    /// 首组球数。异构多球形下**不代表全部组**，仅供「加一组」等回落场景。
    var ballsPerSet: Int { plannedSets.first?.targetBalls ?? 0 }

    init(
        drillId: String,
        nameZh: String,
        description: String = "",
        coachingPoints: [String] = [],
        plannedSets: [PlannedTrainingSet],
        phaseType: String = "free",
        phaseZh: String = "自由训练",
        animation: DrillAnimation? = nil,
        level: DrillLevel? = nil,
        category: String = "",
        subcategory: String = "",
        standardCriteria: String = ""
    ) {
        self.id = UUID()
        self.drillId = drillId
        self.nameZh = nameZh
        self.description = description
        self.coachingPoints = coachingPoints
        self.plannedSets = plannedSets
        self.phaseType = phaseType
        self.phaseZh = phaseZh
        self.animation = animation
        self.level = level
        self.category = category
        self.subcategory = subcategory
        self.standardCriteria = standardCriteria
    }

    /// 同构组序列的便捷构造（无球形维度）：预览与不涉及球形的场景用。
    init(
        drillId: String,
        nameZh: String,
        description: String = "",
        coachingPoints: [String] = [],
        sets: Int,
        ballsPerSet: Int,
        phaseType: String = "free",
        phaseZh: String = "自由训练",
        animation: DrillAnimation? = nil,
        level: DrillLevel? = nil,
        category: String = "",
        subcategory: String = "",
        standardCriteria: String = ""
    ) {
        self.init(
            drillId: drillId,
            nameZh: nameZh,
            description: description,
            coachingPoints: coachingPoints,
            plannedSets: PlannedTrainingSet.uniform(rounds: sets, targetBalls: ballsPerSet),
            phaseType: phaseType,
            phaseZh: phaseZh,
            animation: animation,
            level: level,
            category: category,
            subcategory: subcategory,
            standardCriteria: standardCriteria
        )
    }
}

/// 录入单位语义（契约 §5.2，只影响展示文案，不参与任何计算）。
///
/// 取值依据是各 drill `standardCriteria` 原文里的量词，不是猜测：
/// - `ghostGame`（c065）原文「10 局 Ghost Game 中赢 3 局以上」→「局」；
/// - `runOut` / `nineBallClear` / `comboPosition` / `keyBall`（c037/c039/c064/c067/c068）
///   原文以「10 组中 N 组…」计，`breakShot` / `clearance` / `safety` / `escape`
///   （c060/c061/c066/c070）原文以「10 次…中 N 次」计 → 统一为「次」
///   （契约 §5.2 只允许 球/局/次 三值，「组」归入「次」）；
/// - 其余（含 `snakeDrill` / `advancedSnake`，原文为「8 球或 10 球蛇彩连续完成 6 颗以上」）
///   均以球计 →「球」。
enum DrillUnitLabel {
    static func label(category: String, subcategory: String) -> String {
        switch subcategory {
        case "ghostGame":
            return "局"
        case "runOut", "nineBallClear", "comboPosition", "keyBall",
             "breakShot", "clearance", "safety", "escape":
            return "次"
        default:
            return "球"
        }
    }
}

enum TrainingMode: Identifiable {
    /// `planId` = 当前激活计划的 `UserActivePlan.planId`（官方计划 id 或自定义计划 UUID 串）。
    /// 落 `TrainingSession.planId`，是「按完成推进计划」的判定依据。
    case plan(drills: [TodayDrillItem], planId: String?)
    case scheduled(ScheduledTrainingBlock)
    case scheduledSequence([ScheduledTrainingBlock])
    case free

    var id: String {
        switch self {
        case .plan: return "plan"
        case .scheduledSequence(let blocks): return "sequence:" + blocks.map { $0.scheduleItemID.uuidString }.joined(separator: ":")
        case .scheduled(let block): return "scheduled:\(block.scheduleItemID.uuidString)"
        case .free: return "free"
        }
    }

    var planId: String? {
        switch self {
        case .plan(_, let planId): return planId
        case .scheduled(let block): return block.planID
        case .scheduledSequence, .free: return nil
        }
    }

    var scheduledBlocks: [ScheduledTrainingBlock] {
        switch self {
        case .scheduled(let block): return [block]
        case .scheduledSequence(let blocks): return blocks
        default: return []
        }
    }
}

/// Immutable launch value for one persisted item in today's queue.
struct ScheduledTrainingBlock {
    enum DecodeError: Error { case invalidPayload }

    let ownerKey: String?
    let scheduleItemID: UUID
    let sourceKind: String
    let sourceID: String
    let sourceParentID: String?
    let sourceTitle: String
    let trainingTitle: String
    let sourceSubtitle: String?
    let payloadVersion: Int
    let payloadSnapshot: Data
    let progressRole: String
    let planID: String?
    let lessonID: String?
    let drills: [ScheduledDrillSnapshot]
    let allowsCurrentDrillNames: Bool

    init(item: TodayScheduleItem, hasLinkedSession: Bool = false) throws {
        guard item.payloadVersion == 1 else { throw DecodeError.invalidPayload }
        allowsCurrentDrillNames = CueScheduledDrillNames.allowsCurrentNames(item, hasLinkedSession: hasLinkedSession)
        ownerKey = item.schedule?.ownerKey
        scheduleItemID = item.id
        sourceKind = item.sourceKind
        sourceID = item.sourceId
        sourceParentID = item.sourceParentId
        sourceTitle = item.sourceTitleSnapshot
        sourceSubtitle = item.sourceSubtitleSnapshot
        payloadVersion = item.payloadVersion
        payloadSnapshot = item.payloadSnapshot
        progressRole = item.progressRole
        planID = item.planId
        lessonID = item.lessonId

        let decoder = JSONDecoder()
        switch item.sourceKind {
        case TodayScheduleSourceKind.officialLesson:
            let payload = try decoder.decode(ScheduledLessonPayload.self, from: item.payloadSnapshot)
            guard payload.version == payloadVersion else { throw DecodeError.invalidPayload }
            trainingTitle = payload.planTitle
            drills = payload.drills ?? Self.resolve(lesson: payload.lesson)
            // Compare both parts of this snapshot, never today's bundle. A truncated
            // prefix must not be launchable as a complete lesson from any entry point.
            let planned = payload.lesson.phases.flatMap { $0.drills.map(\.drillId) }
            guard drills.map(\.drillID) == planned else { throw DecodeError.invalidPayload }
        case TodayScheduleSourceKind.template:
            let payload = try decoder.decode(ScheduledTemplatePayload.self, from: item.payloadSnapshot)
            guard payload.version == payloadVersion else { throw DecodeError.invalidPayload }
            trainingTitle = payload.title
            drills = payload.resolvedDrills ?? payload.drills.map {
                Self.resolve(
                    drillID: $0.drillID, name: $0.drillName,
                    dose: PlanDrillDose(roundsPerFormation: $0.roundsPerFormation),
                    phaseType: "focused", phaseTitle: "专项训练"
                )
            }
            guard drills.map(\.drillID) == payload.drills.map(\.drillID) else { throw DecodeError.invalidPayload }
        case TodayScheduleSourceKind.libraryDrill:
            let payload = try decoder.decode(ScheduledLibraryDrillPayload.self, from: item.payloadSnapshot)
            guard payload.version == payloadVersion else { throw DecodeError.invalidPayload }
            trainingTitle = "自由训练"
            drills = [payload.resolvedDrill ?? Self.resolve(
                drillID: payload.drillID, name: payload.title,
                dose: PlanDrillDose(roundsPerFormation: payload.roundsPerFormation),
                phaseType: "focused", phaseTitle: "动作库"
            )]
            guard drills.first?.drillID == payload.drillID else { throw DecodeError.invalidPayload }
        default:
            throw DecodeError.invalidPayload
        }
        guard !drills.isEmpty else { throw DecodeError.invalidPayload }
    }

    private static func resolve(lesson: PlanLesson) -> [ScheduledDrillSnapshot] {
        lesson.phases.flatMap { phase in
            phase.drills.map {
                resolve(drillID: $0.drillId, name: $0.drillId, dose: $0.dose,
                        phaseType: phase.type, phaseTitle: phase.typeZh)
            }
        }
    }

    private static func resolve(
        drillID: String, name: String, dose: PlanDrillDose?,
        phaseType: String, phaseTitle: String
    ) -> ScheduledDrillSnapshot {
        let content = DrillContentService.decodeDrillFromBundle(id: drillID)
        let resolved = TrainingDoseResolver.resolve(
            content: content, dose: dose,
            formationOptions: TrainingDoseResolver.formationOptions(forDrillId: drillID)
        )
        return ScheduledDrillSnapshot(
            drillID: drillID, name: content?.nameZh ?? name,
            description: content?.description ?? "", coachingPoints: content?.coachingPoints ?? [],
            sets: resolved.plannedSets.map(ScheduledSetSnapshot.init),
            phaseType: phaseType, phaseTitle: phaseTitle, animation: content?.animation,
            level: content?.level, category: content?.category ?? "",
            subcategory: content?.subcategory ?? "", standardCriteria: content?.standardCriteria ?? ""
        )
    }
}

enum TrainingPhase: Equatable {
    case active
    case note
    case summary
}

struct DrillSummary: Identifiable {
    let id: UUID
    let drillId: String
    let nameZh: String
    let level: DrillLevel?
    let totalBallsMade: Int
    let totalBallsPossible: Int
    let sets: [SetResult]
    /// 本项心得（`DrillEntry.note`）。空或纯空白不上屏。
    let note: String

    struct SetResult: Identifiable {
        let id: Int
        let madeBalls: Int
        let targetBalls: Int
        var unitLabel: String = ""
        var isCompleted = false
    }

    var successRate: Double {
        guard totalBallsPossible > 0 else { return 0 }
        return Double(totalBallsMade) / Double(totalBallsPossible)
    }

    init(
        id: UUID,
        drillId: String,
        nameZh: String,
        level: DrillLevel?,
        totalBallsMade: Int,
        totalBallsPossible: Int,
        sets: [SetResult],
        note: String = ""
    ) {
        self.id = id
        self.drillId = drillId
        self.nameZh = nameZh
        self.level = level
        self.totalBallsMade = totalBallsMade
        self.totalBallsPossible = totalBallsPossible
        self.sets = sets
        self.note = note
    }
}

/// 本项 / 整场心得的上屏判定：纯空白不上屏，展示用去首尾空白后的正文。
enum TrainingItemNote {
    static func visible(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// One occurrence of a drill in the open training session. These choices never
/// become app preferences, saved history or part of the drill definition.
@MainActor @Observable
final class DrillRecordOptions {
    var showBallTable = true
    var showSuccessRate = true
    var showSetTimer = true {
        didSet {
            if showSetTimer != oldValue { setStartedAt = showSetTimer ? Date() : nil }
        }
    }
    private var setStartedAt: Date?

    func appear(now: Date = Date()) {
        if showSetTimer && setStartedAt == nil { setStartedAt = now }
    }

    func disappear(minimized: Bool) {
        if !minimized { setStartedAt = nil }
    }

    /// Keep the original wall-clock interval, including time spent minimized.
    func finishInterval(now: Date = Date()) -> TimeInterval? {
        guard showSetTimer else { return nil }
        defer { setStartedAt = now }
        return setStartedAt.map { now.timeIntervalSince($0) }
    }
}

// MARK: - ViewModel

@MainActor
final class ActiveTrainingViewModel: ObservableObject {
    let mode: TrainingMode
    let ownerKey: String
    private let access: ProContentAccess
    private let accessSessionRevision: Int
    private var startedBlockIDs: Set<UUID> = []
    private var recordOptionsByID: [UUID: DrillRecordOptions] = [:]

    func recordOptions(for drill: ActiveDrill) -> DrillRecordOptions {
        if let existing = recordOptionsByID[drill.id] { return existing }
        let options = DrillRecordOptions()
        recordOptionsByID[drill.id] = options
        return options
    }

    var hasCurrentOwner: Bool {
        ownerKey == CurrentOwnerContext.shared.ownerKey
            && accessSessionRevision == SubscriptionManager.shared.accessSessionRevision
    }

    @Published var drills: [ActiveDrill] = []
    @Published var currentDrillIndex: Int = 0 {
        didSet {
            if !(drills.isEmpty && currentDrillIndex == 0),
               currentDrillIndex != oldValue && !authorizeDrill(at: currentDrillIndex) {
                currentDrillIndex = oldValue
            }
        }
    }
    @Published var elapsedSeconds: Int = 0
    @Published var isTimerRunning: Bool = false
    @Published var isTimerSkipped: Bool = false
    let trainingTitle: String
    @Published var isLoading: Bool = true
    @Published var showDrillPicker: Bool = false
    @Published private(set) var hasStartedTimer = false
    @Published var showEndConfirm: Bool = false
    @Published var trainingPhase: TrainingPhase = .active
    @Published var trainingNote: String = ""
    @Published var isEditingTrainingNote = false
    enum SaveFailure {
        case message(CueLanguage.Key)
        case invalidScores(Int)
        case underlying(String)

        static func access(_ error: Error) -> Self {
            if let failure = error as? ProContentAccess.Failure {
                return .message(failure.messageKey)
            }
            return .underlying(error.localizedDescription)
        }

        func text(in language: CueLanguage) -> String {
            switch self {
            case .message(let key): return language.text(key)
            case .invalidScores(let count):
                return language.historyNumber(count == 1 ? .historyOneInvalid : .historyManyInvalid, count)
            case .underlying(let description): return description
            }
        }
    }
    @Published var saveFailure: SaveFailure?
    var saveError: String? { saveFailure?.text(in: .simplified) }
    @Published var didSaveSuccessfully: Bool = false
    private(set) var savedSessionDate: Date?
    var opensHistoryOnDismiss = false
    @Published var showingOverview: Bool = true

    // Stable identities preserve course ownership when drills are removed or appended.
    private var scheduledDrillOwners: [UUID: UUID] = [:]
    private var scheduledRequiredDrillIDs: [UUID: Set<UUID>] = [:]

    #if DEBUG
    // A sequence can contain different revisions of the same drill. Bind the
    // verified text to this row once, never to a content ID or mutable index.
    private var verifiedPlanID: String?
    private var currentDrillNames: [UUID: [CueLanguage: String]] = [:]

    private func captureDrillNames(id: UUID, resolve: (CueLanguage) -> String?) {
        for language in CueLanguage.allCases where language != .simplified {
            if let name = resolve(language) {
                currentDrillNames[id, default: [:]][language] = name
            }
        }
    }
    #endif

    func currentPlanText(language: CueLanguage) -> CuePlanText {
        #if DEBUG
        if hasCurrentOwner, !didSaveSuccessfully, let verifiedPlanID {
            return .resolve(planID: verifiedPlanID, language: language)
        }
        #endif
        return .resolve(planID: "", language: language)
    }

    func currentDrillName(id: UUID, language: CueLanguage) -> String? {
        #if DEBUG
        guard language != .simplified, !didSaveSuccessfully, hasCurrentOwner else { return nil }
        return currentDrillNames[id]?[language]
        #else
        return nil
        #endif
    }

    // Recording state per drill
    @Published var drillSetsData: [[DrillSetData]] = []
    @Published var drillNotes: [String] = []
    /// 每个 drill 的可选球形（多球形 drill 才非空；单球形不出选择 UI）。
    @Published var drillFormations: [[DrillFormationOption]] = []

    // Session-scoped UI placement survives cover dismissal, never enters saved training data.
    let minimizedPillPosition = BTTrainingPillPosition()
    let restPillPosition = BTTrainingPillPosition()

    // Rest timer
    @Published var restDuration: Int = 60
    @Published var restSecondsRemaining: Int = 0
    @Published var isRestTimerActive: Bool = false
    @Published var isRestOverlayMinimized: Bool = false
    @Published var restTotalSeconds: Int = 0

    private var timerTask: Task<Void, Never>?
    private var restTimer: DispatchSourceTimer?
    private var restCompletionTask: Task<Void, Never>?
    private let playRestCountdownFeedback: () -> Void
    private let playRestCompletionFeedback: () -> Void
    private var lastRestCueSecond: Int?
    private var pendingDrillAdvance: Int?
    private let liveActivityManager: any RestTimerLiveActivityManaging
    private let saveAction: @Sendable (ModelContext) throws -> Void
    private var trainingSaveInFlight = false
    #if DEBUG && targetEnvironment(simulator)
    private var didInjectSummaryFailure = false
    #endif

    private var hasLoaded = false
    // 只对整课用时使用连续时钟。休息通知仍按原有截止日期调度。
    var trainingNow: () -> ContinuousClock.Instant = { .now }
    private var timerStart: ContinuousClock.Instant?
    private var accumulatedBeforePause: Duration = .zero
    private var restEndDate: Date?
    private var restLanguage = CueLanguage.simplified
    private var restDrill: (original: String, names: [CueLanguage: String])?
    private var restAppActive = true

    var currentDrill: ActiveDrill? {
        guard !drills.isEmpty, currentDrillIndex >= 0, currentDrillIndex < drills.count else { return nil }
        return drills[currentDrillIndex]
    }

    var formattedTime: String {
        let h = elapsedSeconds / 3600
        let m = (elapsedSeconds % 3600) / 60
        let s = elapsedSeconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    /// Cross-tab pill is session chrome only; rest lives on the session page.
    var floatingIndicatorSeconds: Int { elapsedSeconds }

    var floatingIndicatorTitle: String { "继续" }

    var shouldShowRestOverlay: Bool {
        isRestTimerActive && !isRestOverlayMinimized
    }

    var showsMinimizedRestChip: Bool {
        isRestTimerActive && isRestOverlayMinimized
    }

    var progressText: String {
        guard !drills.isEmpty else { return "" }
        let completedSets = drillSetsData.flatMap { $0 }.filter { $0.isCompleted }.count
        let totalSetsCount = drillSetsData.flatMap { $0 }.count
        return "\(completedSets)/\(totalSetsCount) 组 \(currentDrillIndex + 1)/\(drills.count) 项目"
    }

    /// 当前动作进度（杆位口径，不显示颗数）：
    /// 重复型「球形 x/y · 第 m/n 杆」（一杆 = 一个位置）；
    /// 走位链「球形 x/y · 第 r 遍 · 第 k/n 杆」（整链第 r 遍，链内第 k 杆）；
    /// 单球形不显示「球形 x/y」。
    var currentSetProgressText: String { currentSetProgressText(language: .simplified) }

    func currentSetProgressText(language: CueLanguage) -> String {
        guard currentDrillIndex < drills.count,
              currentDrillIndex < drillSetsData.count else { return "" }
        let sets = drillSetsData[currentDrillIndex]
        guard !sets.isEmpty else { return "" }
        let activeIdx = sets.firstIndex(where: { !$0.isCompleted }) ?? (sets.count - 1)
        let active = sets[activeIdx]
        let mode = modeForSet(drillIndex: currentDrillIndex, setIndex: activeIdx)

        let formationKeys = orderedFormationKeys(in: sets)
        let options = formationOptions(at: currentDrillIndex)

        var parts: [String] = []
        let key = formationKey(active)
        if options.count > 1, formationKeys != options.map(\.token),
           let label = formationDisplayLabel(token: active.formationToken, name: active.formationName,
                                             options: options, language: language) {
            // A subset of the original layouts keeps the names printed above the rows.
            parts.append(label)
        } else if formationKeys.count > 1, let fi = formationKeys.firstIndex(of: key) {
            parts.append(language.progress(.layoutProgress, index: fi + 1, count: formationKeys.count))
        }
        let peers = sets.indices.filter { formationKey(sets[$0]) == key }
        let ordinal = (peers.firstIndex(of: activeIdx) ?? 0) + 1

        if mode == .sequence {
            parts.append(language.run(ordinal))
            let target = max(active.targetBalls, 1)
            let shotNumber = active.madeBalls >= target ? target : max(active.madeBalls + 1, 1)
            parts.append(language.progress(.shotProgress, index: shotNumber, count: max(active.targetBalls, 1)))
            return parts.joined(separator: " · ")
        }

        func setProgress(_ index: Int, of count: Int?) -> String {
            let number = count.map { "\(index)/\($0)" } ?? "\(index)"
            switch language {
            case .simplified: return "第 \(number) 组"
            case .traditional: return "第 \(number) 組"
            case .english: return count.map { "Set \(index) of \($0)" } ?? "Set \(index)"
            }
        }

        if mode == nil, drills[currentDrillIndex].unitLabel != "球" {
            // Deleting rows keeps their IDs. Avoid claiming "Set 8 of 1".
            let contiguous = sets.enumerated().allSatisfy { $0.element.id == $0.offset + 1 }
            parts.append(setProgress(active.id, of: contiguous ? sets.count : nil))
        } else if mode == .repetition, peers.enumerated().contains(where: { offset, i in
            guard let shot = sets[i].shotIndex else { return false }
            return shot != offset + 1
        }) {
            // Removing a row never renumbers a shot. A position can also recur
            // within one layout (e.g. c022), so count its sets separately.
            let position = active.shotIndex ?? ordinal
            parts.append(CueGridText(language: language).shot(position))
            let repeats = peers.filter { i in
                i == activeIdx || (sets[i].mode == .repetition && sets[i].shotIndex == position)
            }
            if repeats.count > 1, let index = repeats.firstIndex(of: activeIdx) {
                parts.append(setProgress(index + 1, of: repeats.count))
            }
        } else {
            parts.append(language.progress(.shotProgress, index: ordinal, count: peers.count))
        }
        return parts.joined(separator: " · ")
    }

    private func modeForSet(drillIndex: Int, setIndex: Int) -> DrillContent.DoseMode? {
        // 录入行自带 mode（makeSetData / addSet 均写入）；手动加组插入分节内后
        // 行序 ≠ plannedSets 序，禁止再按下标映射回 plannedSets。
        let sets = drillSetsData[drillIndex]
        if let mode = sets[setIndex].mode { return mode }
        // 兜底：同 token 最近一条计划组，再回落末组。
        let planned = drills[drillIndex].plannedSets
        let token = sets[setIndex].formationToken
        if let match = planned.last(where: { $0.formationToken == token }) {
            return match.mode
        }
        return planned.last?.mode
    }

    private func formationKey(_ set: DrillSetData) -> String {
        set.formationToken ?? "_single"
    }

    private func orderedFormationKeys(in sets: [DrillSetData]) -> [String] {
        var seen: [String] = []
        for set in sets {
            let key = formationKey(set)
            if !seen.contains(key) { seen.append(key) }
        }
        return seen
    }

    var progress: Double {
        guard !drills.isEmpty else { return 0 }
        let allSets = drillSetsData.flatMap { $0 }
        guard !allSets.isEmpty else { return 0 }
        return Double(allSets.filter { $0.isCompleted }.count) / Double(allSets.count)
    }

    var isPlanMode: Bool {
        switch mode {
        case .plan, .scheduled, .scheduledSequence: return true
        case .free: return false
        }
    }

    init(mode: TrainingMode,
         liveActivityManager: (any RestTimerLiveActivityManaging)? = nil,
         playRestCompletionFeedback: (() -> Void)? = nil,
         playRestCountdownFeedback: (() -> Void)? = nil,
         access: ProContentAccess? = nil,
         saveAction: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) {
        self.mode = mode
        self.ownerKey = CurrentOwnerContext.shared.ownerKey
        self.access = access ?? .live
        self.accessSessionRevision = SubscriptionManager.shared.accessSessionRevision
        switch mode {
        case .free:
            trainingTitle = "自由训练"
        case .scheduled(let block):
            trainingTitle = block.trainingTitle
        case .scheduledSequence(let blocks):
            trainingTitle = "连续训练 · \(blocks.count) 项"
        case .plan(_, let planID):
            trainingTitle = planID.flatMap { PlanContentService.decodePlanFromBundle(id: $0)?.nameZh } ?? "按计划训练"
        }
        self.liveActivityManager = liveActivityManager ?? RestTimerLiveActivityManager.shared
        if let playRestCountdownFeedback {
            self.playRestCountdownFeedback = playRestCountdownFeedback
        } else {
            let feedback = RestTimerSound(resource: "countdown", impactStyle: .medium)
            self.playRestCountdownFeedback = { feedback.play() }
        }
        if let playRestCompletionFeedback {
            self.playRestCompletionFeedback = playRestCompletionFeedback
        } else {
            let feedback = RestTimerSound(resource: "complete", impactStyle: .heavy)
            self.playRestCompletionFeedback = { feedback.play() }
        }
        self.saveAction = saveAction
        #if DEBUG
        let restPrefix = "-v57.restDuration="
        if ProcessInfo.processInfo.arguments.contains("-v51.activeTraining"),
           let argument = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(restPrefix) }),
           let duration = Int(argument.dropFirst(restPrefix.count)),
           [59, 60, 61, 90, 120, 180].contains(duration) {
            restDuration = duration
        }
        if let raw = ProcessInfo.processInfo.arguments
            .first(where: { $0.hasPrefix("-v51.elapsedSeconds=") })?
            .replacingOccurrences(of: "-v51.elapsedSeconds=", with: ""),
           let seeded = Int(raw) {
            elapsedSeconds = max(0, seeded)
            accumulatedBeforePause = .seconds(elapsedSeconds)
        }
        #endif
    }

    // MARK: - Data Loading

    func loadDrills() async {
        guard !hasLoaded else { return }
        do { try access.require(mode) }
        catch { saveFailure = .access(error); isLoading = false; return }
        hasLoaded = true
        isLoading = true
        defer { isLoading = false }

        switch mode {
        case .plan(let todayDrills, _):
            let service = DrillContentService.shared
            var items: [ActiveDrill] = []
            for item in todayDrills where !item.isCompleted {
                let content = await service.loadDrillFromBundle(id: item.drillId)
                items.append(ActiveDrill(
                    drillId: item.drillId,
                    nameZh: item.nameZh,
                    description: content?.description ?? "",
                    coachingPoints: content?.coachingPoints ?? [],
                    plannedSets: item.plannedSets,
                    phaseType: item.phaseType,
                    phaseZh: item.phaseZh,
                    animation: content?.animation,
                    level: content.flatMap { DrillLevel(rawValue: $0.level) },
                    category: content?.category ?? "",
                    subcategory: content?.subcategory ?? "",
                    standardCriteria: content?.standardCriteria ?? ""
                ))
            }
            drills = items

        case .scheduled, .scheduledSequence:
            drills = mode.scheduledBlocks.flatMap(\.drills).map { snapshot in
                ActiveDrill(
                    drillId: snapshot.drillID,
                    nameZh: snapshot.name,
                    description: snapshot.description,
                    coachingPoints: snapshot.coachingPoints,
                    plannedSets: snapshot.sets.map(\.plannedSet),
                    phaseType: snapshot.phaseType,
                    phaseZh: snapshot.phaseTitle,
                    animation: snapshot.animation,
                    level: snapshot.level.flatMap(DrillLevel.init(rawValue:)),
                    category: snapshot.category,
                    subcategory: snapshot.subcategory,
                    standardCriteria: snapshot.standardCriteria
                )
            }

        case .free:
            // 自由模式允许进入前已预置动作（UITest deeplink / 外部注入）。
            // ⛔ 不得清空，否则与 View `.task` 竞态会抹掉预置项。
            break
        }
        #if DEBUG
        let nameSources = BundleContentReadContext()
        #endif
        var scheduledOffset = 0
        for block in mode.scheduledBlocks {
            let ids = drills[scheduledOffset..<(scheduledOffset + block.drills.count)].map(\.id)
            scheduledRequiredDrillIDs[block.scheduleItemID] = Set(ids)
            for id in ids { scheduledDrillOwners[id] = block.scheduleItemID }
            #if DEBUG
            if block.allowsCurrentDrillNames, block.ownerKey == ownerKey {
                let names = CueScheduledDrillNames(block: block, content: nameSources)
                if case .scheduled = mode { verifiedPlanID = names.planID }
                for (index, id) in ids.enumerated() {
                    captureDrillNames(id: id) { names.name(at: index, language: $0) }
                }
            }
            #endif
            scheduledOffset += block.drills.count
        }
        if let first = mode.scheduledBlocks.first { startedBlockIDs.insert(first.scheduleItemID) }
        // 计划模式总是重建；自由模式仅在尚未建立录入行时初始化（避免抹掉 addDrill 已写入的行）。
        if case .free = mode, !drills.isEmpty, drillSetsData.count == drills.count {
            return
        }
        initializeRecords()
    }

    // MARK: - Timer

    func startTimer() {
        guard !isTimerSkipped, !isTimerRunning else { return }
        hasStartedTimer = true
        isTimerRunning = true
        timerStart = trainingNow()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                self?.recalculateElapsed()
            }
        }
    }

    func pauseTimer() {
        isTimerRunning = false
        timerTask?.cancel()
        timerTask = nil
        guard let start = timerStart else { return }
        accumulatedBeforePause += max(.zero, start.duration(to: trainingNow()))
        timerStart = nil
        elapsedSeconds = Int(accumulatedBeforePause.components.seconds)
    }

    private func recalculateElapsed() {
        guard let start = timerStart else { return }
        let elapsed = accumulatedBeforePause + max(.zero, start.duration(to: trainingNow()))
        elapsedSeconds = Int(elapsed.components.seconds)
    }

    func restAppActivityChanged(active: Bool, now: Date = Date()) {
        if active {
            // A deadline crossed while suspended belongs to the system reminder.
            // Reconcile before reenabling foreground cues.
            refreshTimers(now: now)
        }
        restAppActive = active
    }

    func refreshTimers(now: Date = Date()) {
        if isTimerRunning {
            recalculateElapsed()
        }
        refreshRestTimer(now: now)
    }

    private func refreshRestTimer(now: Date) {
        if isRestTimerActive, let end = restEndDate {
            let remaining = Int(ceil(end.timeIntervalSince(now)))
            if remaining <= 0 {
                restSecondsRemaining = 0
                onRestComplete()
            } else {
                restSecondsRemaining = remaining
                // Consume the current second even while reconciling a background
                // interval. Never replay a system cue or catch up missed seconds.
                let isNewSecond = lastRestCueSecond != remaining
                lastRestCueSecond = remaining
                if restAppActive, isNewSecond, remaining <= RestCompletionReminder.countdownSeconds {
                    playRestCountdownFeedback()
                }
            }
        }
    }

    func toggleTimer() {
        isTimerRunning ? pauseTimer() : startTimer()
    }

    func skipTimer() {
        pauseTimer()
        isTimerSkipped = true
    }

    func unskipTimer() {
        isTimerSkipped = false
    }

    // MARK: - Drill Navigation

    /// A grant lives only in this running session. Persisted inProgress is not a grant.
    @discardableResult
    func authorizeDrill(at index: Int) -> Bool {
        guard hasCurrentOwner else { saveFailure = .message(.trainingOwnerRestart); return false }
        guard drills.indices.contains(index) else { return false }
        guard let blockID = scheduledDrillOwners[drills[index].id],
              let block = mode.scheduledBlocks.first(where: { $0.scheduleItemID == blockID }) else { return true }
        if startedBlockIDs.contains(blockID) { return true }
        do {
            try access.require(block)
            startedBlockIDs.insert(blockID)
            return true
        } catch { saveFailure = .access(error); return false }
    }

    func hasStartedDrill(at index: Int) -> Bool {
        guard hasCurrentOwner, drills.indices.contains(index) else { return false }
        guard let blockID = scheduledDrillOwners[drills[index].id] else { return true }
        return startedBlockIDs.contains(blockID)
    }

    func drillRequiresPremium(at index: Int) -> Bool {
        guard drills.indices.contains(index), let blockID = scheduledDrillOwners[drills[index].id],
              let block = mode.scheduledBlocks.first(where: { $0.scheduleItemID == blockID }) else { return false }
        // Ask the same catalog policy with a free entitlement, without granting a start.
        let free = ProContentAccess(decision: { $0 ? .requiresPro : .allowed }, drillRequirement: access.drillRequirement)
        return (try? free.require(block)) == nil
    }

    func goToDrill(at index: Int) {
        guard index >= 0, index < drills.count else { return }
        currentDrillIndex = index
    }

    // MARK: - Free Mode: Add / Remove Drills

    func addDrill(_ content: DrillContent) {
        guard !drills.contains(where: { $0.drillId == content.id }) else { return }
        guard hasCurrentOwner else { saveFailure = .message(.trainingOwnerRestart); return }
        do { try access.requireDrills([content.id]) }
        catch { saveFailure = .access(error); return }
        let formations = Self.formationOptions(for: content.id)
        // 自由训练无计划 dose ⇒ 用内容推荐轮数逐球形展开（契约 §5.6 / §6.6）。
        let resolved = TrainingDoseResolver.resolve(content: content, formationOptions: formations)
        let drill = ActiveDrill(
            drillId: content.id,
            nameZh: content.nameZh,
            description: content.description,
            coachingPoints: content.coachingPoints,
            plannedSets: resolved.plannedSets,
            animation: content.animation,
            level: DrillLevel(rawValue: content.level),
            category: content.category,
            subcategory: content.subcategory,
            standardCriteria: content.standardCriteria
        )
        let newSets = Self.makeSetData(for: drill)
        guard canAppendTargets(newSets.map(\.targetBalls)) else { return }
        #if DEBUG
        if case .free = mode {
            captureDrillNames(id: drill.id) { language in
                let text = CueDrillText.resolve(drill: content, language: language)
                return text.isLocalized ? text.name : nil
            }
        }
        #endif
        drills.append(drill)
        if let lastBlock = mode.scheduledBlocks.last {
            scheduledDrillOwners[drill.id] = lastBlock.scheduleItemID
        }
        drillSetsData.append(newSets)
        drillNotes.append("")
        drillFormations.append(formations)
    }

    /// Remove the first matching free-mode drill by content id (picker toggle deselect).
    func removeDrill(drillId: String) {
        guard let index = drills.firstIndex(where: { $0.drillId == drillId }) else { return }
        removeDrill(at: IndexSet(integer: index))
    }

    func removeDrill(at offsets: IndexSet) {
        guard hasCurrentOwner else { return }
        for index in offsets.sorted(by: >) {
            recordOptionsByID.removeValue(forKey: drills[index].id)
            #if DEBUG
            currentDrillNames.removeValue(forKey: drills[index].id)
            #endif
            drills.remove(at: index)
            if index < drillSetsData.count { drillSetsData.remove(at: index) }
            if index < drillNotes.count { drillNotes.remove(at: index) }
            if index < drillFormations.count { drillFormations.remove(at: index) }
        }
        recheckPendingTotals()
        if currentDrillIndex >= drills.count {
            currentDrillIndex = max(0, drills.count - 1)
        }
    }

    // MARK: - Recording

    private func initializeRecords() {
        drillFormations = drills.map { Self.formationOptions(for: $0.drillId) }
        drillSetsData = drills.map { Self.makeSetData(for: $0) }
        drillNotes = drills.map { _ in "" }
    }

    /// 组序列 → 录入行：逐组带上该组所属球形与目标球数（v31 R6，替代「全部预填第一个球形」）。
    /// v34 后续：重复型组补真实杆位 `shotIndex`（遍数倍数 >1 时杆位按序列长度循环）；
    /// 计划自带的多球形组锁定球形列（球形是计划既定事实，不可改选）。
    private static func makeSetData(for drill: ActiveDrill) -> [DrillSetData] {
        let stepCounts = sequenceStepCounts(for: drill.drillId)
        var ordinalByToken: [String: Int] = [:]
        return drill.plannedSets.enumerated().map { index, planned in
            let key = planned.formationToken ?? ""
            let ordinal = (ordinalByToken[key] ?? 0) + 1
            ordinalByToken[key] = ordinal
            var shotIndex: Int?
            if planned.mode == .repetition {
                if let count = stepCounts[key], count > 0 {
                    shotIndex = (ordinal - 1) % count + 1
                } else {
                    shotIndex = ordinal
                }
            }
            return DrillSetData(
                id: index + 1,
                targetBalls: planned.targetBalls,
                isWarmup: drill.phaseType == "warmup" && index == 0,
                formationToken: planned.formationToken,
                formationName: planned.formationName,
                mode: planned.mode,
                shotIndex: shotIndex,
                isFormationLocked: planned.formationToken != nil
            )
        }
    }

    /// token → 序列杆数（重复型 = 可选位置数）。单球形旧式文件 token 为空串。
    private static func sequenceStepCounts(for drillId: String) -> [String: Int] {
        var counts: [String: Int] = [:]
        for formation in DrillTryoutBoardStore.formations(for: drillId) {
            counts[formation.token] = formation.stepCount
        }
        return counts
    }

    /// 多球形 drill 的可选球形；单球形（或无序列）返回空数组 —— 单球形不出选择 UI，
    /// `DrillSet.formationToken/Name` 保持 nil（契约 §4.1）。
    static func formationOptions(for drillId: String) -> [DrillFormationOption] {
        TrainingDoseResolver.formationOptions(forDrillId: drillId)
    }

    var currentSetIndex: Int {
        guard currentDrillIndex < drillSetsData.count else { return 0 }
        return drillSetsData[currentDrillIndex].firstIndex(where: { !$0.isCompleted })
            ?? drillSetsData[currentDrillIndex].count
    }

    var currentBallsMade: Int {
        guard currentDrillIndex < drillSetsData.count else { return 0 }
        let sets = drillSetsData[currentDrillIndex]
        guard let activeIdx = sets.firstIndex(where: { !$0.isCompleted }) else { return 0 }
        return sets[activeIdx].madeBalls
    }

    var isCurrentDrillAllSetsCompleted: Bool {
        guard currentDrillIndex < drillSetsData.count else { return false }
        let sets = drillSetsData[currentDrillIndex]
        return !sets.isEmpty && sets.allSatisfy { $0.isCompleted }
    }

    func incrementBalls() {
        guard authorizeDrill(at: currentDrillIndex) else { return }
        guard currentDrillIndex < drillSetsData.count else { return }
        guard let activeIdx = drillSetsData[currentDrillIndex].firstIndex(where: { !$0.isCompleted }) else { return }
        let target = drillSetsData[currentDrillIndex][activeIdx].targetBalls
        if drillSetsData[currentDrillIndex][activeIdx].madeBalls < target {
            drillSetsData[currentDrillIndex][activeIdx].madeBalls += 1
        }
    }

    func decrementBalls() {
        guard authorizeDrill(at: currentDrillIndex) else { return }
        guard currentDrillIndex < drillSetsData.count else { return }
        guard let activeIdx = drillSetsData[currentDrillIndex].firstIndex(where: { !$0.isCompleted }) else { return }
        if drillSetsData[currentDrillIndex][activeIdx].madeBalls > 0 {
            drillSetsData[currentDrillIndex][activeIdx].madeBalls -= 1
        }
    }

    func completeCurrentSet() {
        guard authorizeDrill(at: currentDrillIndex) else { return }
        guard currentDrillIndex < drillSetsData.count else { return }
        guard let activeIdx = drillSetsData[currentDrillIndex].firstIndex(where: { !$0.isCompleted }) else { return }
        guard !drillSetsData[currentDrillIndex][activeIdx].hasInvalidScore else { return }
        drillSetsData[currentDrillIndex][activeIdx].isCompleted = true

        if drillSetsData[currentDrillIndex].allSatisfy({ $0.isCompleted }) {
            if currentDrillIndex < drills.count - 1 {
                currentDrillIndex += 1
            }
        }
    }

    func completeSet(drillIndex: Int, setIndex: Int) {
        guard authorizeDrill(at: drillIndex) else { return }
        guard drillIndex < drillSetsData.count,
              setIndex < drillSetsData[drillIndex].count else { return }
        guard !drillSetsData[drillIndex][setIndex].hasInvalidScore else { return }
        let wasCompleted = drillSetsData[drillIndex][setIndex].isCompleted
        // F-AT-02: animate completion / active-bar handoff
        withAnimation(BTMotion.easeFast) {
            drillSetsData[drillIndex][setIndex].isCompleted.toggle()
        }

        guard !wasCompleted else { return }

        // F-AT-11: light haptic only on incomplete → complete (no sound expansion)
        let impact = UIImpactFeedbackGenerator(style: .light)
        impact.prepare()
        impact.impactOccurred()

        // Advance immediately; rest belongs to the completed set and continues normally.
        pendingDrillAdvance = nil
        if drillIndex == currentDrillIndex,
           drillSetsData[drillIndex].allSatisfy({ $0.isCompleted }),
           drillIndex < drills.count - 1 {
            currentDrillIndex = drillIndex + 1
        }

        if restDuration > 0 {
            startRestTimer(requestNotificationPermission: true)
        }
    }

    func addSet(drillIndex: Int) {
        guard authorizeDrill(at: drillIndex) else { return }
        guard drillIndex < drillSetsData.count, drillIndex < drills.count else { return }
        let sets = drillSetsData[drillIndex]
        // R12：复制「当前位置」（首个未完成组）；全部完成后回落末组。
        // 重复型 = 再打同位置一局（同 token / 同球数）；走位链 = 再打一遍整链。
        let source = sets.first(where: { !$0.isCompleted }) ?? sets.last
        let nextId = (sets.map(\.id).max() ?? 0) + 1
        let target = source?.targetBalls ?? drills[drillIndex].ballsPerSet
        guard canAppendTargets([target]) else { return }
        drillSetsData[drillIndex].append(DrillSetData(
            id: nextId,
            targetBalls: target,
            formationToken: source?.formationToken,
            formationName: source?.formationName,
            mode: source?.mode,
            shotIndex: source?.shotIndex
        ))
    }

    /// 结构化加组（v34 后续）：用户指定球形（多球形）与杆号（重复型）。
    /// 新组插到同球形分节末尾（保持分节完整），而不是整表末尾。
    func addSet(drillIndex: Int, choice: DrillAddSetChoice, shotIndex: Int?) {
        guard authorizeDrill(at: drillIndex) else { return }
        guard drillIndex < drillSetsData.count, drillIndex < drills.count else { return }
        let sets = drillSetsData[drillIndex]
        let nextId = (sets.map(\.id).max() ?? 0) + 1
        guard canAppendTargets([choice.targetBalls]) else { return }
        let newSet = DrillSetData(
            id: nextId,
            targetBalls: choice.targetBalls,
            formationToken: choice.token,
            formationName: choice.name,
            mode: choice.mode,
            shotIndex: choice.mode == .repetition ? shotIndex : nil
        )
        if let lastIndex = sets.lastIndex(where: { $0.formationToken == choice.token }) {
            drillSetsData[drillIndex].insert(newSet, at: lastIndex + 1)
        } else {
            drillSetsData[drillIndex].append(newSet)
        }
    }

    /// 「添加一组」可选目标：按计划组序列聚合出每球形一项（保序），
    /// 附模式、序列杆数与默认目标球数。无球形/模式信息（自由记录旧格式）返回空。
    func addSetChoices(at index: Int) -> [DrillAddSetChoice] {
        guard index < drills.count else { return [] }
        let drill = drills[index]
        let planned = drill.plannedSets
        guard planned.contains(where: { $0.mode != nil }) else { return [] }
        let stepCounts = Self.sequenceStepCounts(for: drill.drillId)
        let options = formationOptions(at: index)
        var choices: [DrillAddSetChoice] = []
        var seen: Set<String> = []
        for set in planned {
            let key = set.formationToken ?? ""
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            let plannedCount = planned.filter { ($0.formationToken ?? "") == key }.count
            choices.append(DrillAddSetChoice(
                token: set.formationToken,
                name: set.formationName,
                mode: set.mode,
                shotCount: stepCounts[key] ?? plannedCount,
                targetBalls: set.targetBalls,
                // 菜单展示名走序号制映射（「球形N」），与录入表格同一口径。
                displayName: options.first(where: { $0.token == set.formationToken })?.displayName
            ))
        }
        return choices
    }

    func deleteSet(drillIndex: Int, setIndex: Int) {
        guard authorizeDrill(at: drillIndex) else { return }
        guard drillIndex < drillSetsData.count,
              setIndex < drillSetsData[drillIndex].count else { return }
        drillSetsData[drillIndex].remove(at: setIndex)
        recheckPendingTotals()
    }

    // MARK: - Rest Timer

    func startRestTimer(requestNotificationPermission: Bool = false) {
        stopRestTimer()
        guard restDuration > 0 else { return }
        restTotalSeconds = restDuration
        restSecondsRemaining = restDuration
        isRestTimerActive = true
        isRestOverlayMinimized = false
        let end = Date().addingTimeInterval(Double(restDuration))
        restEndDate = end
        refreshRestTimer(now: Date())

        // Preserve the drill that started this interval even when the user browses other drills.
        restLanguage = .current
        restDrill = currentDrill.map { drill in
            var names: [CueLanguage: String] = [:]
            #if DEBUG
            // Freeze this row before it can be removed. Free text has no catalog provenance.
            let recordedID: String?
            switch mode {
            case .free: recordedID = nil
            case .plan, .scheduled, .scheduledSequence: recordedID = drill.drillId
            }
            for language in CueLanguage.allCases where language != .simplified && hasCurrentOwner {
                names[language] = currentDrillName(id: drill.id, language: language)
                    ?? CueRecordText.display(drill.nameZh, id: recordedID, language: language)
            }
            #endif
            return (drill.nameZh, names)
        }
        liveActivityManager.startActivity(
            drillName: restDrill?.original ?? CueLanguage.simplified.text(.training),
            state: restActivityState(end: end)
        )
        liveActivityManager.setMusicResting(true)
        liveActivityManager.scheduleReminder(at: end, requestPermission: requestNotificationPermission)

        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 1, repeating: 1)
        timer.setEventHandler { [weak self] in
            guard let self, self.restAppActive, UIApplication.shared.applicationState == .active else { return }
            self.refreshRestTimer(now: Date())
        }
        timer.resume()
        restTimer = timer
    }

    private func restActivityState(end: Date) -> RestTimerAttributes.ContentState {
        let displayName: String?
        if let restDrill {
            displayName = hasCurrentOwner ? restDrill.names[restLanguage] : nil
        } else {
            displayName = restLanguage.text(.training)
        }
        return .init(endDate: end, totalSeconds: restTotalSeconds,
                     languageCode: restLanguage.rawValue, displayDrillName: displayName)
    }

    func restLanguageChanged(_ language: CueLanguage) {
        guard isRestTimerActive, let end = restEndDate, end > Date(), restLanguage != language else { return }
        restLanguage = language
        liveActivityManager.updateActivity(state: restActivityState(end: end))
        liveActivityManager.refreshReminderLanguage(language)
    }

    private func onRestComplete() {
        guard restCompletionTask == nil else { return }
        restTimer?.cancel()
        restTimer = nil
        liveActivityManager.endActivity()
        restEndDate = nil
        restDrill = nil
        liveActivityManager.setMusicResting(false)
        liveActivityManager.cancelReminder()
        if restAppActive {
            playRestCompletionFeedback()
        }
        // F-AT-07: chrome dismiss ≤300ms (was 800ms zombie at 0:00)
        restCompletionTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(250))
            } catch {
                return
            }
            guard let self, !Task.isCancelled else { return }
            withAnimation(BTMotion.easeChrome) {
                self.isRestTimerActive = false
                self.isRestOverlayMinimized = false
            }
            if let next = self.pendingDrillAdvance {
                self.pendingDrillAdvance = nil
                self.currentDrillIndex = next
            }
            self.restCompletionTask = nil
        }
    }

    func stopRestTimer() {
        let hadRunningRest = restEndDate != nil
        restCompletionTask?.cancel()
        restCompletionTask = nil
        restTimer?.cancel()
        restTimer = nil
        isRestTimerActive = false
        isRestOverlayMinimized = false
        restSecondsRemaining = 0
        restTotalSeconds = 0
        restEndDate = nil
        restDrill = nil
        lastRestCueSecond = nil
        guard hadRunningRest else { return }
        liveActivityManager.endActivity()
        liveActivityManager.setMusicResting(false)
        liveActivityManager.cancelReminder()
    }

    func minimizeRestOverlay() {
        guard isRestTimerActive else { return }
        isRestOverlayMinimized = true
    }

    func expandRestOverlay() {
        isRestOverlayMinimized = false
    }

    func skipRestTimer() {
        let hadPendingAdvance = pendingDrillAdvance
        stopRestTimer()
        if let next = hadPendingAdvance {
            pendingDrillAdvance = nil
            currentDrillIndex = next
        }
    }

    func addRestTime(_ seconds: Int, now: Date = Date()) {
        // F-AT-07: block +30S once countdown has hit zero (dismiss window)
        guard isRestTimerActive, restSecondsRemaining > 0, let end = restEndDate else { return }
        // A delayed foreground refresh must not revive an already expired interval.
        guard end > now else {
            restSecondsRemaining = 0
            onRestComplete()
            return
        }
        let updatedEnd = end.addingTimeInterval(Double(seconds))
        restTotalSeconds = max(0, restTotalSeconds + seconds)
        restEndDate = updatedEnd
        if seconds != 0 { lastRestCueSecond = nil }
        restSecondsRemaining = max(0, Int(ceil(updatedEnd.timeIntervalSince(now))))
        if restSecondsRemaining == 0 {
            onRestComplete()
        } else {
            liveActivityManager.updateActivity(state: restActivityState(end: updatedEnd))
            liveActivityManager.scheduleReminder(at: updatedEnd, requestPermission: false)
            refreshRestTimer(now: now)
        }
    }

    /// All scores are nonnegative and made <= target. Keeping the session
    /// target representable also bounds every drill and made-ball subtotal.
    private var remainingTargetCapacity: Int {
        drillSetsData.joined().reduce(Int.max) { max(0, $0 - max(0, $1.targetBalls)) }
    }

    private func canAppendTargets(_ targets: [Int]) -> Bool {
        var remaining = remainingTargetCapacity
        for target in targets {
            guard target <= remaining, target >= 0 else {
                saveFailure = .message(.historyTotalOverflow)
                return false
            }
            remaining -= target
        }
        return true
    }

    var invalidScoreCount: Int {
        drillSetsData.joined().filter(\.hasInvalidScore).count
    }

    func focusInvalidScore() {
        if let index = drillSetsData.firstIndex(where: { $0.contains(where: \.hasInvalidScore) }) {
            currentDrillIndex = index
            if currentDrillIndex == index { showingOverview = false }
        }
    }

    // A smaller total or deletion can make a previously overflowing draft valid.
    private func recheckPendingTotals() {
        guard drillSetsData.joined().contains(where: { $0.targetDraft != nil }) else { return }
        var remaining = remainingTargetCapacity
        for i in drillSetsData.indices {
            for j in drillSetsData[i].indices {
                let row = drillSetsData[i][j]
                guard let text = row.targetDraft,
                      let count = TrainingIntegerInput.parse(text),
                      count > 0, count >= row.madeBalls, count - row.targetBalls <= remaining else { continue }
                remaining -= count - row.targetBalls
                drillSetsData[i][j].editTarget(text)
            }
        }
    }

    func setsBinding(for index: Int) -> Binding<[DrillSetData]> {
        Binding(
            get: { [weak self] in
                guard let self, index < self.drillSetsData.count else { return [] }
                return self.drillSetsData[index]
            },
            set: { [weak self] newValue in
                guard let self, index < self.drillSetsData.count else { return }
                guard self.authorizeDrill(at: index) else { return }
                let previous = self.drillSetsData[index]
                guard previous.map(\.id) == newValue.map(\.id) else { return }
                var rows = newValue
                var remaining = self.remainingTargetCapacity
                for i in rows.indices where previous[i].targetBalls != rows[i].targetBalls {
                    let target = rows[i].targetBalls
                    let old = previous[i].targetBalls
                    if target <= 0 || target < rows[i].madeBalls || target - old > remaining {
                        rows[i].targetDraft = String(target)
                        rows[i].targetBalls = old
                    } else {
                        remaining -= target - old
                    }
                }
                self.drillSetsData[index] = rows
                self.recheckPendingTotals()
            }
        )
    }

    /// 每个 drill 的训练心得绑定（落 `DrillEntry.note`，契约 §8.7）。
    func noteBinding(for index: Int) -> Binding<String> {
        Binding(
            get: { [weak self] in
                guard let self, index < self.drillNotes.count else { return "" }
                return self.drillNotes[index]
            },
            set: { [weak self] newValue in
                guard let self, index < self.drillNotes.count else { return }
                guard self.authorizeDrill(at: index) else { return }
                self.drillNotes[index] = newValue
            }
        )
    }

    func formationOptions(at index: Int) -> [DrillFormationOption] {
        guard index < drillFormations.count else { return [] }
        return drillFormations[index]
    }

    /// Editing a session note does not change the training phase or timer state.
    func editTrainingNote() { isEditingTrainingNote = true }
    func finishEditingTrainingNote() { isEditingTrainingNote = false }
    func saveTrainingNote(_ note: String) {
        trainingNote = note
        isEditingTrainingNote = false
    }

    // MARK: - End Training Flow

    /// Selecting drills alone is preparation; timer use or recorded activity starts training.
    var hasStartedTraining: Bool {
        hasStartedTimer || isTimerRunning || elapsedSeconds > 0 ||
        drillSetsData.joined().contains { $0.isCompleted || $0.madeBalls > 0 || ($0.duration ?? 0) > 0 }
    }

    func exitUnstartedTraining() {
        pauseTimer()
        stopRestTimer()
        isEditingTrainingNote = false
        showEndConfirm = false
    }

    func endTraining() {
        guard invalidScoreCount == 0 else { focusInvalidScore(); return }
        cleanup()
        trainingPhase = .note
    }

    func resumeTraining() {
        trainingPhase = .active
    }

    func skipNote() {
        trainingNote = ""
        trainingPhase = .summary
    }

    func submitNote() {
        trainingPhase = .summary
    }

    // MARK: - Summary Statistics

    var totalSets: Int {
        drillSetsData.flatMap { $0 }.count
    }

    var overallSuccessRate: Double {
        let allSets = drillSetsData.flatMap { $0 }
        let totalMade = allSets.reduce(0) { $0 + $1.madeBalls }
        let totalPossible = allSets.reduce(0) { $0 + $1.targetBalls }
        guard totalPossible > 0 else { return 0 }
        return Double(totalMade) / Double(totalPossible)
    }

    var includesNonBallScores: Bool {
        zip(drills, drillSetsData).contains { drill, sets in
            !sets.isEmpty && CueScoreText.isNonBall(drill.unitLabel)
        }
    }

    var totalBallsMade: Int {
        drillSetsData.flatMap { $0 }.reduce(0) { $0 + $1.madeBalls }
    }

    var drillSummaries: [DrillSummary] {
        var summaries: [DrillSummary] = []
        for i in 0..<min(drills.count, drillSetsData.count) {
            let drill = drills[i]
            let sets = drillSetsData[i]
            let made = sets.reduce(0) { $0 + $1.madeBalls }
            let possible = sets.reduce(0) { $0 + $1.targetBalls }
            summaries.append(DrillSummary(
                id: drill.id,
                drillId: drill.drillId,
                nameZh: drill.nameZh,
                level: drill.level,
                totalBallsMade: made,
                totalBallsPossible: possible,
                sets: sets.map {
                    DrillSummary.SetResult(id: $0.id, madeBalls: $0.madeBalls,
                                           targetBalls: $0.targetBalls, unitLabel: drill.unitLabel,
                                           isCompleted: $0.isCompleted)
                },
                note: i < drillNotes.count ? drillNotes[i] : ""
            ))
        }
        return summaries.sorted { $0.successRate > $1.successRate }
    }

    func saveTrainingAwaitingAdmission(context: ModelContext) async {
        await saveTraining(context: context)
    }

    func saveTraining(context: ModelContext) async {
        if didSaveSuccessfully || trainingSaveInFlight { return }
        guard hasCurrentOwner else { saveFailure = .message(.trainingOwnerSave); return }
        let invalid = invalidScoreCount
        guard invalid == 0 else { saveFailure = .invalidScores(invalid); return }
        trainingSaveInFlight = true
        defer { trainingSaveInFlight = false }
        saveFailure = nil
        guard drills.count == drillSetsData.count else {
            saveFailure = .message(.trainingNotLoaded); return
        }
        let blocks = mode.scheduledBlocks
        let ranges: [[Int]] = blocks.count <= 1 ? [Array(drills.indices)] : blocks.map { block in
            drills.indices.filter { scheduledDrillOwners[drills[$0].id] == block.scheduleItemID }
        }
        let isSequence = blocks.count > 1
        var recordedIndices = ranges.indices.filter { index in
            !isSequence || ranges[index].contains { drillIndex in
                drillSetsData[drillIndex].contains { $0.isCompleted || $0.madeBalls > 0 || ($0.duration ?? 0) > 0 }
                    || (drillNotes.indices.contains(drillIndex) && TrainingItemNote.visible(drillNotes[drillIndex]) != nil)
            }
        }
        // A timer paused in its first second can still reach the session note.
        if isSequence, recordedIndices.isEmpty, elapsedSeconds > 0 || hasStartedTimer,
           let timedCourse = ranges.firstIndex(where: { $0.contains(currentDrillIndex) }) {
            recordedIndices = [timedCourse]
        }
        guard !recordedIndices.isEmpty, recordedIndices.allSatisfy({ index in
            !blocks.indices.contains(index) || startedBlockIDs.contains(blocks[index].scheduleItemID)
        }) else { saveFailure = .message(.trainingNotStarted); return }
        var assignedMinutes = 0
        let totalWeight = recordedIndices.reduce(0) { $0 + ranges[$1].count }
        let records: [TrainingCompletionDraft.Record] = recordedIndices.map { index in
            let block = blocks.indices.contains(index) ? blocks[index] : nil
            let range = ranges[index]
            let minutes = index == recordedIndices.last ? elapsedSeconds / 60 - assignedMinutes
                : (elapsedSeconds / 60) * range.count / max(totalWeight, 1)
            assignedMinutes += minutes
            let entries: [TrainingCompletionDraft.Entry] = range.map { drillIndex in
                let drill = drills[drillIndex]
                return .init(drillID: drill.drillId, name: drill.nameZh,
                    note: drillIndex < drillNotes.count ? drillNotes[drillIndex] : "",
                    criteria: drill.standardCriteria, unit: drill.unitLabel,
                    sets: drillSetsData[drillIndex].map { value in
                        .init(number: value.id, target: value.targetBalls, made: value.madeBalls,
                              formationToken: value.formationToken, formationName: value.formationName,
                              duration: value.durationSeconds)
                    })
            }
            let required = block.flatMap { scheduledRequiredDrillIDs[$0.scheduleItemID] } ?? []
            let completed = !range.isEmpty && required.isSubset(of: Set(range.map { drills[$0].id }))
                && range.allSatisfy { !drillSetsData[$0].isEmpty && drillSetsData[$0].allSatisfy(\.isCompleted) }
            return .init(provenance: block.map(TrainingCompletionDraft.Provenance.init), minutes: minutes,
                         entries: entries, completesCourse: !isSequence || completed)
        }
        let draft = TrainingCompletionDraft(owner: ownerKey, scheduledItemIDs: blocks.map(\.scheduleItemID),
            planID: mode.planId, note: trainingNote, records: records)
        let persist: @Sendable (ModelContext) throws -> Void
        #if DEBUG && targetEnvironment(simulator)
        // The language UI fixture exercises rollback at the actual transaction boundary.
        let args = ProcessInfo.processInfo.arguments
        if !didInjectSummaryFailure, args.contains("-v50.inMemoryStore"),
           args.contains("-languagePilot.lesson"), args.contains("-languagePilot.failSummarySaveOnce"),
           context.container.configurations.allSatisfy({ $0.isStoredInMemoryOnly }) {
            didInjectSummaryFailure = true
            persist = { _ in throw CocoaError(.fileWriteOutOfSpace) }
        } else {
            persist = saveAction
        }
        #else
        persist = saveAction
        #endif
        do {
            _ = try await TrainingForegroundWriter.perform(in: context.container, authorize: {
                guard self.hasCurrentOwner else { throw CancellationError() }
            }, publish: { receipt in
                guard self.hasCurrentOwner else { return }
                receipt.publish(in: context)
                self.savedSessionDate = receipt.lastSessionDate
                self.didSaveSuccessfully = true
            }, work: { writer in try draft.save(in: writer, persist: persist) })
            if !hasCurrentOwner { saveFailure = .message(.trainingOwnerSave) }
        } catch TrainingCompletionDraft.Failure.changedSchedule {
            saveFailure = .message(.trainingScheduleChanged)
        } catch is CancellationError {
            saveFailure = .message(.trainingOwnerSave)
        } catch {
            saveFailure = .message(.trainingSaveRetry)
        }
    }

    // MARK: - Cleanup

    func cleanup() {
        pauseTimer()
        stopRestTimer()
        pendingDrillAdvance = nil
    }
}

/// Bundled, user-selected warm electronic cues; release system sound handles with the model.
private final class RestTimerSound {
    private var soundID: SystemSoundID?
    private let impact: UIImpactFeedbackGenerator

    init(resource: String, impactStyle: UIImpactFeedbackGenerator.FeedbackStyle) {
        impact = UIImpactFeedbackGenerator(style: impactStyle)
        guard let url = Bundle.main.url(
            forResource: resource, withExtension: "wav", subdirectory: "Audio/RestTimer"
        ) else {
            print("[RestTimerSound] Missing resource: Audio/RestTimer/\(resource).wav")
            return
        }
        var identifier: SystemSoundID = 0
        let status = AudioServicesCreateSystemSoundID(url as CFURL, &identifier)
        guard status == kAudioServicesNoError else {
            print("[RestTimerSound] Failed to load \(resource).wav: OSStatus \(status)")
            return
        }
        soundID = identifier
    }

    func play() {
        // System sounds respect the hardware silent mode. Haptics are independent
        // of sound availability/muting; one cue produces one impact, not a success pattern.
        impact.prepare()
        if let soundID { AudioServicesPlaySystemSound(soundID) }
        impact.impactOccurred()
    }

    deinit {
        if let soundID {
            AudioServicesDisposeSystemSoundID(soundID)
        }
    }
}
