import SwiftUI
import SwiftData

/// A content-evaluation scope, not a result cache. Release builds execute the
/// supplied work directly; an explicitly injected DEBUG probe measures callers.
struct TrainingContentEvaluation {
    #if DEBUG
    private var probe: TrainingDerivedWorkProbe?
    private var scopeID: Int?
    init(probe: TrainingDerivedWorkProbe?, scope: String) {
        self.probe = probe
        self.scopeID = probe?.begin(scope)
    }
    #endif
    init() { }

    func measure<Value>(_ operation: String, inputs: Int, _ work: () -> Value) -> Value {
        let value = work()
        #if DEBUG
        if let scopeID { probe?.record(scopeID: scopeID, operation: operation, inputs: inputs) }
        #endif
        return value
    }
}

#if DEBUG
/// Scoped to a test's hosting view. It stores counts only, never SwiftData objects,
/// and publishes no state back into SwiftUI. No process-wide reset is needed.
final class TrainingDerivedWorkProbe {
    struct Scope: Codable {
        let id: Int
        let name: String
        var calls: [String: Int] = [:]
        var inputs: [String: Int] = [:]
    }
    private var nextID = 0
    private(set) var scopes: [Scope] = []

    fileprivate func begin(_ name: String) -> Int {
        nextID += 1
        if scopes.count == 256 { scopes.removeFirst() }
        scopes.append(Scope(id: nextID, name: name))
        return nextID
    }
    fileprivate func record(scopeID: Int, operation: String, inputs: Int) {
        guard let index = scopes.firstIndex(where: { $0.id == scopeID }) else { return }
        scopes[index].calls[operation, default: 0] += 1
        scopes[index].inputs[operation, default: 0] += inputs
    }
}

private struct TrainingDerivedWorkProbeKey: EnvironmentKey {
    static let defaultValue: TrainingDerivedWorkProbe? = nil
}
extension EnvironmentValues {
    var trainingDerivedWorkProbe: TrainingDerivedWorkProbe? {
        get { self[TrainingDerivedWorkProbeKey.self] }
        set { self[TrainingDerivedWorkProbeKey.self] = newValue }
    }
}
#endif

// MARK: - Training Navigation

enum TrainingRoute: Hashable {
    case notes, manualTraining, reminder, help
    case dailyClearance
    case planList
    case planDetail(planId: String)
    case drillDetail(drillId: String)
    case customPlanBuilder
    case customPlanEdit(planId: UUID)
}

// MARK: - Plan List View

struct PlanListView: View {
    let ownerKey: String
    @State private var trainingWriteAction = TrainingForegroundAction()
    @State private var plans: [OfficialPlan] = []
    @State private var isLoading = true
    @Query(sort: \CustomPlan.createdAt, order: .reverse) private var customPlans: [CustomPlan]
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(AppRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @State private var planToDelete: CustomPlan?
    @State private var showDeleteConfirm = false
    @State private var toast: BTToastMessage?
    @Query private var activePlans: [UserActivePlan]
    @Query private var schedules: [TodayTrainingSchedule]
    @Query private var trainingSessions: [TrainingSession]
    #if DEBUG
    @Environment(\.trainingDerivedWorkProbe) private var workProbe
    #endif

    init(ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.ownerKey = ownerKey
        _customPlans = Query(
            filter: #Predicate { $0.ownerKey == ownerKey },
            sort: \CustomPlan.createdAt,
            order: .reverse
        )
        _activePlans = Query(filter: #Predicate { $0.ownerKey == ownerKey })
        _schedules = Query(filter: #Predicate { $0.ownerKey == ownerKey })
        _trainingSessions = Query(filter: #Predicate { $0.ownerKey == ownerKey })
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if isLoading {
                    BTDrillListSkeleton()
                        .transition(.opacity)
                        .frame(maxWidth: .infinity, minHeight: 300)
                } else {
                    LazyVStack(spacing: Spacing.xxxl) {
                        if plans.isEmpty && customPlans.isEmpty {
                            // System content not ready — keep「暂无」tone (F-ST-06).
                            BTEmptyState(
                                icon: "calendar",
                                title: "暂无训练计划",
                                subtitle: "计划内容正在准备中"
                            )
                        }

                        officialPlansSection

                        customPlansSection
                    }
                    .padding(.vertical, Spacing.lg)
                    .transition(.opacity)
                }
            }
            .task {
                await loadPlans()
                restorePlanListScroll(proxy)
            }
            .onChange(of: router.trainingPath.count) { oldCount, newCount in
                guard newCount < oldCount else { return }
                restorePlanListScroll(proxy)
            }
        }
        .animation(BTMotion.easeFast, value: isLoading)
        .background(.btBG)
        .navigationTitle("训练计划")
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                NavigationLink(value: TrainingRoute.customPlanBuilder) {
                    Text("新建")
                }
            }
        }
        .btToast($toast)
        // F-OV-02: destructive clear/delete → confirmationDialog (cancel first).
        .confirmationDialog(
            "删除模版",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("取消", role: .cancel) { planToDelete = nil }
            Button("删除", role: .destructive) { deleteCustomPlan() }
        } message: {
            Text("确定要删除「\(planToDelete?.name ?? "")」吗？此操作不可撤销。")
        }
    }

