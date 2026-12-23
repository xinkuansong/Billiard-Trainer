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
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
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
                                title: language.text(.planListEmpty),
                                subtitle: language.text(.planListPreparing)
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
        .navigationTitle(language.text(.planListTitle))
        #if DEBUG
        .background {
            CueLocalizedBackItem(label: language.text(.back))
                .frame(width: 0, height: 0)
        }
        #endif
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                NavigationLink(value: TrainingRoute.customPlanBuilder) {
                    Text(language.text(.planListNew))
                }
                .accessibilityLabel(language.text(.homeNewTemplate))
                .accessibilityIdentifier("planList.createTemplate")
            }
        }
        .btToast($toast)
        // F-OV-02: destructive clear/delete → confirmationDialog (cancel first).
        .confirmationDialog(
            language.text(.homeDeleteTemplate),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(language.text(.historyCancel), role: .cancel) { planToDelete = nil }
            Button(language.text(.historyDelete), role: .destructive) { deleteCustomPlan() }
        } message: {
            Text(language.text(.homeDeleteWarning).replacingOccurrences(of: "{title}", with: planToDelete?.name ?? ""))
        }
    }

    private var hasActivePlan: Bool { !activePlans.isEmpty }

    // MARK: - Official Plans Section

    /// 货架顺序 = `Plans/index.json`（`loadAllPlans` 保序）。不再按 `targetLevel` 分节。
    private var officialPlansSection: some View {
        Group {
            if !plans.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    sectionHeader(icon: "calendar", eyebrow: .planListOfficial, title: .homePlans, count: plans.count)
                        .padding(.horizontal, Spacing.lg)

                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.md,
                                                           alignment: language == .english ? .top : nil),
                                       count: typeSize.isAccessibilitySize ? 1 : 2),
                        spacing: Spacing.md
                    ) {
                        ForEach(Array(plans.enumerated()), id: \.element.id) { index, plan in
                            Button {
                                router.planListRestoreID = plan.id
                                router.trainingPath.append(
                                    TrainingRoute.planDetail(planId: plan.id)
                                )
                            } label: {
                                PlanCard(
                                    plan: plan, issueNumber: index + 1, isUnlocked: subscriptionManager.isPremium,
                                    status: PlanProgressService.displayState(for: plan.id, in: activePlans)
                                )
                                .contentShape(Rectangle())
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

    private func sectionHeader(icon: String, eyebrow: CueLanguage.Key, title: CueLanguage.Key, count: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: icon)
                    .foregroundStyle(.btBrandSignature)
                    .accessibilityHidden(true)
                Text(language.text(eyebrow))
                    .foregroundStyle(.btTextTertiary)
            }
            .font(typeSize.isAccessibilitySize ? .caption2 : .btCaption2)

            HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                Text(language.text(title))
                    .font(typeSize.isAccessibilitySize ? .title3.bold() : .btTitle)
                    .foregroundStyle(.btText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                if !typeSize.isAccessibilitySize {
                    BTGoldRule().padding(.bottom, 6)
                }

                Spacer(minLength: 0)

                Text(String(count))
                    .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .monospacedDigit()
                    .fixedSize()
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
                    sectionHeader(icon: BTIcon.hammer, eyebrow: .planListCustom, title: .historyTemplates, count: customPlans.count)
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

    private func customPlanCard(_ plan: CustomPlan, issueNumber: Int, practiceCount: Int) -> some View {
        let isActive = isUsedToday(plan)

        return BTTemplateCard(
            planID: plan.id, issueNumber: issueNumber, title: plan.name,
            actionNames: plan.drills.sorted { $0.order < $1.order }.map {
                CueDrillText.currentName(id: $0.drillId, original: $0.drillNameZh, language: language)
            },
            isScheduled: isActive, practiceCount: practiceCount,
            editIdentifier: "planList.template.edit.\(plan.id)",
            onEdit: {
                router.planListRestoreID = plan.id.uuidString
                router.trainingPath.append(TrainingRoute.customPlanEdit(planId: plan.id))
            }
        ) {
            Menu {
                NavigationLink(value: TrainingRoute.customPlanEdit(planId: plan.id)) {
                    Label(language.text(.summaryEdit), systemImage: "pencil")
                }
                Button {
                    requestUseForToday(plan)
                } label: {
                    Label(language.text(isActive ? .homeAlreadyScheduled : .homeAddLesson), systemImage: "plus.circle")
                }
                Button(role: .destructive) {
                    requestDelete(plan)
                } label: {
                    Label(language.text(.historyDelete), systemImage: "trash")
                }
            } label: {
                BTTemplateMenuIcon()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(language.text(.homeManageTemplate).replacingOccurrences(of: "{title}", with: plan.name))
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
            BTToast.present(language.text(.planListAlreadyToday), tone: .info) { toast = $0 }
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
            BTToast.present(language.text(.homeAddedLesson)) { toast = $0 }
        } catch {
            print("[PlanListView] add template failed: \(error)")
            BTToast.present(language.text(.planListAddFailed), tone: .error) { toast = $0 }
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
            BTToast.present(language.text(.homeDeleteTemplateFailed), tone: .error) { toast = $0 }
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
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    let plan: OfficialPlan
    let issueNumber: Int
    let isUnlocked: Bool
    let status: String?

    var body: some View {
        let display = CuePlanText.resolve(planID: plan.id, language: language)
        let localized = display.text("nameZh", fallback: "")
        let title = localized.isEmpty ? plan.nameZh : localized
        let showOriginal = language != .simplified && localized.isEmpty

        if typeSize.isAccessibilitySize {
            // The shared grid shell uses a fixed headline size. Let both lines
            // of the single-column card follow Dynamic Type without a line cap.
            VStack(alignment: .leading, spacing: 0) {
                poster.aspectRatio(4.0 / 3.0, contentMode: .fit)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(title).font(.headline).foregroundStyle(.btText)
                    details(showOriginal: showOriginal)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
            }
            .background(.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
        } else {
            BTContentGridCard(title: title, coverAspectRatio: 4.0 / 3.0,
                              titleLineLimit: language == .english ? nil : 3) {
                poster
            } meta: {
                details(showOriginal: showOriginal)
            }
        }
    }

    private var poster: some View {
        ZStack(alignment: .topTrailing) {
            BTPlanCover(
                planId: plan.id,
                targetLevel: plan.targetLevel,
                issueNumber: issueNumber,
                mode: .list
            )
            if plan.isPremium {
                BTProBadge(isUnlocked: isUnlocked).padding(Spacing.sm)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            BTPlanActivationBadge(status: status).padding(Spacing.sm)
        }
    }

    private func details(showOriginal: Bool) -> some View {
        let stages = language.countText(plan.stages.count == 1 ? .homeOneStage : .homeManyStages, plan.stages.count)
        let lessons = language.countText(plan.lessonCount == 1 ? .homeOneLesson : .homeManyLessons, plan.lessonCount)
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            ViewThatFits(in: .horizontal) {
                Text(stages + " · " + lessons).fixedSize()
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(stages)
                    Text(lessons)
                }
            }
            if showOriginal { Text(language.text(.homePlanOriginal)) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
        .foregroundStyle(.btTextSecondary)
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
