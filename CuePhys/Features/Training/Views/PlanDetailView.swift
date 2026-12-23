import SwiftUI
import SwiftData

enum PlanDetailPrimaryAction: Equatable {
    case start, switchPlan, arrangeToday, review

    static func resolve(recordStatus: String?, isCurrentPlanActive: Bool, hasAnotherActivePlan: Bool) -> Self {
        if recordStatus == "completed" { return .review }
        if isCurrentPlanActive { return .arrangeToday }
        if hasAnotherActivePlan { return .switchPlan }
        return .start
    }

    var title: String { CueLanguage.simplified.text(titleKey) }

    var titleKey: CueLanguage.Key {
        switch self {
        case .start: return .planDetailStart
        case .switchPlan: return .planDetailSwitch
        case .arrangeToday: return .planDetailArrange
        case .review: return .planDetailReview
        }
    }
}

enum PlanLessonDisplayState: Equatable {
    case current, completed, previewed, notStarted

    static func resolve(
        lessonID: String,
        lessonOrdinal: Int,
        currentLessonID: String?,
        currentOrdinal: Int?,
        planRecordStatus: String?,
        completedLessonIDs: Set<String>
    ) -> Self {
        if currentLessonID == lessonID && planRecordStatus == "active" { return .current }
        if completedLessonIDs.contains(lessonID) {
            if let currentOrdinal, lessonOrdinal >= currentOrdinal { return .previewed }
            return .completed
        }
        return .notStarted
    }
}

private struct LessonCardAnchorKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct PlanDetailView: View {
    let planId: String
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize

    // Keep the visible plan separate from the identifiers and snapshots used for scheduling.
    private var accessible: Bool { typeSize.isAccessibilitySize }
    private var caption: Font { accessible ? .caption : .btCaption }
    private var separator: String { language == .english ? ", " : "，" }

    private func lessons(_ count: Int) -> String {
        language.countText(count == 1 ? .planDetailLessonOne : .planDetailLessonMany, count)
    }

    private func approx(_ minutes: Int) -> String {
        language.countText(.planDetailMinutes, minutes)
    }

    private func named(_ key: CueLanguage.Key, _ name: String) -> String {
        language.text(key).replacingOccurrences(of: "{name}", with: name)
    }

    private var planText: CuePlanText { .resolve(planID: planId, language: language) }

    private func stageTitle(_ stage: PlanStage) -> String {
        planText.text(stage.id + "/title", fallback: stage.title)
    }

    private func lessonTitle(_ lesson: PlanLesson) -> String {
        planText.text(lesson.id + "/title", fallback: lesson.title)
    }
    let ownerKey: String
    @State private var trainingWriteAction = TrainingForegroundAction()
    @StateObject private var profile: OwnerProfileStore

    init(planId: String, ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.planId = planId
        self.ownerKey = ownerKey
        _profile = StateObject(wrappedValue: OwnerProfileStore(ownerKey: ownerKey))
    }

    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var plan: OfficialPlan?
    @State private var isLoading = true
    @State private var expandedWeeks: Set<Int> = []
    @State private var showActivateConfirm = false
    @State private var hasActivePlan = false
    @State private var isCurrentPlanActive = false
    @State private var drillNames: [String: String] = [:]
    @State private var drillContents: [String: DrillContent] = [:]
    @State private var showSubscription = false
    @State private var seriesIssueNumber: Int = 1
    @State private var seriesIssueTotal: Int = 1
    @State private var activeCurrentWeek: Int? = nil
    @State private var activeLessonID: String?
    @State private var planRecordStatus: String?
    @State private var completedLessonIDs: Set<String> = []
    @State private var selectedLessonIDs: Set<String> = []
    @State private var showArrangeSheet = false
    @State private var toast: BTToastMessage?
    @State private var didInstallV54Fixture = false
    @State private var didInitializeExpansion = false
    /// 展开逐球形明细的计划条目键（week-day-phase-drill）。
    @State private var expandedDrillKeys: Set<String> = []

    var body: some View {
        content
    }

