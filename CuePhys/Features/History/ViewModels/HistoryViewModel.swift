import Foundation
import CryptoKit
import SwiftData

enum HistoryTab: String, CaseIterable {
    case history = "历史"
    case statistics = "统计"
}

struct CalendarDay: Identifiable {
    let id = UUID()
    let date: Date
    let isCurrentMonth: Bool
}

/// A single "angle training session" — a contiguous burst of
/// `AngleTestResult` entries of the same `quizType`. Sessions are split when
/// the gap between consecutive answers exceeds `AngleSessionInference.gap`.
///
/// ⚠️ v29 W6 起这**不再是历史页的数据源**：历史页只读 `kind="cognitive"` 的真会话
/// （见 `CognitiveSessionItem`）。本投影只剩一个消费者——W5 的
/// `CognitiveSessionBackfill`，它用同一口径给无归属的历史成绩补建会话。
/// 因此这里是「回填分组口径」的真源，不可删。
struct AngleTrainingSession: Identifiable, Hashable {
    let id: String              // stable: "<quizType>_<firstResultId>"
    let quizType: String        // "geometric" | "scene2D" | "scene3D" | "table2D"
    let startDate: Date
    let endDate: Date
    let results: [AngleTestResult]

    var questionCount: Int { results.count }

    static func == (lhs: AngleTrainingSession, rhs: AngleTrainingSession) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// 历史页里的一条**认知练习记录** = 一条 `kind="cognitive"` 的真 `TrainingSession`
/// 加上归属它的 `AngleTestResult`（契约 §4.1 / §5.3）。
///
/// v29 W6：取代 `AngleTrainingSession` 内存投影成为历史页的呈现载体。分组不再由
/// 「同 quizType ≤30 分钟」在展示时推断，而是直接来自 W5 落库的会话归属，
/// 因此展示与落库口径不可能漂移。
///
/// ⛔ 名称取 `TrainingSession.note` 的**快照**（W5 写入即冻结，契约 §6.5），
/// 不用 quizType 回查当前文案表。
struct CognitiveSessionItem: Identifiable, Hashable {
    /// 真会话 id。
    let id: UUID
    /// 会话名快照。
    let displayNameZh: String
    /// 题目自带的测验类型，仅用于图标等表现细节（成绩本体字段，非内容回查）。
    let quizType: String
    let startDate: Date
    let endDate: Date
    /// 会话时长真字段（`TrainingSession.totalDurationMinutes`），不再由首末题推算。
    let durationMinutes: Int
    let results: [AngleTestResult]

    var firstResults: [AngleTestResult] { results.filter(\.isFirstAnswer) }
    var questionCount: Int { firstResults.count }
    var measurementUnit: String { firstResults.first?.measurementUnit ?? "°" }
    var hasValidMeasurement: Bool { firstResults.contains { $0.measurementError != nil } }

