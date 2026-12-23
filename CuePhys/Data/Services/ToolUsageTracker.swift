import Foundation
import SwiftData
import SwiftUI

/// 「打/解」分区与动作库试打的 5 个产品入口（契约 §5.3 的 `kind="tool"` 来源）。
enum ToolUsageEntry: String, CaseIterable {
    /// 走位编排台（非试打变体）。
    case freePosition
    /// 自由击球（`FreePlayView`）。
    case freePlay
    /// 训练首页「每日清台」（仍是 tool，只记活跃时长）。
    case dailyClearance
    /// 打一走二想三。
    case planThree
    /// 动作库试打（编排台的试打变体）。
    case drillTryout

    static let sourceKind = "toolUsage"

    func title(in language: CueLanguage) -> String {
        guard language != .simplified else { return displayNameZh }
        switch self {
        case .freePosition: return language.text(.practiceHomeComposer)
        case .freePlay: return language.text(.freePracticeTitle)
        case .dailyClearance: return language.text(.homeRunout)
        case .planThree: return language.text(.proBenefitPlanThree)
        case .drillTryout: return language.text(.historyDrillTryout)
        }
    }

    var displayNameZh: String {
        switch self {
        case .freePosition: return TablePreferencePage.composer.layoutTitle
        case .freePlay:     return "自由击球"
        case .dailyClearance: return "每日清台"
        case .planThree:    return "打一走二想三"
        case .drillTryout:  return "动作库试打"
        }
    }
}

/// 按**页面入口**记录工具使用活跃度。
///
/// ⛔ 红线（契约 §5.3）：`tool` 会话只有日期与时长，**不产生 `DrillEntry`、不写任何 made/target**。
/// 引擎判定的进袋不是真实球技，混入统计即污染水平评估。
///
/// **为何埋在页面入口而不是进袋判定点**：编排台 / 自由走位 / 动作库试打共用同一个
/// `PositionPlayViewModel`，在其进袋判定处埋点会让三个入口互相重复计数；而活跃度要的是
/// 「用户在这个工具里待了多久」，与打了几杆无关。
///
/// **时长口径**：
/// - 计时区间 = 页面出现 → 页面消失（或 App 退到后台），后台时间不计入；
/// - 落库值 `totalDurationMinutes` = 秒数除 60 四舍五入，**下限 1 分钟**
///   （沿用 `AngleTrainingSession.durationMinutes` 的既有算法；W3 已冻结 schema，
///   `TrainingSession` 上没有秒级字段，不新增字段）；
/// - 停留 < 5 秒（`minimumDurationSeconds`）视为误触/穿页，**不落库**；
/// - 同一次进出页面落 1 条会话；退到后台再回前台算新一段（各自满 5 秒才各落 1 条）。
enum ToolUsageTracker {

    /// 低于此停留时长视为误触，不落库。
    static let minimumDurationSeconds: TimeInterval = 5

    /// 落一条 `kind="tool"` 会话。停留不足阈值返回 nil（未落库）。
    @MainActor
    @discardableResult
    static func record(entry: ToolUsageEntry,
                       start: Date,
                       end: Date,
                       context: ModelContext) -> TrainingSession? {
        let seconds = end.timeIntervalSince(start)
        guard seconds >= minimumDurationSeconds else { return nil }

        let ownerKey = CurrentOwnerContext.shared.ownerKey
        let session = TrainingSession(kind: TrainingSessionKind.tool, ownerKey: ownerKey)
        session.date = start
        session.note = entry.displayNameZh
        session.sourceKind = ToolUsageEntry.sourceKind
        session.sourceId = entry.rawValue
        session.totalDurationMinutes = max(1, Int((seconds / 60).rounded()))
        // ⛔ 到此为止：不建 DrillEntry、不写 made/target、不写 planId。

        context.insert(session)
        let pending = SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: session.id,
            operation: SyncOperation.create, ownerKey: ownerKey)
        context.insert(pending)
        do {
            try context.saveTrainingChanges()
        } catch {
            context.deleteTrainingModel(pending)
            context.deleteTrainingModel(session)
            print("[ToolUsageTracker] save failed: \(error.localizedDescription)")
            return nil
        }

        // Source, read summary and upload intent become durable together.
        return session
    }
}

// MARK: - View 埋点

struct TrainingActivityPausedKey: PreferenceKey {
    static var defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// 每次前台访问累计有效时间；编辑暂停不另起记录，离页或后台统一结算。
private struct ToolUsageSessionModifier: ViewModifier {
    let entry: ToolUsageEntry

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    @State private var clock = ActiveVisitClock()
    @State private var paused = false
    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .onAppear { visible = true; resumeIfActive() }
            .onDisappear { visible = false; flush() }
            .onPreferenceChange(TrainingActivityPausedKey.self) { value in
                paused = value
                if value { clock.pause(at: Date()) }
                else { resumeIfActive() }
            }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active:
                    // 回前台且页面仍在：开新一段计时。
                    resumeIfActive()
                default:
                    // 退到后台/失活：结算当前段，后台时间不计入活跃度。
                    flush()
                }
            }
    }

    private func flush() {
        guard let segment = clock.finish(at: Date()) else { return }
        let requestedOwner = CurrentOwnerContext.shared.ownerKey
        Task { @MainActor in
            do {
                try await TrainingWriteAdmission.perform(in: modelContext.container) {
                    guard CurrentOwnerContext.shared.ownerKey == requestedOwner else { throw CancellationError() }
                    ToolUsageTracker.record(entry: entry, start: segment.start,
                        end: segment.start.addingTimeInterval(segment.seconds), context: modelContext)
                }
            } catch is CancellationError { }
            catch { PracticeRecoveryDiagnostics.record(error, stage: "tool.writeAdmission") }
        }
    }

    private func resumeIfActive() {
        if visible && !paused && scenePhase == .active { clock.resume(at: Date()) }
    }
}

extension View {
    /// 记录本页的工具使用活跃度（`kind="tool"`，只记日期与时长）。
    func toolUsageSession(_ entry: ToolUsageEntry) -> some View {
        modifier(ToolUsageSessionModifier(entry: entry))
    }
}