    private var hasActivePlan: Bool { !activePlans.isEmpty }

    // MARK: - Official Plans Section

    /// 货架顺序 = `Plans/index.json`（`loadAllPlans` 保序）。不再按 `targetLevel` 分节。
    private var officialPlansSection: some View {
        Group {
            if !plans.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    officialSectionHeader
                        .padding(.horizontal, Spacing.lg)

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: Spacing.md),
                            GridItem(.flexible(), spacing: Spacing.md)
                        ],
                        spacing: Spacing.md
                    ) {
                        ForEach(Array(plans.enumerated()), id: \.element.id) { index, plan in
                            Button {
                                router.planListRestoreID = plan.id
                                router.trainingPath.append(
                                    TrainingRoute.planDetail(planId: plan.id)
                                )
                            } label: {
                                PlanCard(plan: plan, issueNumber: index + 1, isUnlocked: subscriptionManager.isPremium, status: PlanProgressService.displayState(for: plan.id, in: activePlans))
                            }
                            .buttonStyle(.plain)
                            .id(plan.id)
                            .accessibilityIdentifier("planListPoster-\(plan.id)")
                        }
                    }
                    .padding(.horizontal, Spacing.lg)
                }
            }
        }
    }

    private var officialSectionHeader: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: "calendar")
                    .font(.btCaption2)
                    .foregroundStyle(.btBrandSignature)
                Text("官方")
                    .font(.btCaption2)
                    .foregroundStyle(.btTextTertiary)
            }

            HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                Text("官方计划")
                    .font(.btTitle)
                    .foregroundStyle(.btText)

                BTGoldRule()
                    .padding(.bottom, 6)

                Spacer()

                Text("\(plans.count)")
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .monospacedDigit()
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, 2)
                    .background(.btBGTertiary)
                    .clipShape(Capsule())
            }
        }
    }

    // MARK: - Custom Plans Section

    private var customPlansSection: some View {
        Group {
            if !customPlans.isEmpty {
                #if DEBUG
                let evaluation = TrainingContentEvaluation(probe: workProbe, scope: "planList.customPlans")
                #else
                let evaluation = TrainingContentEvaluation()
                #endif
                let counts = evaluation.measure("templateCounts", inputs: trainingSessions.count) {
                    TemplatePracticeCounts.make(sessions: trainingSessions, ownerKey: ownerKey)
                }
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    customSectionHeader
                        .padding(.horizontal, Spacing.lg)

                    VStack(spacing: Spacing.md) {
                        ForEach(Array(customPlans.enumerated()), id: \.element.id) { index, plan in
                            customPlanCard(plan, issueNumber: index + 1, practiceCount: counts[plan.id, default: 0])
                        }
                    }
                    .padding(.horizontal, Spacing.lg)
                }
            }
        }
    }

    private var customSectionHeader: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: BTIcon.hammer)
                    .font(.btCaption2)
                    .foregroundStyle(.btBrandSignature)
                Text("自建清单")
                    .font(.btCaption2)
                    .foregroundStyle(.btTextTertiary)
            }

            HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                Text("我的模版")
                    .font(.btTitle)
                    .foregroundStyle(.btText)

                BTGoldRule()
                    .padding(.bottom, 6)

                Spacer()

                Text("\(customPlans.count)")
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .monospacedDigit()
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, 2)
                    .background(.btBGTertiary)
                    .clipShape(Capsule())
            }
        }
    }

    private func customPlanCard(_ plan: CustomPlan, issueNumber: Int, practiceCount: Int) -> some View {
        let isActive = isUsedToday(plan)

        return BTTemplateCard(
            planID: plan.id, issueNumber: issueNumber, title: plan.name,
            actionNames: plan.drills.sorted { $0.order < $1.order }.map(\.drillNameZh),
            isScheduled: isActive, practiceCount: practiceCount,
            editIdentifier: "planList.template.edit.\(plan.id)",
            onEdit: {
                router.planListRestoreID = plan.id.uuidString
                router.trainingPath.append(TrainingRoute.customPlanEdit(planId: plan.id))
            }
        ) {
            Menu {
                NavigationLink(value: TrainingRoute.customPlanEdit(planId: plan.id)) {
                    Label("编辑", systemImage: "pencil")
                }
                Button {
                    requestUseForToday(plan)
                } label: {
                    Label(isActive ? "已在今日安排" : "加入今日安排", systemImage: "plus.circle")
                }
                Button(role: .destructive) {
                    requestDelete(plan)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            } label: {
                Image(systemName: BTIcon.menuCircle)
                    .font(.btCallout)
                    .foregroundStyle(.btTextTertiary)
                    .frame(width: 44, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("管理模版，\(plan.name)")
            .accessibilityIdentifier("planList.template.menu.\(plan.id)")
        }
        .onLongPressGesture { requestDelete(plan) }
        .id(plan.id.uuidString)
    }



    // MARK: - Actions

    private func isUsedToday(_ plan: CustomPlan) -> Bool {
        let key = TodayTrainingScheduleService.localDayKey(for: .now, timeZone: .current)
        return schedules.first(where: { $0.localDayKey == key && $0.archivedAt == nil })?.items.contains {
            $0.sourceKind == TodayScheduleSourceKind.template &&
            $0.sourceId == plan.id.uuidString &&
            ($0.state == TodayScheduleItemState.pending || $0.state == TodayScheduleItemState.inProgress)
        } ?? false
    }



    private func requestUseForToday(_ plan: CustomPlan) {
        if isUsedToday(plan) {
            BTToast.present("已是今日训练", tone: .info) { toast = $0 }
            return
        }
        addTemplateToToday(plan)
    }

    private func requestDelete(_ plan: CustomPlan) {
        planToDelete = plan
        showDeleteConfirm = true
    }

    private func addTemplateToToday(_ plan: CustomPlan) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { addTemplateToToday(plan) }
            return
        }
        do {
            _ = try TodayTrainingScheduleService(context: modelContext).addTemplate(plan)
            BTToast.present("已加入今日安排") { toast = $0 }
        } catch {
            print("[PlanListView] add template failed: \(error)")
            BTToast.present("无法加入今日安排，请稍后重试", tone: .error) { toast = $0 }
        }
    }

    private func deleteCustomPlan() {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { deleteCustomPlan() }
            return
        }
        guard let plan = planToDelete else { return }
        let planID = plan.id, planIdStr = plan.id.uuidString
        let writer = ModelContext(modelContext.container); writer.autosaveEnabled = false
        do {
            guard let stored = try writer.fetch(FetchDescriptor<CustomPlan>(predicate:
                #Predicate { $0.id == planID && $0.ownerKey == ownerKey })).first else { planToDelete = nil; return }
            let descriptor = FetchDescriptor<UserActivePlan>(
                predicate: #Predicate { $0.ownerKey == ownerKey && $0.planId == planIdStr }
            )
            let actives = try writer.fetch(descriptor)
            writer.deleteTrainingModel(stored)
            for active in actives {
                writer.deleteTrainingModel(active)
            }
            try writer.saveTrainingChanges()
            planToDelete = nil
        } catch {
            writer.rollback()
            print("[PlanListView] delete failed: \(error)")
            BTToast.present("删除失败，请稍后重试", tone: .error) { toast = $0 }
        }
    }

    private func loadPlans() async {
        if !plans.isEmpty { return }
        isLoading = true
        plans = await PlanContentService.shared.loadAllPlans()
        withAnimation(BTMotion.easeFast) {
            isLoading = false
        }
    }

    private func restorePlanListScroll(_ proxy: ScrollViewProxy) {
        guard let id = router.planListRestoreID else { return }
        proxy.scrollTo(id, anchor: .center)
    }

}

// MARK: - Custom plan motif (shared with TrainingHomeView)

/// Hash `CustomPlan.id` onto the 12-template `CoverArtKey` pool (v46 D-v46-16).
enum CustomPlanAtmosphere {
    static func art(for planId: UUID) -> CoverArtKey {
        let pool = AtmosphereCatalog.templatePool
        return pool[stableIndex(for: planId) % pool.count]
    }

    static func fallbackPair() -> CoverPalette.Pair {
        CoverPalette.Pair(
            top: Color(white: 0.18),
            bottom: Color(white: 0.08)
        )
    }

    static func stableIndex(for planId: UUID) -> Int {
        let u = planId.uuid
        let bytes: [UInt8] = [
            u.0, u.1, u.2, u.3, u.4, u.5, u.6, u.7,
            u.8, u.9, u.10, u.11, u.12, u.13, u.14, u.15
        ]
        var hash = 0
        for byte in bytes {
            hash = hash &* 31 &+ Int(byte)
        }
        return hash & Int.max
    }
}

struct CustomPlanThumbnail: View {
    let planId: UUID
    let issueNumber: Int
    var side: CGFloat? = 72

    var body: some View {
        ZStack(alignment: .topLeading) {
            BTAtmosphereLayer(
                image: .art(CustomPlanAtmosphere.art(for: planId)),
                pair: CustomPlanAtmosphere.fallbackPair(),
                crop: .list,
                showsColorWash: false,
                showsNeutralScrim: true
            )

            Text(String(format: "%02d", issueNumber))
                .font(.btCaption2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.92))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.black.opacity(0.38), in: Capsule())
                .padding(Spacing.xs)
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
        .accessibilityHidden(true)
    }
}