    private var content: some View {
        // A multiline action needs its own space so the final dose stays reachable.
        let layout = accessible
            ? AnyLayout(VStackLayout(spacing: 0))
            : AnyLayout(ZStackLayout(alignment: .bottom))
        return layout {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let plan {
                ScrollView {
                    VStack(spacing: Spacing.xl) {
                        heroHeader(plan)
                        if language != .simplified && planText.text("nameZh", fallback: "").isEmpty {
                            Text(language.text(.planFallback)).font(accessible ? .footnote : .btFootnote)
                        }

                        weeksList(plan)
                            .padding(.horizontal, Spacing.lg)

                        if !accessible { Spacer(minLength: 96) }
                    }
                    .padding(.bottom, accessible ? Spacing.lg : 0)
                }

                fixedActivateButton(plan)
            } else {
                BTEmptyState(
                    icon: "exclamationmark.triangle",
                    title: language.text(.planDetailLoad),
                    subtitle: language.text(.planDetailInvalid)
                )
            }
        }
        .background(.btBG)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        // Keep the status bar on the app background even when the artwork scrolls behind it.
        .toolbarBackground(Color.btBG, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        #if DEBUG
        .background {
            CueLocalizedBackItem(label: language.text(.back))
                .frame(width: 0, height: 0)
        }
        #endif
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .topBarTrailing) {
                    proToolbarBadge
                }
                .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarTrailing) {
                    proToolbarBadge
                }
            }
        }
        .task {
            await loadPlan()
        }
        .sheet(isPresented: $showSubscription) {
            SubscriptionView()
                .environmentObject(subscriptionManager)
        }
        .sheet(isPresented: $showArrangeSheet) {
            if let plan { arrangementSheet(plan) }
        }
        .btToast($toast)
        .alert(language.text(.planDetailActivate), isPresented: $showActivateConfirm) {
            Button(language.text(.historyCancel), role: .cancel) {}
            Button(language.text(.planDetailConfirm)) { activatePlan() }
        } message: {
            if hasActivePlan {
                Text(language.text(.planDetailReplace))
            } else {
                Text(named(.planDetailConfirmName, planText.text("nameZh", fallback: plan?.nameZh ?? "")))
            }
        }
    }

    @ViewBuilder
    private var proToolbarBadge: some View {
        if plan?.isPremium == true {
            BTProBadge(isUnlocked: subscriptionManager.isPremium, prominent: true)
        }
    }

    // MARK: - Plan cover

    private func heroHeader(_ plan: OfficialPlan) -> some View {
        // Keep text off the artwork at every width, including longer localized titles.
        VStack(alignment: .leading, spacing: 0) {
            BTPlanCover(
                planId: plan.id,
                targetLevel: plan.targetLevel,
                issueNumber: seriesIssueNumber,
                mode: .hero
            )
            .frame(height: 128)
            heroText(plan)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.btBGSecondary)
        }
    }

    private func heroText(_ plan: OfficialPlan) -> some View {
        let name = planText.text("nameZh", fallback: plan.nameZh)
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(seriesName(for: plan.targetLevel))
                .font(accessible ? .footnote : .btFootnote)
                .foregroundStyle(.btTextAnnotation)

            if accessible {
                // Prefer a complete title at a Dynamic Type size that fits the available width.
                // Longer names can still wrap without an ellipsis or a fixed height.
                ViewThatFits(in: .horizontal) {
                    Text(name).font(.system(.title, design: .rounded).bold())
                    Text(name).font(.system(.title3, design: .rounded).bold())
                    Text(name).font(.system(.callout, design: .rounded).bold())
                    Text(name).font(.system(.footnote, design: .rounded).bold())
                }
                .foregroundStyle(.btText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            } else {
                Text(name)
                    .font(.system(.title, design: .rounded).bold())
                    .foregroundStyle(.btText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }

            Text(heroSubtitle(plan))
                .font(accessible ? .footnote : .btFootnote)
                .foregroundStyle(.btText)
                .monospacedDigit()

            Text(durationEstimate(plan))
                .font(caption)
                .foregroundStyle(.btTextAnnotation)
                .monospacedDigit()
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, accessible ? Spacing.lg : Spacing.sm)
        .padding(.bottom, Spacing.sm)
    }

    private func heroSubtitle(_ plan: OfficialPlan) -> String {
        [
            language.countText(plan.stages.count == 1 ? .planDetailStageOne : .planDetailStageMany, plan.stages.count),
            lessons(plan.lessonCount),
            language.countText(.planDetailPerLesson, plan.minutesPerSession)
        ].joined(separator: " · ")
    }

    private func durationEstimate(_ plan: OfficialPlan) -> String {
        let ordinal = activeLessonID.flatMap { id in plan.lessons.firstIndex { $0.id == id } }
        let weeks = PlanDurationEstimate.remainingWeeks(
            lessonCount: plan.lessonCount,
            currentOrdinal: planRecordStatus == "completed" ? nil : (ordinal ?? 0),
            weeklyGoalDays: profile.weeklyGoalDays
        )
        if planRecordStatus == "completed" { return language.text(.planDetailFinished) }
        return [
            language.countText(.planDetailPace, profile.weeklyGoalDays),
            language.countText(weeks == 1 ? .planDetailWeekOne : .planDetailWeekMany, weeks)
        ].joined(separator: language == .english ? " · " : separator)
    }


    private func planLevelName(_ level: String) -> String {
        let last = level.components(separatedBy: "→").last?.trimmingCharacters(in: .whitespaces) ?? level
        return DrillLevel(rawValue: last)?.displayName ?? level
    }

    // MARK: - Fixed Activate Button

    @ViewBuilder
    private func planActionLabel(_ title: String, icon: String? = nil, compactTitle: String? = nil) -> some View {
        if accessible {
            Group {
                if let compactTitle {
                    ViewThatFits(in: .horizontal) {
                        Text(title).fixedSize()
                        Text(compactTitle)
                    }
                } else {
                    Text(title)
                }
            }
            .font(.headline)
            .lineLimit(nil)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Spacing.sm)
        } else if let icon {
            Label(title, systemImage: icon)
        } else {
            Text(title)
        }
    }

    private var planActionStyle: BTButtonStyle {
        accessible ? .wrappingPrimary : .primary
    }

    private func fixedActivateButton(_ plan: OfficialPlan) -> some View {
        VStack {
            if !accessible { Spacer() }

            Group {
                if !plan.isPremium || subscriptionManager.isPremium {
                    Button {
                        handlePrimaryCTA(plan)
                    } label: {
                        planActionLabel(primaryCTATitle, icon: primaryCTAIcon)
                    }
                    .buttonStyle(planActionStyle)
                    .accessibilityIdentifier("planDetail.primaryCTA")
                    .transition(.opacity)
                } else {
                    Button {
                        showSubscription = true
                    } label: {
                        planActionLabel(language.text(.planDetailUnlock), icon: "lock.fill")
                    }
                    .buttonStyle(planActionStyle)
                    .transition(.opacity)
                }
            }
            .animation(BTMotion.springPanel, value: isCurrentPlanActive)
            // F-PL-13: bottom CTA horizontal inset stays Spacing.lg (Home xxl is out of W2-7 scope).
            .padding(.horizontal, Spacing.lg)
            .padding(.top, accessible ? Spacing.sm : 0)
            .padding(.bottom, Spacing.sm)
            .btTrainingPillObstacle()
            .background(alignment: .bottom) {
                if !accessible {
                    LinearGradient(
                        colors: [Color.btBG.opacity(0), Color.btBG],
                        startPoint: .top,
                        endPoint: .center
                    )
                    .frame(height: 100)
                    .allowsHitTesting(false)
                }
            }
        }
    }

    private var primaryCTATitle: String {
        language.text(primaryAction.titleKey)
    }

    private var primaryAction: PlanDetailPrimaryAction {
        .resolve(
            recordStatus: planRecordStatus,
            isCurrentPlanActive: isCurrentPlanActive,
            hasAnotherActivePlan: hasActivePlan && !isCurrentPlanActive
        )
    }

    private var primaryCTAIcon: String {
        (isCurrentPlanActive || planRecordStatus == "completed") ? "checklist" : "play.fill"
    }

    private func handlePrimaryCTA(_ plan: OfficialPlan) {
        if primaryAction == .arrangeToday || primaryAction == .review {
            prepareSelection(plan)
            showArrangeSheet = true
        } else {
            showActivateConfirm = true
        }
    }

    // MARK: - Stage / lesson curriculum

    private func weeksList(_ plan: OfficialPlan) -> some View {
        let isPremiumLocked = plan.isPremium && !subscriptionManager.isPremium
        let freePreviewCount = 1

        return VStack(alignment: .leading, spacing: Spacing.lg) {
            planSectionHeader(
                language.text(.planDetailOutline),
                trailing: language.progress(.planDetailOutlineTotal, index: plan.stages.count, count: plan.lessonCount)
            )

            if isPremiumLocked {
                ForEach(Array(plan.stages.prefix(freePreviewCount).enumerated()), id: \.element.id) { index, stage in
                    stageSection(stage, isLast: index == freePreviewCount - 1 && plan.stages.count == freePreviewCount)
                }

                BTPremiumLock(mode: .progressive(visibleItems: freePreviewCount)) {
                    showSubscription = true
                } content: {
                    EmptyView()
                }
            } else {
                ForEach(Array(plan.stages.enumerated()), id: \.element.id) { index, stage in
                    stageSection(stage, isLast: index == plan.stages.count - 1)
                }
            }
        }
    }

    private func planSectionHeader(_ title: String, trailing: String) -> some View {
        let heading = Text(title).font(accessible ? .title2.bold() : .btTitle).foregroundStyle(Color.btText)
        let summary = Text(trailing).font(caption).foregroundStyle(Color.btTextAnnotation).monospacedDigit()
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                heading
                Spacer()
                summary
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                heading
                summary
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func stageSection(_ stage: PlanStage, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(BTMotion.springPanel) {
                    if expandedWeeks.contains(stage.order) {
                        expandedWeeks.remove(stage.order)
                    } else {
                        expandedWeeks.insert(stage.order)
                    }
                }
            } label: {
                chapterHeader(stage)
                    .contentShape(Rectangle())
            }
            .buttonStyle(BTPressableStyle.row)
            .accessibilityIdentifier("planStage-\(stage.id)")
            .accessibilityValue(expandedWeeks.contains(stage.order) ? language.text(.scheduleExpanded) : language.text(.planDetailCollapsed))

            if expandedWeeks.contains(stage.order) {
                VStack(spacing: Spacing.md) {
                    ForEach(stage.lessons.sorted { $0.order < $1.order }) { lesson in
                        lessonSection(lesson, stage: stage)
                    }
                }
                .padding(.trailing, Spacing.lg)
                .overlayPreferenceValue(LessonCardAnchorKey.self) { anchors in
                    lessonProgressTrack(stage, anchors: anchors)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.md)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
    }

    private func chapterHeader(_ stage: PlanStage) -> some View {
        let totalMinutes = stage.lessons.reduce(0) { $0 + lessonEstimatedMinutes($1) }
        let isExpanded = expandedWeeks.contains(stage.order)

        let layout = accessible || language == .english
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.lg))
        return layout {
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                if language == .english {
                    Text(language.text(.planDetailStageLabel))
                        .font(caption)
                        .foregroundStyle(.btTextAnnotation)
                } else {
                    Text("第")
                        .font(caption)
                        .foregroundStyle(.btTextAnnotation)
                }
                Text("\(stage.order)")
                    .font(accessible ? .title2.bold() : .btChapterNumber)
                    .foregroundStyle(.btText)
                    .monospacedDigit()
                if language != .english {
                    Text(language.text(.planDetailStageLabel))
                        .font(caption)
                        .foregroundStyle(.btTextAnnotation)
                }
            }
            .fixedSize()
            .layoutPriority(1)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(alignment: .top, spacing: Spacing.sm) {
                    Text(stageTitle(stage))
                        .font(accessible ? .headline : .btTitle2)
                        .foregroundStyle(.btText)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: Spacing.sm)

                    // F-PL-11: single chevron + rotation instead of up/down symbol swap.
                    Image(systemName: BTIcon.chevronDown)
                        .font(.btHeadline)
                        .foregroundStyle(.btTextTertiary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }

                Text(lessons(stage.lessons.count) + " · " + approx(totalMinutes))
                    .font(caption)
                    .foregroundStyle(.btTextAnnotation)
                    .monospacedDigit()
            }
        }
        .padding(Spacing.lg)
        .accessibilityElement(children: .combine)
        .accessibilityLabel([language.countText(.planDetailStage, stage.order), stageTitle(stage),
                             lessons(stage.lessons.count), approx(totalMinutes)].joined(separator: separator))
    }

    // MARK: - Lesson Section

    private func lessonProgressTrack(
        _ stage: PlanStage,
        anchors: [String: Anchor<CGRect>]
    ) -> some View {
        GeometryReader { proxy in
            let lessons = stage.lessons.sorted { $0.order < $1.order }
            // Span the full lesson stack; circles follow each card's actual center.
            Path { path in
                let x = proxy.size.width - Spacing.xs
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: proxy.size.height))
            }
            .stroke(Color.btSeparator, lineWidth: 1)

            // Advance only through consecutive completed lessons: a later previewed
            // lesson must not paint the unfinished lessons before it as completed.
            let completedPrefix = lessons.prefix { lessonStatus($0).isCompleted }
            if let lastCompleted = completedPrefix.last,
               let anchor = anchors[lastCompleted.id] {
                let endY = completedPrefix.count == lessons.count
                    ? proxy.size.height : proxy[anchor].midY
                Path { path in
                    let x = proxy.size.width - Spacing.xs
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: endY))
                }
                .stroke(Color.btPrimary, lineWidth: 1)
            }

            ForEach(lessons) { lesson in
                if let anchor = anchors[lesson.id] {
                    let isCompleted = lessonStatus(lesson).isCompleted
                    Circle()
                        // White unfinished nodes are intentional in both appearances.
                        .fill(isCompleted ? Color.btPrimary : Color.white)
                        .overlay {
                            Circle().strokeBorder(
                                isCompleted ? Color.btPrimary : Color.btSeparator,
                                lineWidth: 1
                            )
                        }
                        .frame(width: Spacing.sm, height: Spacing.sm)
                        .position(x: proxy.size.width - Spacing.xs, y: proxy[anchor].midY)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func lessonSection(_ lesson: PlanLesson, stage: PlanStage) -> some View {
        let totalMin = lessonEstimatedMinutes(lesson)
        let activePhases = lesson.phases.filter { !$0.drills.isEmpty }
        let status = lessonStatus(lesson)
        let day = language.countText(.planDetailDay, lesson.order)
        let metadata = accessible
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.sm))

        return VStack(alignment: .leading, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                metadata {
                    Text(day)
                        .font(caption.weight(.semibold))
                        .foregroundStyle(.btText)
                        .accessibilityIdentifier("planLessonDay-\(lesson.id)")
                    if !accessible { Spacer(minLength: Spacing.sm) }
                    Text(status.title)
                        .font(caption.weight(.semibold))
                        .foregroundStyle(status.color)
                    Text(approx(totalMin))
                        .font(caption)
                        .foregroundStyle(.btTextAnnotation)
                        .monospacedDigit()
                }
                Text(lessonTitle(lesson))
                    .font(accessible ? .headline : .btTitleMedium)
                    .foregroundStyle(.btText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("planLessonTitle-\(lesson.id)")
            }

            BTPhaseTimeline(
                phases: activePhases.map { phase in
                    var entry = BTPhaseEntry.from(phase)
                    // R7/R11：阶段分钟由球数 ÷ 2.5 反算；无动作阶段保留原文案分钟。
                    if !phase.drills.isEmpty {
                        entry = BTPhaseEntry(
                            id: entry.id,
                            typeKey: entry.typeKey,
                            typeZh: entry.typeZh,
                            durationMinutes: phaseEstimatedMinutes(phase),
                            icon: entry.icon
                        )
                    }
                    return entry
                }
            ) { index, _ in
                let phase = activePhases[index]
                VStack(spacing: Spacing.xs) {
                    ForEach(Array(phase.drills.enumerated()), id: \.element.id) { drillIndex, ref in
                        drillTrackRow(
                            index: drillIndex,
                            ref: ref,
                            expandKey: "\(stage.id)-\(lesson.id)-\(phase.type)-\(ref.id)"
                        )
                    }
                }
            }
        }
        .padding(Spacing.lg)
        .background(.btBGTertiary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
        .anchorPreference(key: LessonCardAnchorKey.self, value: .bounds) {
            [lesson.id: $0]
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel([day, lessonTitle(lesson), status.title, approx(totalMin)].joined(separator: separator))
        .accessibilityIdentifier("planDetail.lesson.\(lesson.id)")
    }

    private func lessonEstimatedMinutes(_ lesson: PlanLesson) -> Int {
        lesson.phases.reduce(0) { acc, phase in
            acc + (phase.countsTowardSessionMinutes ? phaseEstimatedMinutes(phase) : 0)
        }
    }

    private struct LessonVisualStatus {
        let title: String
        let color: Color
        var isCompleted: Bool = false
    }

    private func lessonStatus(_ lesson: PlanLesson) -> LessonVisualStatus {
        guard let plan else { return .init(title: language.text(.planDetailNotStarted), color: .btTextAnnotation) }
        let ordinal = plan.lessons.firstIndex { $0.id == lesson.id } ?? 0
        let current = activeLessonID.flatMap { id in plan.lessons.firstIndex { $0.id == id } }
        switch PlanLessonDisplayState.resolve(
            lessonID: lesson.id,
            lessonOrdinal: ordinal,
            currentLessonID: activeLessonID,
            currentOrdinal: current,
            planRecordStatus: planRecordStatus,
            completedLessonIDs: completedLessonIDs
        ) {
        case .current: return .init(title: language.text(.planDetailCurrent), color: .btPrimary)
        case .completed: return .init(title: language.text(.scheduleCompleted), color: .btSuccess, isCompleted: true)
        case .previewed: return .init(title: language.text(.planDetailPreviewed), color: .btPrimary, isCompleted: true)
        case .notStarted: return .init(title: language.text(.planDetailNotStarted), color: .btTextAnnotation)
        }
    }

    private func drillTrackRow(index: Int, ref: PlanDrillRef, expandKey: String) -> some View {
        let options = TrainingDoseResolver.formationOptions(forDrillId: ref.drillId)
        let resolved = TrainingDoseResolver.resolve(
            content: drillContents[ref.drillId],
            dose: ref.dose,
            formationOptions: options
        )
        let original = drillNames[ref.drillId]
        let translated = original.flatMap { planText.localizedDrillName(id: ref.drillId, original: $0, language: language) }
        let name = translated ?? original ?? language.text(.planDetailMissingDrill)
        let isOriginal = language != .simplified && original != nil && translated == nil
        let lines = localizedDoseLines(resolved)
        let summary = language.countText(.planDetailLayouts, resolved.groups.count)
        // 仅多球形可展开；单球形第二行直接渲染统一剂量行，无 chevron。
        let isMulti = resolved.groups.count > 1
        let isExpanded = isMulti && expandedDrillKeys.contains(expandKey)
        let doseDescription = isMulti ? summary : lines.first ?? ""
        let spokenName = isOriginal ? name + separator + language.text(.planDetailOriginal) : name

        let row = accessible
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.sm))
        return row {
            VStack(spacing: Spacing.xs) {
                NavigationLink(value: TrainingRoute.drillDetail(drillId: ref.drillId)) {
                    drillThumbnail(ref).frame(minHeight: 44, alignment: .top)
                }
                .buttonStyle(BTPressableStyle.row)
                .accessibilityLabel(named(.planDetailViewDrill, spokenName))
                if isMulti {
                    Button {
                        withAnimation(BTMotion.springPanel) {
                            if isExpanded { expandedDrillKeys.remove(expandKey) }
                            else { expandedDrillKeys.insert(expandKey) }
                        }
                    } label: {
                        Image(systemName: BTIcon.chevronDown)
                            .font(caption)
                            .foregroundStyle(.btTextSecondary)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                            .frame(width: 64, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(BTPressableStyle.row)
                    .accessibilityIdentifier("planDrillDoseToggle-\(expandKey)")
                    .accessibilityLabel(named(isExpanded ? .planDetailCollapse : .planDetailExpand, name))
                    .accessibilityValue(isExpanded ? language.text(.scheduleExpanded) : language.text(.planDetailCollapsed))
                }
            }
            NavigationLink(value: TrainingRoute.drillDetail(drillId: ref.drillId)) {
                HStack(alignment: .center, spacing: Spacing.sm) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(name)
                            .font(accessible ? .callout : .btCallout)
                            .foregroundStyle(.btText)
                            .fixedSize(horizontal: false, vertical: true)
                        if isOriginal {
                            Text(language.text(.planDetailOriginal))
                                .font(.caption)
                                .foregroundStyle(.btTextAnnotation)
                        }
                        if isMulti {
                            Text(summary)
                                .font(accessible ? .footnote : .btFootnote)
                                .foregroundStyle(.btTextAnnotation)
                        }
                        if !isMulti || isExpanded {
                            VStack(alignment: .leading, spacing: Spacing.xs) {
                                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                                    Text(line)
                                        .font(.footnote)
                                        .foregroundStyle(.btTextAnnotation)
                                        .monospacedDigit()
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .accessibilityIdentifier("planDrillDoseDetail-\(ref.drillId)")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.btCaption2)
                        .foregroundStyle(.btTextTertiary)
                }
                .frame(minHeight: 44, alignment: .top)
                .contentShape(Rectangle())
            }
            .buttonStyle(BTPressableStyle.row)
            .accessibilityIdentifier("planDrillRow-\(ref.drillId)")
            .accessibilityLabel(doseDescription.isEmpty ? spokenName : spokenName + separator + doseDescription)
            .accessibilityHint(language.text(.planDetailOpenDrill))
        }
        .padding(.vertical, Spacing.xs)
    }

    /// Preserve the resolver's mode-dependent factor order and any plan-specific overrides.
    private func localizedDoseLines(_ dose: ResolvedDose) -> [String] {
        zip(dose.groups, dose.suggestedDoseLines()).enumerated().map { index, pair in
            let (group, line) = pair
            let mode: String?
            switch group.mode {
            case .sequence: mode = language.text(.planDetailSequence)
            case .repetition: mode = language.text(.planDetailRepeat)
            case .none: mode = nil
            }
            let layout = language.countText(.planDetailLayout, index + 1)
            let pieces: [String?] = [layout, mode, line.text]
            return pieces.compactMap { $0 }.joined(separator: " ")
        }
    }

    /// 单阶段分钟：有动作按球数 ÷ 2.5；空阶段用 JSON 时长。
    private func phaseEstimatedMinutes(_ phase: SessionPhase) -> Int {
        if phase.drills.isEmpty { return phase.durationMinutes }
        let balls = phase.drills.reduce(0) { acc, ref in
            acc + TrainingDoseResolver.resolve(
                content: drillContents[ref.drillId],
                dose: ref.dose
            ).totalBalls
        }
        return ResolvedDose.estimatedMinutes(forBalls: balls)
    }

    private func sessionEstimatedMinutes(_ session: PlanSession) -> Int {
        session.phases.reduce(0) { acc, phase in
            acc + (phase.countsTowardSessionMinutes ? phaseEstimatedMinutes(phase) : 0)
        }
    }

    @ViewBuilder
    private func drillThumbnail(_ ref: PlanDrillRef) -> some View {
        if let drill = drillContents[ref.drillId] {
            BTBakedDrillTable(drillId: drill.id)
                .frame(width: 64, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.xxs))
        } else {
            RoundedRectangle(cornerRadius: BTRadius.xxs)
                .fill(Color.btBGQuaternary.opacity(0.5))
                .frame(width: 64, height: 32)
                .overlay {
                    Image(systemName: "circle.dashed")
                        .font(.system(size: 10))
                        .foregroundStyle(.btTextTertiary)
                }
        }
    }

    // MARK: - Arrange today

    private func arrangementSheet(_ plan: OfficialPlan) -> some View {
        NavigationStack {
            VStack(spacing: 0) {
                List {
                    ForEach(plan.stages.sorted { $0.order < $1.order }) { stage in
                        Section("\(language.text(.planDetailStageLabel)) \(stage.order) · \(stageTitle(stage))") {
                            ForEach(stage.lessons.sorted { $0.order < $1.order }) { lesson in
                                arrangementLesson(lesson)
                            }
                        }
                    }
                    // The selection summary can be several screens tall at AX sizes.
                    if accessible { arrangementSummary(plan) }
                }

                VStack(alignment: .leading, spacing: Spacing.sm) {
                    if !accessible { arrangementSummary(plan) }
                    Button {
                        addSelectionToToday(plan)
                    } label: {
                        planActionLabel(language.text(.homeAddLesson),
                                        compactTitle: language == .english ? language.text(.homeAddToday) : nil)
                    }
                    .buttonStyle(planActionStyle)
                    .disabled(selectedLessonIDs.isEmpty)
                    .accessibilityLabel(language.text(.homeAddLesson))
                    .accessibilityIdentifier("planDetail.addToToday")
                }
                .padding(Spacing.lg)
                .background(.btBGSecondary)
            }
            .navigationTitle(language.text(.planDetailArrange))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(.historyCancel)) { showArrangeSheet = false }
                        .accessibilityIdentifier("planDetail.cancelArrangement")
                }
            }
            .onAppear {
                if selectedLessonIDs.isEmpty,
                   isCurrentPlanActive,
                   let defaultID = defaultArrangementLessonID(in: plan) {
                    selectedLessonIDs = [defaultID]
                }
            }
        }
    }

    private func arrangementSummary(_ plan: OfficialPlan) -> some View {
        Text(selectionSummary(plan))
            .font(accessible ? .subheadline : .btSubheadline)
            .foregroundStyle(.btTextSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("planDetail.arrangementSummary")
    }

    private func arrangementLesson(_ lesson: PlanLesson) -> some View {
        let selected = selectedLessonIDs.contains(lesson.id)
        let status = lessonStatus(lesson)
        let duration = approx(lessonEstimatedMinutes(lesson))
        let layout = accessible
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.sm))
        return Button {
            if selectedLessonIDs.contains(lesson.id) {
                selectedLessonIDs.remove(lesson.id)
            } else {
                selectedLessonIDs.insert(lesson.id)
            }
        } label: {
            HStack(alignment: accessible ? .top : .center, spacing: accessible ? Spacing.lg : Spacing.md) {
                if accessible {
                    // The shared indicator reserves 20 pt even when the inherited symbol is much wider.
                    BTSelectionIndicator(isSelected: selected)
                        .font(.system(size: 28))
                        .frame(width: 32, height: 44)
                } else {
                    BTSelectionIndicator(isSelected: selected)
                }
                layout {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(lessonTitle(lesson))
                            .foregroundStyle(.btText)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(status.title)
                            .font(caption)
                            .foregroundStyle(status.color)
                    }
                    if !accessible { Spacer(minLength: 0) }
                    Text(duration)
                        .font(caption)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: !accessible, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([
            lessonTitle(lesson), status.title, duration,
            language.text(selected ? .planDetailSelected : .planDetailUnselected)
        ].joined(separator: separator))
        .accessibilityIdentifier("planDetail.select.\(lesson.id)")
    }

    private func prepareSelection(_ plan: OfficialPlan) {
        if planRecordStatus == "completed" {
            selectedLessonIDs = []
        } else if isCurrentPlanActive, let defaultID = defaultArrangementLessonID(in: plan) {
            selectedLessonIDs = [defaultID]
        } else {
            selectedLessonIDs = []
        }
    }

    /// An active record is expected to have a cursor. The fallback keeps the
    /// composer deterministic while an old/migrated record repairs a missing
    /// cursor, choosing the first unfinished lesson instead of an arbitrary row.
    private func defaultArrangementLessonID(in plan: OfficialPlan) -> String? {
        if let activeLessonID, plan.lessons.contains(where: { $0.id == activeLessonID }) {
            return activeLessonID
        }
        return plan.lessons.first(where: { !completedLessonIDs.contains($0.id) })?.id
            ?? plan.lessons.first?.id
    }

    private func selectionSummary(_ plan: OfficialPlan) -> String {
        let ordinalByID = Dictionary(uniqueKeysWithValues: plan.lessons.enumerated().map {
            ($0.element.id, $0.offset)
        })
        let selected = Set(selectedLessonIDs.compactMap { ordinalByID[$0] })
        let current = activeLessonID.flatMap { ordinalByID[$0] }
        let roles = OfficialLessonRoleRules.classify(
            currentOrdinal: current, selectedOrdinals: selected, lessonCount: plan.lessonCount
        )
        let review = roles.values.filter { $0 == TodayScheduleProgressRole.review }.count
        let advance = roles.values.filter { $0 == TodayScheduleProgressRole.advanceEligible }.count
        let preview = roles.values.filter { $0 == TodayScheduleProgressRole.preview }.count
        var parts = [language.countText(.planDetailSelection, selected.count)]
        if review > 0 { parts.append(language.countText(.planDetailRepeats, review)) }
        if advance > 0 {
            parts.append(language.countText(advance == 1 ? .planDetailAdvanceOne : .planDetailAdvanceMany, advance))
        }
        if preview > 0 { parts.append(language.countText(.planDetailAhead, preview)) }
        return parts.joined(separator: language == .english ? " · " : separator)
    }

    private func addSelectionToToday(_ plan: OfficialPlan) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { addSelectionToToday(plan) }
            return
        }
        let descriptor = FetchDescriptor<UserActivePlan>(
            predicate: #Predicate { $0.ownerKey == ownerKey }
        )
        guard let record = (try? modelContext.fetch(descriptor))?.first(where: {
            $0.planId == plan.id
        }) else {
            BTToast.present(language.text(.planDetailStartFirst), tone: .warning) { toast = $0 }
            return
        }
        do {
            let results = try TodayTrainingScheduleService(context: modelContext)
                .addOfficialLessons(plan: plan, lessonIDs: selectedLessonIDs, activePlan: record)
            let added = results.filter {
                if case .added = $0 { return true }
                return false
            }.count
            showArrangeSheet = false
            BTToast.present(added == 0 ? language.text(.planDetailAlreadyScheduled) : language.text(.homeAddedLesson)) { toast = $0 }
        } catch let error as ProContentAccess.Failure {
            BTToast.present(language.text(error.messageKey), tone: .warning) { toast = $0 }
        } catch {
            BTToast.present(language.text(.planDetailAddFailed), tone: .error) { toast = $0 }
        }
    }

    // MARK: - Helpers

    private func seriesName(for targetLevel: String) -> String {
        switch targetLevel {
        case "L0→L1":  return language.text(.planDetailEntrySeries)
        case "L0→L2":  return language.text(.planDetailAimSeries)
        case "L1":     return language.text(.planDetailBasicSeries)
        case "L1→L2":  return language.text(.planDetailNextSeries)
        case "L1→L3":  return language.text(.planDetailPositionSeries)
        case "L2":     return language.text(.planDetailMidSeries)
        case "L2→L3":  return language.text(.planDetailMidNextSeries)
        case "L2→L4":  return language.text(.planDetailCombinedSeries)
        case "L3":     return language.text(.planDetailAdvancedSeries)
        case "L3→L4":  return language.text(.planDetailExpertSeries)
        default:       return language.text(.planDetailTrainingSeries)
        }
    }

    // MARK: - Data Loading

    private func loadPlan() async {
        // Keep the existing ScrollView alive when returning from drill details.
        isLoading = plan == nil
        defer { isLoading = false }

        plan = await PlanContentService.shared.loadPlanFromBundle(id: planId)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-v57.missingPlanDrill"), let loaded = plan {
            do {
                plan = try unavailableDrillFixture(loaded)
            } catch {
                BTToast.present("无法准备失效动作测试：\(error.localizedDescription)", tone: .error) { toast = $0 }
                return
            }
        }
        #endif
        profile.load(from: nil)
        if let plan { installV54FixtureIfNeeded(plan) }

        let descriptor = FetchDescriptor<UserActivePlan>(
            predicate: #Predicate { $0.ownerKey == ownerKey }
        )
        let records: [UserActivePlan]
        do {
            records = try modelContext.fetch(descriptor)
        } catch {
            BTToast.present(language.text(.planDetailProgressFailed), tone: .error) { toast = $0 }
            return
        }
        if let active = PlanProgressService.currentOfficialPlan(in: records) {
            hasActivePlan = true
            isCurrentPlanActive = active.planId == planId
        } else {
            hasActivePlan = false
            isCurrentPlanActive = false
        }
        if let own = records.first(where: { $0.planId == planId }) {
            activeCurrentWeek = own.currentWeek
            activeLessonID = own.currentLessonId
            planRecordStatus = own.status
        } else {
            activeCurrentWeek = nil
            activeLessonID = nil
            planRecordStatus = nil
        }

        guard let plan else { return }

        await computeSeriesIssue(for: plan)

        let drillService = DrillContentService.shared
        let allDrillIds = Set(plan.stages.flatMap { stage in
            stage.lessons.flatMap { lesson in
                lesson.phases.flatMap { phase in
                    phase.drills.map(\.drillId)
                }
            }
        })
        var names: [String: String] = [:]
        var loadedDrills: [String: DrillContent] = [:]

        for id in allDrillIds {
            if let drill = await drillService.loadDrillFromBundle(id: id) {
                names[id] = drill.nameZh
                loadedDrills[id] = drill
            }
        }

        drillNames = names
        drillContents = loadedDrills

        // 默认全展开：周章节与多球形明细一次性可见，收起交给用户手动操作。
        let sessionDescriptor = FetchDescriptor<TrainingSession>(
            predicate: #Predicate { $0.ownerKey == ownerKey }
        )
        do {
            completedLessonIDs = Set(try modelContext.fetch(sessionDescriptor).compactMap {
                $0.planId == planId ? $0.lessonId : nil
            })
        } catch {
            BTToast.present(language.text(.planDetailReadFailed), tone: .error) { toast = $0 }
            return
        }

        guard !didInitializeExpansion else { return }
        didInitializeExpansion = true
        for stage in plan.stages {
            expandedWeeks.insert(stage.order)
            for lesson in stage.lessons {
                for phase in lesson.phases {
                    for ref in phase.drills {
                        expandedDrillKeys.insert(
                            "\(stage.id)-\(lesson.id)-\(phase.type)-\(ref.id)"
                        )
                    }
                }
            }
        }
    }

    private func computeSeriesIssue(for plan: OfficialPlan) async {
        guard let index = await PlanContentService.shared.loadPlanIndex() else {
            seriesIssueNumber = 1
            seriesIssueTotal = 1
            return
        }
        let sameLevel = index.plans.filter { $0.targetLevel == plan.targetLevel }
        seriesIssueTotal = max(sameLevel.count, 1)
        if let pos = sameLevel.firstIndex(where: { $0.id == plan.id }) {
            seriesIssueNumber = pos + 1
        } else {
            seriesIssueNumber = 1
        }
    }

    /// Launch-argument-only plan-state fixture for the v54 screenshot/accessibility matrix.
    #if DEBUG
    /// An in-memory missing reference; never modifies bundled plan/drill assets.
    private func unavailableDrillFixture(_ source: OfficialPlan) throws -> OfficialPlan {
        func replaceReference(_ value: Any) -> Any {
            if var object = value as? [String: Any] {
                if object["drillId"] as? String == "drill_c012" {
                    object["drillId"] = "v57-missing-drill"
                }
                return object.mapValues(replaceReference)
            }
            if let array = value as? [Any] { return array.map(replaceReference) }
            return value
        }
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(source))
        let data = try JSONSerialization.data(withJSONObject: replaceReference(object))
        return try JSONDecoder().decode(OfficialPlan.self, from: data)
    }
    #endif

    private func installV54FixtureIfNeeded(_ plan: OfficialPlan) {
        guard !didInstallV54Fixture else { return }
        didInstallV54Fixture = true
        let args = ProcessInfo.processInfo.arguments
        guard let state = args.first(where: { $0.hasPrefix("-v54.planState=") })?
            .replacingOccurrences(of: "-v54.planState=", with: ""),
              state != "start" else { return }

        if state == "other" {
            let other = UserActivePlan(planId: "plan_accuracy", ownerKey: ownerKey)
            other.currentLessonId = PlanContentService.decodePlanFromBundle(id: other.planId)?.lessons.first?.id
            modelContext.insert(other)
            let own = UserActivePlan(planId: plan.id, ownerKey: ownerKey)
            own.status = "paused"
            own.currentLessonId = plan.lessons.first?.id
            modelContext.insert(own)
        } else {
            let own = UserActivePlan(planId: plan.id, ownerKey: ownerKey)
            if state == "completed" {
                own.status = "completed"
                own.currentLessonId = nil
                own.completedAt = .now
            } else {
                own.currentLessonId = plan.lessons.dropFirst(2).first?.id ?? plan.lessons.first?.id
            }
            modelContext.insert(own)

            let completed = state == "completed"
                ? Array(plan.lessons)
                : [plan.lessons.first, plan.lessons.dropFirst(3).first].compactMap { $0 }
            for lesson in completed {
                let session = TrainingSession(ownerKey: ownerKey)
                session.planId = plan.id
                session.lessonId = lesson.id
                modelContext.insert(session)
            }
        }
        try? modelContext.saveTrainingChanges()
    }

    // MARK: - Activate Plan

    private func activatePlan() {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { activatePlan() }
            return
        }
        guard let plan else { return }
        let target: UserActivePlan
        do {
            target = try PlanProgressService.activateOfficialPlan(
                plan, ownerKey: ownerKey, context: modelContext
            )
        } catch let error as ProContentAccess.Failure {
            BTToast.present(language.text(error.messageKey), tone: .warning) { toast = $0 }
            return
        } catch {
            BTToast.present(language.text(.planDetailSwitchFailed), tone: .error) { toast = $0 }
            return
        }

        withAnimation(BTMotion.springPanel) {
            isCurrentPlanActive = true
            hasActivePlan = true
            activeLessonID = target.currentLessonId
            planRecordStatus = target.status
        }
    }
}