    var averageError: Double {
        guard !firstResults.isEmpty else { return 0 }
        let values = firstResults.compactMap(\.measurementError)
        return values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    var bestError: Double {
        firstResults.compactMap(\.measurementError).min() ?? 0
    }

    /// Use each record's versioned threshold (degrees or millimetres).
    var accurateCount: Int {
        firstResults.filter { ($0.measurementError ?? .infinity) <= $0.measurementThreshold }.count
    }

    var accurateRate: Double {
        guard !firstResults.isEmpty else { return 0 }
        return Double(accurateCount) / Double(firstResults.count)
    }

    /// 由真会话 + 其归属成绩装配。`results` 会按时间升序归一。
    static func make(session: TrainingSession, results: [AngleTestResult]) -> CognitiveSessionItem {
        let sorted = results.sorted { $0.date < $1.date }
        let quizType = sorted.first?.quizType ?? ""
        // 快照优先；W5 之前不存在 cognitive 会话，故 note 为空只可能是异常数据，
        // 此时退回题目自带的 quizType 文案（仍不回查内容库）。
        var name = session.note.isEmpty
            ? AngleQuizType(rawValue: quizType).displayNameZh
            : session.note
        if let project = sorted.first?.trainingMetadata?.project {
            let modes = Set(sorted.flatMap { Array($0.trainingMetadata?.observedViews ?? []) })
            let label = modes.count > 1 ? "2D+3D" : (modes.first?.rawValue ?? "")
            name = project.title + (label.isEmpty ? "" : " · " + label)
        }
        return CognitiveSessionItem(
            id: session.id,
            displayNameZh: name,
            quizType: quizType,
            startDate: session.date,
            endDate: sorted.last?.date ?? session.date,
            durationMinutes: session.totalDurationMinutes,
            results: sorted
        )
    }

    static func == (lhs: CognitiveSessionItem, rhs: CognitiveSessionItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// 历史页里的一条**工具使用记录** = 一条 `kind="tool"` 的真 `TrainingSession`。
///
/// ⛔ 契约 §5.3：只有日期与时长，没有任何成败字段，不进任何准确率聚合、不计周目标。
struct ToolSessionItem: Identifiable, Hashable {
    let id: UUID
    /// 工具名快照（W5 存入 `TrainingSession.note`）。
    let displayNameZh: String
    let date: Date
    let durationMinutes: Int

    static func make(session: TrainingSession) -> ToolSessionItem {
        ToolSessionItem(
            id: session.id,
            displayNameZh: session.note.isEmpty ? "工具使用" : session.note,
            date: session.date,
            durationMinutes: session.totalDurationMinutes
        )
    }
}

/// Stable mapping between the persisted `quizType` string and a human
/// display name. Kept in one place so renames stay consistent across views.
enum AngleQuizType {
    case geometric, scene2D, scene3D, table2D
    case aimPoint, aimPoint2D, aimPoint3D
    case unknown

    init(rawValue: String) {
        switch rawValue {
        case "geometric":  self = .geometric
        case "scene2D":    self = .scene2D
        case "scene3D":    self = .scene3D
        case "table2D":    self = .table2D
        case "aimPoint":   self = .aimPoint
        case "aimPoint2D": self = .aimPoint2D
        case "aimPoint3D": self = .aimPoint3D
        default:           self = .unknown
        }
    }

    var displayNameZh: String {
        switch self {
        // T-P18-50 页名=卡名：卡与页统一为「角度预测」。
        case .geometric:  return "角度预测"
        case .scene2D:    return TrainingProject.angle.title + " · 2D"
        case .scene3D:    return TrainingProject.angle.title + " · 3D"
        case .table2D:    return "球台角度练习"
        case .aimPoint:   return "假想球练习"
        case .aimPoint2D: return TrainingProject.aimPoint.title + " · 2D"
        case .aimPoint3D: return TrainingProject.aimPoint.title + " · 3D"
        case .unknown:    return "角度训练"
        }
    }

    /// 误差是否以毫米计（瞄准点训练家族），否则以角度计。
    var usesMMError: Bool {
        switch self {
        case .aimPoint, .aimPoint2D, .aimPoint3D: return true
        default: return false
        }
    }

    var iconSystemName: String {
        switch self {
        case .geometric:  return "ruler.fill"
        case .scene2D:    return "square.grid.2x2.fill"
        case .scene3D:    return "rotate.3d.fill"
        case .table2D:    return "scope"
        case .aimPoint:   return "smallcircle.filled.circle"
        case .aimPoint2D: return "dot.scope"
        case .aimPoint3D: return "dot.scope"
        case .unknown:    return "scope"
        }
    }
}

enum AngleSessionInference {
    /// Consecutive answers closer than this window are merged into one
    /// training session. Chosen to tolerate short pauses (reading the result,
    /// tapping "next") while still splitting genuinely separate sittings.
    static let gap: TimeInterval = 30 * 60
}

/// 日列表的统一行载体，三种 `kind` 各一路（契约 §5.3）。
enum HistoryDayItem: Identifiable {
    /// `kind="drill"` 的真实球台训练。
    case session(TrainingSession)
    /// `kind="cognitive"` 的屏内认知练习。
    case cognitive(CognitiveSessionItem)
    /// `kind="tool"` 的工具使用活跃度，⛔ 无成绩。
    case tool(ToolSessionItem)
    case accuracy(AccuracyPracticeRecord)
    case separation(SeparationPracticeRecord)
    case kBall(KBallPracticeRecord)
    case kick(KickPracticeRecord)
    case defense(DefensePracticeRecord)
    case bank(BankPracticeRecord)
    case spatial(SpatialQuizRecord)
    case twoBall(TwoBallPracticeRecord)
    case threeBall(ThreeBallPracticeRecord)

    var id: String {
        switch self {
        case .session(let s):   return "session_\(s.id.uuidString)"
        case .cognitive(let c): return "cognitive_\(c.id.uuidString)"
        case .tool(let t):      return "tool_\(t.id.uuidString)"
        case .accuracy(let a):  return "accuracy_\(a.id.uuidString)"
        case .separation(let a): return "separation_\(a.id.uuidString)"
        case .kBall(let a): return "kBall_\(a.id.uuidString)"
        case .kick(let a): return "kick_\(a.id.uuidString)"
        case .bank(let a): return "bank_\(a.id.uuidString)"
        case .spatial(let a): return "\(a.mode.kind)_\(a.id.uuidString)"
        case .defense(let a): return "defense_\(a.id.uuidString)"
        case .twoBall(let a): return "twoBall_\(a.id.uuidString)"
        case .threeBall(let a): return "threeBall_\(a.id.uuidString)"
        }
    }

    var date: Date {
        switch self {
        case .session(let s):   return s.reportingDate
        case .cognitive(let c): return c.endDate
        case .tool(let t):      return t.date
        case .accuracy(let a):  return a.startedAt
        case .separation(let a): return a.startedAt
        case .kBall(let a): return a.startedAt
        case .kick(let a): return a.startedAt
        case .bank(let a): return a.startedAt
        case .spatial(let a): return a.startedAt
        case .defense(let a): return a.startedAt
        case .twoBall(let a): return a.startedAt
        case .threeBall(let a): return a.startedAt
        }
    }
}

/// 日历格上的标记。`tool` 与训练分开，前者只表示「这天用过工具」。
enum HistoryDayMarker: Equatable {
    /// 训练标记（drill 分类简称，或认知练习）。
    case training(String)
    /// 工具活跃标记：淡色，⛔ 不代表训练量、不代表成绩。
    case toolActivity(String)

    var label: String {
        switch self {
        case .training(let l), .toolActivity(let l): return l
        }
    }

    var isToolActivity: Bool {
        if case .toolActivity = self { return true }
        return false
    }
}

extension DrillCategory {
    var shortNameZh: String {
        switch self {
        case .fundamentals: return "基础"
        case .accuracy:     return "准度"
        case .cueAction:    return "杆法"
        case .separation:   return "分离"
        case .positioning:  return "走位"
        case .forceControl: return "控力"
        case .specialShots: return "特殊"
        case .combined:     return "综合"
        }
    }

    var trainingNameZh: String {
        switch self {
        case .fundamentals: return "基本功训练"
        case .accuracy:     return "准度练习"
        case .cueAction:    return "杆法专项训练"
        case .separation:   return "分离角训练"
        case .positioning:  return "走位训练"
        case .forceControl: return "控力训练"
        case .specialShots: return "特殊球路训练"
        case .combined:     return "综合训练"
        }
    }
}

@MainActor
final class HistoryViewModel: ObservableObject {

    // MARK: - Published State

    /// 全部会话（三种 kind 混在一起，按 `date` 倒序）。按 kind 分流见下面三个计算属性。
    @Published var sessions: [TrainingSession] = []
    /// `kind="cognitive"` 的真会话（含其归属成绩），v29 W6 起取代内存投影。
    @Published var cognitiveSessions: [CognitiveSessionItem] = []
    /// `kind="tool"` 的真会话，只有日期与时长。
    @Published var toolSessions: [ToolSessionItem] = []
    @Published var kBallSessions: [KBallPracticeRecord] = []
    @Published var kickSessions: [KickPracticeRecord] = []
    @Published var bankSessions: [BankPracticeRecord] = []
    @Published var spatialSessions: [SpatialQuizRecord] = []
    @Published var unreadableSpatialCount = 0
    @Published var defenseSessions: [DefensePracticeRecord] = []
    @Published var twoBallSessions: [TwoBallPracticeRecord] = []
    @Published var unreadableThreeBallCount = 0
    @Published var threeBallSessions: [ThreeBallPracticeRecord] = []
    @Published var unreadableKBallCount = 0
    @Published var unreadableKickCount = 0
    @Published var unreadableBankCount = 0
    @Published var unreadableDefenseCount = 0
    @Published var unreadableTwoBallCount = 0
    @Published var separationSessions: [SeparationPracticeRecord] = []
    @Published var unreadableSeparationCount = 0
    @Published var accuracySessions: [AccuracyPracticeRecord] = []
    @Published var unreadableAccuracyCount = 0
    private let calendar: Calendar
    private let now: () -> Date
    @Published var selectedDate: Date {
        didSet {
            if !calendar.isDate(oldValue, inSameDayAs: selectedDate) { resetReadPage() }
        }
    }
    /// The visible month is derived from the one published navigation date.
    var currentMonth: Date {
        get { calendar.dateInterval(of: .month, for: selectedDate)?.start ?? selectedDate }
        set {
            let today = now()
            if calendar.isDate(newValue, equalTo: today, toGranularity: .month) {
                selectedDate = calendar.startOfDay(for: today)
            } else if let month = calendar.dateInterval(of: .month, for: newValue),
                      let days = calendar.range(of: .day, in: .month, for: newValue) {
                let day = min(calendar.component(.day, from: selectedDate), days.count)
                selectedDate = calendar.date(byAdding: .day, value: day - 1, to: month.start) ?? month.start
            }
        }
    }

    init(calendar: Calendar = .autoupdatingCurrent, now: @escaping () -> Date = Date.init) {
        self.calendar = calendar
        self.now = now
        selectedDate = calendar.startOfDay(for: now())
    }
    @Published var isLoading = false
    /// An empty successful result also counts as loaded; refreshes keep the current content visible.
    @Published private(set) var hasLoadedSessions = false
    @Published var errorMessage: String?
    /// 诊断用：仍无 `sessionId` 归属的历史成绩条数。正常应为 0（W5 的
    /// `CognitiveSessionBackfill` 在 App 启动时幂等回填）。>0 说明回填还没跑成功，
    /// 这些成绩暂时不会出现在历史页——留计数而不静默，便于排查。
    @Published var unassignedCognitiveResultCount = 0

    @Published private(set) var readMonth: TrainingHistoryMonth?
    @Published private(set) var readRows: [TrainingRecordSummary] = []
    @Published private(set) var readDayLoaded = false
    @Published private(set) var readDayLoading = false
    @Published private(set) var readMonthError: String?
    @Published private(set) var readDayError: String?
    @Published private(set) var readContentVersion = ""
    @Published private(set) var readPageIndex = 0
    @Published private(set) var readNextCursor: TrainingHistoryCursor?
    private var readPageStarts: [TrainingHistoryCursor?] = [nil]
    private var readPageRevision: UInt64?
    private var readDayRange: DateInterval?
    private var monthScope: TrainingReadScope?
    private var dayScope: TrainingReadScope?
    private var monthLocal: UInt64 = 0
    private var dayLocal: UInt64 = 0
    private var monthMemory: UInt64 = 0
    private var dayMemory: UInt64 = 0

    func canRetainMonth(service: TrainingReadService, scope: TrainingReadScope) -> Bool {
        monthScope == scope && readMonthRange == scope.calendar.dateInterval(of: .month, for: currentMonth)
            && service.canRetain(scope: scope, local: monthLocal, memory: monthMemory)
    }
    func canRetainDay(service: TrainingReadService, scope: TrainingReadScope) -> Bool {
        dayScope == scope && readDayRange == scope.calendar.dateInterval(of: .day, for: selectedDate)
            && service.canRetain(scope: scope, local: dayLocal, memory: dayMemory)
    }
    private var readMonthRange: DateInterval?
    private let monthReadGate = TrainingReadPublicationGate()
    private let dayReadGate = TrainingReadPublicationGate()

    var readMonthIsCurrent: Bool {
        readMonth != nil && readMonthRange == calendar.dateInterval(of: .month, for: currentMonth)
    }

    private var categoryMapping: [String: String] = [:]

    // MARK: - Kind 分流（契约 §5.3）

    /// 真实球台训练。历史页的「训练记录」行与日历分类标记只认这一类。
    var drillSessions: [TrainingSession] {
        sessions.filter { $0.kind == TrainingSessionKind.drill }
    }

    // MARK: - Computed

    var datesWithSessions: Set<DateComponents> {
        let cal = calendar
        if let readMonth {
            return Set(readMonth.days.keys.map { cal.dateComponents([.year, .month, .day], from: $0) })
        }
        var comps = Set(drillSessions.map {
            cal.dateComponents([.year, .month, .day], from: $0.reportingDate)
        })
        for s in cognitiveSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: s.startDate))
        }
        for t in toolSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: t.date))
        }
        for a in kBallSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        for a in kickSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        for a in defenseSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        for a in spatialSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        for a in bankSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        for a in twoBallSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        for a in threeBallSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        for a in separationSessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        for a in accuracySessions {
            comps.insert(cal.dateComponents([.year, .month, .day], from: a.startedAt))
        }
        return comps
    }

    /// 所选日期的记录行，新的在前。三种 kind 各自成行：一条 drill 训练、
    /// 一条认知练习会话、一条工具使用，粒度一致。
    var selectedDateItems: [HistoryDayItem] {
        let cal = calendar
        var items: [HistoryDayItem] = []
        items.append(contentsOf: drillSessions
            .filter { cal.isDate($0.reportingDate, inSameDayAs: selectedDate) }
            .map(HistoryDayItem.session))
        items.append(contentsOf: cognitiveSessions
            .filter { cal.isDate($0.startDate, inSameDayAs: selectedDate) }
            .map(HistoryDayItem.cognitive))
        items.append(contentsOf: toolSessions
            .filter { cal.isDate($0.date, inSameDayAs: selectedDate) }
            .map(HistoryDayItem.tool))
        items.append(contentsOf: accuracySessions
            .filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }
            .map(HistoryDayItem.accuracy))
        items.append(contentsOf: separationSessions.filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }.map(HistoryDayItem.separation))
        items.append(contentsOf: kBallSessions.filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }.map(HistoryDayItem.kBall))
        items.append(contentsOf: kickSessions.filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }.map(HistoryDayItem.kick))
        items.append(contentsOf: spatialSessions.filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }.map(HistoryDayItem.spatial))
        items.append(contentsOf: bankSessions.filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }.map(HistoryDayItem.bank))
        items.append(contentsOf: defenseSessions.filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }.map(HistoryDayItem.defense))
        items.append(contentsOf: twoBallSessions.filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }.map(HistoryDayItem.twoBall))
        items.append(contentsOf: threeBallSessions.filter { cal.isDate($0.startedAt, inSameDayAs: selectedDate) }.map(HistoryDayItem.threeBall))
        return items.sorted { $0.date > $1.date }
    }

    /// Kept for backwards source compatibility (tests/previews); mirrors the
    /// drill-session subset of `selectedDateItems`.
    var selectedDateSessions: [TrainingSession] {
        drillSessions.filter {
            calendar.isDate($0.reportingDate, inSameDayAs: selectedDate)
        }.sorted { $0.date > $1.date }
    }

    var hasAnySessions: Bool {
        if let readMonth { return readMonth.availability.hasRecords }
        return !spatialSessions.isEmpty || !drillSessions.isEmpty || !cognitiveSessions.isEmpty || !toolSessions.isEmpty || !accuracySessions.isEmpty || !separationSessions.isEmpty || !defenseSessions.isEmpty || !bankSessions.isEmpty || !kickSessions.isEmpty || !kBallSessions.isEmpty || !twoBallSessions.isEmpty || !threeBallSessions.isEmpty
    }

    // MARK: - Category Helpers

    func categoryForDrill(_ drillId: String) -> String {
        categoryMapping[drillId] ?? "combined"
    }

    func primaryCategory(for session: TrainingSession) -> DrillCategory {
        var counts: [String: Int] = [:]
        for entry in session.drillEntries {
            let cat = categoryForDrill(entry.drillId)
            counts[cat, default: 0] += 1
        }
        let topCat = DrillCategory.dominantCategory(in: counts)
        return DrillCategory(rawValue: topCat) ?? .combined
    }

    /// 历史行标题。⛔ 契约 §6.5：一律取 `DrillEntry.drillNameZh` **快照**，
    /// 不用 `drillId` 回查当前内容——drill 改名或下架后历史记录仍按当年名字显示。
    /// （v29 W6 前这里返回的是 `primaryCategory(...).trainingNameZh`，即由 `drillId`
    /// 回查内容表得到的分类名，属活引用，与该裁定冲突。）
    func displayName(for session: TrainingSession) -> String {
        if session.isManualTraining { return session.sourceTitleSnapshot ?? "补记训练" }
        let names = session.drillEntries
            .sorted { $0.orderIndex < $1.orderIndex }
            .map(\.drillNameZh)
            .filter { !$0.isEmpty }
        guard let first = names.first else { return "训练记录" }
        return names.count == 1 ? first : "\(first) 等 \(names.count) 项"
    }

    /// 行上的分类副标签。分类是唯一没有快照字段的维度（见
    /// `StatisticsViewModel.categoryForDrill` 注释），内容删除后退化为「综合」，
    /// 但它只是辅助归类，标题与达标线仍走快照。
    func categoryLabel(for session: TrainingSession) -> String? {
        guard !session.drillEntries.isEmpty else { return nil }
        return primaryCategory(for: session).shortNameZh
    }

    /// 当天的 drill 训练主分类。⛔ 只看 `kind="drill"`：cognitive / tool 没有
    /// `DrillEntry`，混进来会被 `primaryCategory` 的兜底算成「综合」。
    func categoryForDate(_ date: Date) -> DrillCategory? {
        let daySessions = drillSessions.filter { !$0.isManualTraining && calendar.isDate($0.reportingDate, inSameDayAs: date) }
        guard let first = daySessions.first else { return nil }
        return primaryCategory(for: first)
    }

    /// 日历格标记。优先级：drill 分类 > 认知练习 > 工具活跃（淡色）。
    func marker(for date: Date) -> HistoryDayMarker? {
        if let readMonth {
            guard let value = readMonth.days[calendar.startOfDay(for: date)] else { return nil }
            return value.isToolActivity ? .toolActivity(value.label) : .training(value.label)
        }
        if drillSessions.contains(where: { $0.isManualTraining && calendar.isDate($0.reportingDate, inSameDayAs: date) }), categoryForDate(date) == nil { return .training("补记") }
        if let category = categoryForDate(date) {
            return .training(category.shortNameZh)
        }
        let cal = calendar
        if cognitiveSessions.contains(where: { cal.isDate($0.startDate, inSameDayAs: date) }) {
            return .training("角度")
        }
        if kBallSessions.contains(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) { return .toolActivity("K球练习") }
        if kickSessions.contains(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) { return .toolActivity("解球练习") }
        if let record = spatialSessions.first(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) { return .toolActivity(record.displayName) }
        if bankSessions.contains(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) { return .toolActivity("翻袋练习") }
        if defenseSessions.contains(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) { return .toolActivity("防守练习") }
        if twoBallSessions.contains(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) { return .toolActivity("两球走位") }
        if threeBallSessions.contains(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) { return .toolActivity("三球走位") }
        if separationSessions.contains(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) { return .toolActivity("分离角") }
        if accuracySessions.contains(where: { cal.isDate($0.startedAt, inSameDayAs: date) }) {
            return .training("模拟")
        }
        if toolSessions.contains(where: { cal.isDate($0.date, inSameDayAs: date) }) {
            return .toolActivity("工具")
        }
        return nil
    }

    // MARK: - Session Helpers

    func totalSets(for session: TrainingSession) -> Int {
        session.drillEntries.reduce(0) { $0 + $1.sets.count }
    }

    func timeRange(for session: TrainingSession) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.calendar = calendar; fmt.timeZone = calendar.timeZone
        fmt.dateFormat = "HH:mm"
        let start = fmt.string(from: session.date)
        let endDate = calendar.date(
            byAdding: .minute,
            value: session.totalDurationMinutes,
            to: session.date
        ) ?? session.date
        let end = fmt.string(from: endDate)
        return "\(start)-\(end)"
    }

    // MARK: - Calendar Helpers

    var monthTitle: String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.calendar = calendar; fmt.timeZone = calendar.timeZone
        fmt.dateFormat = "yyyy年M月"
        return fmt.string(from: currentMonth)
    }

    /// Always returns 6 rows (42 cells) including prev/next month filler dates
    var weeksInMonth: [[CalendarDay]] {
        let cal = calendar
        let comps = cal.dateComponents([.year, .month], from: currentMonth)
        guard let firstOfMonth = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: firstOfMonth) else { return [] }

        let firstWeekday = (cal.component(.weekday, from: firstOfMonth) + 5) % 7 // Mon = 0

        var days: [CalendarDay] = []

        for i in (0..<firstWeekday).reversed() {
            if let d = cal.date(byAdding: .day, value: -(i + 1), to: firstOfMonth) {
                days.append(CalendarDay(date: d, isCurrentMonth: false))
            }
        }

        for day in range {
            if let d = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                days.append(CalendarDay(date: d, isCurrentMonth: true))
            }
        }

        while days.count < 42 {
            if let lastDate = days.last?.date,
               let d = cal.date(byAdding: .day, value: 1, to: lastDate) {
                days.append(CalendarDay(date: d, isCurrentMonth: false))
            }
        }

        return stride(from: 0, to: 42, by: 7).map { Array(days[$0..<$0 + 7]) }
    }

    func hasSession(on date: Date) -> Bool {
        if let readMonth { return readMonth.days[calendar.startOfDay(for: date)] != nil }
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return datesWithSessions.contains(comps)
    }

    func isToday(_ date: Date) -> Bool {
        calendar.isDate(date, inSameDayAs: now())
    }

    func isSelected(_ date: Date) -> Bool {
        calendar.isDate(date, inSameDayAs: selectedDate)
    }

    // MARK: - Month Navigation

    func previousMonth() {
        if let prev = calendar.date(byAdding: .month, value: -1, to: currentMonth) {
            currentMonth = prev
        }
    }

    func nextMonth() {
        if let next = calendar.date(byAdding: .month, value: 1, to: currentMonth) {
            currentMonth = next
        }
    }

    // MARK: - Data Loading

    func loadReadCategories() async {
        let drills = await DrillContentService.shared.loadFallbackDrills()
        guard !Task.isCancelled else { return }
        var mapping: [String: String] = [:]
        for drill in drills { mapping[drill.id] = drill.category }
        let data = Data(mapping.keys.sorted().map { "\($0):\(mapping[$0]!)" }.joined(separator: "\n").utf8)
        let version = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        categoryMapping = mapping
        if version != readContentVersion { readContentVersion = version; resetReadPage() }
    }

    func focusSavedTraining(at date: Date) {
        // Same-day navigation also needs the first page. Date changes reset in didSet.
        if calendar.isDate(selectedDate, inSameDayAs: date) { resetReadPage() }
        selectedDate = calendar.startOfDay(for: date)
    }

    func resetReadPage() {
        dayReadGate.cancel()
        readDayLoading = false
        readPageStarts = [nil]; readPageIndex = 0; readNextCursor = nil
        readPageRevision = nil; readRows = []; readDayLoaded = false; readDayError = nil
    }

    func nextReadPage() {
        guard !readDayLoading, let cursor = readNextCursor else { return }
        readPageStarts = Array(readPageStarts.prefix(readPageIndex + 1)) + [cursor]
        readPageIndex += 1; readDayLoaded = false; readRows = []
    }

    func previousReadPage() {
        guard !readDayLoading, readPageIndex > 0 else { return }
        readPageIndex -= 1; readDayLoaded = false; readRows = []
    }

    func loadReadMonth(service: TrainingReadService, scope: TrainingReadScope) async {
        if !canRetainMonth(service: service, scope: scope) { readMonth = nil; readMonthError = nil }
        guard !readContentVersion.isEmpty,
              let range = scope.calendar.dateInterval(of: .month, for: currentMonth) else { return }
        let revision = service.generation, memory = service.memoryRevision, local = service.currentLocalRevision
        let request = TrainingReadRequest(scope: scope,
            purpose: .history(start: range.start, end: range.end, cursor: nil, limit: 0))
        let ticket = monthReadGate.begin(request, revision: revision)
        do {
            let value = try await service.historyMonth(scope: scope, range: range,
                                                       mapping: categoryMapping, revision: revision)
            try Task.checkCancellation()
            guard monthReadGate.accepts(ticket, currentRevision: service.generation),
                  scope.calendar.dateInterval(of: .month, for: currentMonth) == range else { return }
            try service.validateOverviewPublication(ownerKey: scope.ownerKey, generation: revision, memoryRevision: memory)
            monthScope = scope; monthLocal = local; monthMemory = memory
            readMonthRange = range; readMonth = value; readMonthError = nil
        } catch is CancellationError { }
        catch TrainingReadCacheFailure.staleRevision { }
        catch {
            if monthReadGate.accepts(ticket, currentRevision: service.generation) { readMonthError = "加载日历失败，请重试" }
        }
    }

    func loadReadDay(service: TrainingReadService, scope: TrainingReadScope) async {
        if !canRetainDay(service: service, scope: scope) { resetReadPage() }
        guard !readContentVersion.isEmpty,
              let range = scope.calendar.dateInterval(of: .day, for: selectedDate) else { return }
        let revision = service.generation, memory = service.memoryRevision, local = service.currentLocalRevision
        if readDayRange != range { resetReadPage() }
        else if readPageRevision != nil && readPageRevision != revision {
            // Page-zero refreshes preserve the last committed list until the
            // replacement is ready. Later cursors must restart after a write.
            let retainedRows = readRows, retainedLoaded = readDayLoaded && readPageIndex == 0
            resetReadPage()
            if retainedLoaded { readRows = retainedRows; readDayLoaded = true }
        }
        readDayRange = range
        readPageRevision = revision
        let index = readPageIndex, cursor = readPageStarts[index]
        let request = TrainingReadRequest(scope: scope,
            purpose: .history(start: range.start, end: range.end, cursor: cursor, limit: 64))
        let ticket = dayReadGate.begin(request, revision: revision)
        readDayLoading = true
        defer { if dayReadGate.accepts(ticket, currentRevision: revision) { readDayLoading = false } }
        do {
            let value = try await service.historyDay(scope: scope, range: range, cursor: cursor, revision: revision)
            try Task.checkCancellation()
            guard dayReadGate.accepts(ticket, currentRevision: service.generation), index == readPageIndex,
                  scope.calendar.dateInterval(of: .day, for: selectedDate) == range else { return }
            try service.validateOverviewPublication(ownerKey: scope.ownerKey, generation: revision, memoryRevision: memory)
            dayScope = scope; dayLocal = local; dayMemory = memory
            readRows = value.rows; readNextCursor = value.nextCursor
            readDayLoaded = true; readDayError = nil
        } catch is CancellationError { }
        catch TrainingReadCacheFailure.staleRevision { }
        catch {
            if dayReadGate.accepts(ticket, currentRevision: service.generation) { readDayError = "加载记录失败，请重试" }
        }
    }

    func readCategoryLabel(for row: TrainingRecordSummary) -> String? {
        row.drills.isEmpty ? nil : TrainingHistoryRead.category(for: row, mapping: categoryMapping).shortNameZh
    }

    func loadSessions(context: ModelContext) async {
        isLoading = true
        defer { isLoading = false }

        let drills = await DrillContentService.shared.loadFallbackDrills()
        var map: [String: String] = [:]
        for drill in drills {
            map[drill.id] = drill.category
        }
        categoryMapping = map

        let repo = LocalTrainingSessionRepository(context: context)
        var allSessions: [TrainingSession] = []
        do {
            allSessions = try await repo.fetchAll()
            sessions = allSessions
            errorMessage = nil
        } catch {
            sessions = []
            errorMessage = "加载训练记录失败"
        }

        toolSessions = allSessions
            .filter { $0.kind == TrainingSessionKind.tool }
            .map(ToolSessionItem.make)
        let threeBall = Self.assembleThreeBallSessions(sessions: allSessions)
        threeBallSessions = threeBall.records; unreadableThreeBallCount = threeBall.unreadableCount
        let kBall = Self.assembleKBallSessions(sessions: allSessions)
        let kick = Self.assembleKickSessions(sessions: allSessions)
        let spatial = Self.assembleSpatialSessions(sessions: allSessions)
        spatialSessions = spatial.records; unreadableSpatialCount = spatial.unreadableCount
        let bank = Self.assembleBankSessions(sessions: allSessions)
        let defense = Self.assembleDefenseSessions(sessions: allSessions)
        kBallSessions = kBall.records; unreadableKBallCount = kBall.unreadableCount
        kickSessions = kick.records; unreadableKickCount = kick.unreadableCount
        bankSessions = bank.records; unreadableBankCount = bank.unreadableCount
        defenseSessions = defense.records; unreadableDefenseCount = defense.unreadableCount
        let twoBall = Self.assembleTwoBallSessions(sessions: allSessions)
        twoBallSessions = twoBall.records; unreadableTwoBallCount = twoBall.unreadableCount
        let separation = Self.assembleSeparationSessions(sessions: allSessions)
        separationSessions = separation.records; unreadableSeparationCount = separation.unreadableCount
        let accuracy = Self.assembleAccuracySessions(sessions: allSessions)
        accuracySessions = accuracy.records
        unreadableAccuracyCount = accuracy.unreadableCount

        let angleRepo = LocalAngleTestRepository(context: context)
        do {
            let results = try await angleRepo.fetchAll()
            cognitiveSessions = Self.assembleCognitiveSessions(
                sessions: allSessions, results: results
            )
            unassignedCognitiveResultCount = results.filter { $0.sessionId == nil }.count
        } catch {
            // Silently degrade: 认知成绩读取失败不应连带打掉主训练记录的渲染。
            cognitiveSessions = []
            unassignedCognitiveResultCount = 0
        }

        if errorMessage == nil {
            hasLoadedSessions = true
        }
    }

    /// Share history's payload identity/version and submitted-attempt checks with
    /// the profile overview. A persisted, unanswered practice draft is not activity.
    static func hasRecordedActivity(_ session: TrainingSession) -> Bool {
        switch session.kind {
        case TrainingSessionKind.simulatedAccuracy: !assembleAccuracySessions(sessions: [session]).records.isEmpty
        case TrainingSessionKind.separationPractice: !assembleSeparationSessions(sessions: [session]).records.isEmpty
        case TrainingSessionKind.twoBallPractice: !assembleTwoBallSessions(sessions: [session]).records.isEmpty
        case TrainingSessionKind.threeBallPractice: !assembleThreeBallSessions(sessions: [session]).records.isEmpty
        case TrainingSessionKind.kBallPractice: !assembleKBallSessions(sessions: [session]).records.isEmpty
        case TrainingSessionKind.kickPractice: !assembleKickSessions(sessions: [session]).records.isEmpty
        case TrainingSessionKind.bankPractice: !assembleBankSessions(sessions: [session]).records.isEmpty
        case TrainingSessionKind.massePractice, TrainingSessionKind.jumpPractice: !assembleSpatialSessions(sessions: [session]).records.isEmpty
        case TrainingSessionKind.defensePractice: !assembleDefenseSessions(sessions: [session]).records.isEmpty
        default: true
        }
    }

    static func assembleThreeBallSessions(sessions: [TrainingSession]) -> (records: [ThreeBallPracticeRecord], unreadableCount: Int) {
        var records: [ThreeBallPracticeRecord] = []
        var unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.threeBallPractice {
            do {
                guard let data = session.sourcePayloadSnapshot else { throw ThreeBallBank.Failure.invalid }
                let record = try ThreeBallPracticeRecord.decodePayload(data)
                guard record.isCompatible, record.id == session.id, record.ownerKey == session.ownerKey else {
                    throw ThreeBallBank.Failure.invalid
                }
                if !record.attempts.isEmpty { records.append(record) }
            } catch { unreadable += 1 }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    static func assembleKBallSessions(sessions: [TrainingSession]) -> (records: [KBallPracticeRecord], unreadableCount: Int) {
        var records: [KBallPracticeRecord] = []
        var unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.kBallPractice {
            guard let data = session.sourcePayloadSnapshot,
                  let record = try? KBallPracticeRecord.decodePayload(data),
                  record.version == KBallPracticeRecord.payloadVersion,
                  record.id == session.id, record.ownerKey == session.ownerKey else {
                unreadable += 1
                continue
            }
            if !record.attempts.isEmpty { records.append(record) }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    static func assembleKickSessions(sessions: [TrainingSession]) -> (records: [KickPracticeRecord], unreadableCount: Int) {
        var records: [KickPracticeRecord] = []
        var unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.kickPractice {
            guard let data = session.sourcePayloadSnapshot,
                  let record = try? KickPracticeRecord.decodePayload(data),
                  record.version == KickPracticeRecord.payloadVersion,
                  record.id == session.id, record.ownerKey == session.ownerKey else {
                unreadable += 1
                continue
            }
            if !record.attempts.isEmpty { records.append(record) }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    static func assembleDefenseSessions(sessions: [TrainingSession]) -> (records: [DefensePracticeRecord], unreadableCount: Int) {
        var records: [DefensePracticeRecord] = []
        var unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.defensePractice {
            guard let data = session.sourcePayloadSnapshot,
                  let record = try? DefensePracticeRecord.decodePayload(data),
                  record.version == DefensePracticeRecord.payloadVersion,
                  record.id == session.id, record.ownerKey == session.ownerKey else {
                unreadable += 1
                continue
            }
            if !record.attempts.isEmpty { records.append(record) }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    static func assembleSpatialSessions(sessions: [TrainingSession]) -> (records: [SpatialQuizRecord], unreadableCount: Int) {
        var records: [SpatialQuizRecord] = [], unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.massePractice || session.kind == TrainingSessionKind.jumpPractice {
            do {
                guard let data = session.sourcePayloadSnapshot else { throw LocalSpatialQuizRepository.Failure.invalidRecord }
                let record = try SpatialQuizRecord.decodePayload(data)
                guard record.id == session.id, record.ownerKey == session.ownerKey, record.mode.kind == session.kind else {
                    throw LocalSpatialQuizRepository.Failure.invalidRecord
                }
                if !record.firstAnswers.isEmpty { records.append(record) }
            } catch { unreadable += 1 }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    static func assembleBankSessions(sessions: [TrainingSession]) -> (records: [BankPracticeRecord], unreadableCount: Int) {
        var records: [BankPracticeRecord] = []
        var unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.bankPractice {
            guard let data = session.sourcePayloadSnapshot,
                  let record = try? BankPracticeRecord.decodePayload(data),
                  record.version == BankPracticeRecord.payloadVersion,
                  record.id == session.id, record.ownerKey == session.ownerKey else {
                unreadable += 1
                continue
            }
            if !record.attempts.isEmpty { records.append(record) }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    static func assembleTwoBallSessions(sessions: [TrainingSession]) -> (records: [TwoBallPracticeRecord], unreadableCount: Int) {
        var records: [TwoBallPracticeRecord] = []
        var unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.twoBallPractice {
            guard let data = session.sourcePayloadSnapshot,
                  let record = try? TwoBallPracticeRecord.decodePayload(data),
                  record.version == TwoBallPracticeRecord.payloadVersion,
                  record.id == session.id, record.ownerKey == session.ownerKey else {
                unreadable += 1
                continue
            }
            if !record.attempts.isEmpty { records.append(record) }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    static func assembleSeparationSessions(sessions: [TrainingSession]) -> (records: [SeparationPracticeRecord], unreadableCount: Int) {
        var records: [SeparationPracticeRecord] = []
        var unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.separationPractice {
            guard let data = session.sourcePayloadSnapshot,
                  let record = try? SeparationPracticeRecord.decodePayload(data),
                  record.version == SeparationPracticeRecord.payloadVersion,
                  record.id == session.id, record.ownerKey == session.ownerKey else {
                unreadable += 1
                continue
            }
            if !record.attempts.isEmpty { records.append(record) }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    static func assembleAccuracySessions(sessions: [TrainingSession]) -> (records: [AccuracyPracticeRecord], unreadableCount: Int) {
        var records: [AccuracyPracticeRecord] = []
        var unreadable = 0
        for session in sessions where session.kind == TrainingSessionKind.simulatedAccuracy {
            guard let data = session.sourcePayloadSnapshot,
                  let record = try? JSONDecoder().decode(AccuracyPracticeRecord.self, from: data),
                  record.version == AccuracyPracticeRecord.payloadVersion,
                  record.id == session.id, record.ownerKey == session.ownerKey else {
                unreadable += 1
                continue
            }
            if !record.attempts.isEmpty { records.append(record) }
        }
        return (records.sorted { $0.startedAt > $1.startedAt }, unreadable)
    }

    /// 把 `kind="cognitive"` 的真会话与归属它的成绩装配成展示行，按结束时间倒序。
    ///
    /// ⛔ 不做任何时间间隔推断：归属完全来自 `AngleTestResult.sessionId`（W5 落库 +
    /// 一次性回填）。仍无归属的成绩不在此显示——它们由 `CognitiveSessionBackfill`
    /// 在启动时补建会话，条数记在 `unassignedCognitiveResultCount` 里。
    static func assembleCognitiveSessions(
        sessions: [TrainingSession],
        results: [AngleTestResult]
    ) -> [CognitiveSessionItem] {
        let bySessionId = Dictionary(grouping: results.compactMap { r -> (UUID, AngleTestResult)? in
            guard let sid = r.sessionId else { return nil }
            return (sid, r)
        }, by: { $0.0 }).mapValues { $0.map(\.1) }

        return sessions
            .filter { $0.kind == TrainingSessionKind.cognitive }
            .map { CognitiveSessionItem.make(session: $0, results: bySessionId[$0.id] ?? []) }
            .sorted { $0.endDate > $1.endDate }
    }

    /// Split a flat list of `AngleTestResult`s into one `AngleTrainingSession`
    /// per continuous training burst. Two answers belong to the same session
    /// when they share a `quizType` AND the gap between them is below
    /// `AngleSessionInference.gap` (default 30 min).
    ///
    /// ⚠️ v29 W6：**历史页已不再调用本方法**。唯一消费者是
    /// `CognitiveSessionBackfill`——给 W5 之前的无归属成绩补建会话时需要这套分组口径。
    /// 它同时是 `CognitiveSessionRecorder` 实时口径的同源真源，勿删。
    static func inferAngleSessions(
        _ results: [AngleTestResult],
        gap: TimeInterval = AngleSessionInference.gap
    ) -> [AngleTrainingSession] {
        guard !results.isEmpty else { return [] }

        // Group by quizType first, then split each group on time gaps.
        let byType = Dictionary(grouping: results) { $0.quizType }

        var sessions: [AngleTrainingSession] = []
        for (quizType, items) in byType {
            let sorted = items.sorted { $0.date < $1.date }

            var current: [AngleTestResult] = []
            for r in sorted {
                if let last = current.last,
                   r.date.timeIntervalSince(last.date) > gap {
                    sessions.append(Self.makeSession(quizType: quizType, results: current))
                    current = [r]
                } else {
                    current.append(r)
                }
            }
            if !current.isEmpty {
                sessions.append(Self.makeSession(quizType: quizType, results: current))
            }
        }

        return sessions.sorted { $0.endDate > $1.endDate }
    }

    private static func makeSession(
        quizType: String,
        results: [AngleTestResult]
    ) -> AngleTrainingSession {
        let start = results.first?.date ?? Date()
        let end = results.last?.date ?? start
        let anchorId = results.first.map { $0.id.uuidString } ?? UUID().uuidString
        return AngleTrainingSession(
            id: "\(quizType)_\(anchorId)",
            quizType: quizType,
            startDate: start,
            endDate: end,
            results: results
        )
    }
}