// MARK: - Plan Card

private struct PlanCard: View {
    let plan: OfficialPlan
    let issueNumber: Int
    let isUnlocked: Bool
    let status: String?

    private var levelName: String {
        let raw = plan.targetLevel.components(separatedBy: "→").last?.trimmingCharacters(in: .whitespaces) ?? plan.targetLevel
        return DrillLevel(rawValue: raw)?.displayName ?? plan.targetLevel
    }

    var body: some View {
        BTContentGridCard(
            title: plan.nameZh,
            subtitle: "\(plan.stages.count) 阶段 · \(plan.lessonCount) 课",
            coverAspectRatio: 4.0 / 3.0
        ) {
            ZStack(alignment: .topTrailing) {
                BTPlanCover(
                    planId: plan.id,
                    targetLevel: plan.targetLevel,
                    issueNumber: issueNumber,
                    mode: .list
                )
                if plan.isPremium {
                    BTProBadge(isUnlocked: isUnlocked)
                        .padding(Spacing.sm)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                BTPlanActivationBadge(status: status).padding(Spacing.sm)
            }
        }
    }
}

// MARK: - Previews

#Preview("Light") {
    NavigationStack {
        PlanListView()
    }
    .environment(AppRouter())
}

#Preview("Dark") {
    NavigationStack {
        PlanListView()
    }
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}