// MARK: - Gold Rule

struct BTGoldRule: View {
    var width: CGFloat = 32
    var height: CGFloat = 1

    var body: some View {
        Rectangle()
            .fill(Color.btBrandSignature.opacity(0.6))
            .frame(width: width, height: height)
            .accessibilityHidden(true)
    }
}

// MARK: - Arc Separator (台球母题：母球 + 弧线)

struct BTArcSeparator: View {
    var width: CGFloat = 80
    var height: CGFloat = 16
    var opacity: Double = 0.4

    var body: some View {
        Canvas { ctx, size in
            let arcStart = CGPoint(x: size.width * 0.18, y: size.height * 0.85)
            let arcEnd = CGPoint(x: size.width * 0.82, y: size.height * 0.30)
            let control = CGPoint(x: size.width * 0.42, y: size.height * 0.10)

            var arc = Path()
            arc.move(to: arcStart)
            arc.addQuadCurve(to: arcEnd, control: control)

            ctx.stroke(
                arc,
                with: .color(.btBrandSignature.opacity(opacity)),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
            )

            let dotRadius: CGFloat = 2.5
            let dotRect = CGRect(
                x: arcEnd.x - dotRadius,
                y: arcEnd.y - dotRadius,
                width: dotRadius * 2,
                height: dotRadius * 2
            )
            ctx.fill(Path(ellipseIn: dotRect), with: .color(.btBrandSignature.opacity(opacity)))
        }
        .frame(width: width, height: height)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}

// MARK: - Previews

#Preview("Beginner") {
    NavigationStack {
        PlanDetailView(planId: "plan_beginner")
    }
    .modelContainer(ModelContainerFactory.makeInMemoryContainer())
}

#Preview("Premium - Dark") {
    NavigationStack {
        PlanDetailView(planId: "plan_advanced")
    }
    .modelContainer(ModelContainerFactory.makeInMemoryContainer())
    .preferredColorScheme(.dark)
}
