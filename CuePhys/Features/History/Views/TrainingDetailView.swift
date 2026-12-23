import SwiftUI
import SwiftData

struct TrainingSourceBreadcrumbModel: Equatable {
    let text: String
    let isNavigable: Bool

    static func make(
        sourceKind: String?,
        title: String?,
        subtitle: String?,
        sourceExists: Bool,
        language: CueLanguage = .simplified
    ) -> Self? {
        guard let sourceKind, let title, !title.isEmpty else { return nil }
        let prefix: String
        switch sourceKind {
        case TodayScheduleSourceKind.officialLesson: prefix = language.text(.historyOfficial)
        case TodayScheduleSourceKind.template: prefix = language.text(.historyTemplates)
        case TodayScheduleSourceKind.libraryDrill: prefix = language.text(.drills)
        default: prefix = language.text(.historySource)
        }
        let middle = subtitle.flatMap { $0.isEmpty ? nil : $0 }
        return .init(
            text: ([prefix] + [middle, title].compactMap { $0 }).joined(separator: " › "),
            isNavigable: sourceExists
        )
    }
}

/// Frozen record identity is independent of today's title, dose and entitlement state.
struct TrainingSourceIdentity: Equatable {
    var ownerKey: String
    var sessionID: UUID
    var kind: String?
    var parentID: String?
    var sourceID: String?
    var lessonID: String?
}

/// One successful Bundle fact for the current detail. Mutable templates are always queried live.
@MainActor
final class TrainingSourceExistenceResolver {
    private struct Fact {
        let source: TrainingSourceIdentity
        let resource: BundledContentResource
        let exists: Bool
    }
    private var fact: Fact?
    private let makeContentReadContext: @MainActor () -> BundleContentReadContext
#if DEBUG
    var bypassMemoForTesting = false
#endif

    init(makeContentReadContext: @escaping @MainActor () -> BundleContentReadContext = { BundleContentReadContext() }) {
        self.makeContentReadContext = makeContentReadContext
    }

    func exists(_ source: TrainingSourceIdentity, templateExists: (UUID) -> Bool) -> Bool {
        if source.kind == TodayScheduleSourceKind.template {
            fact = nil
            guard let raw = source.sourceID, let id = UUID(uuidString: raw) else { return false }
            return templateExists(id)
        }
        let content = makeContentReadContext()
        let resource: BundledContentResource
        switch source.kind {
        case TodayScheduleSourceKind.officialLesson:
            guard let id = source.parentID, (source.lessonID ?? source.sourceID) != nil,
                  let found = content.planResource(id) else { fact = nil; return false }
            resource = found
        case TodayScheduleSourceKind.libraryDrill:
            guard let id = source.sourceID, let found = content.drillResource(id) else {
                fact = nil; return false
            }
            resource = found
        default:
            fact = nil; return false
        }
#if DEBUG
        if bypassMemoForTesting { fact = nil }
#endif
        if let fact, fact.source == source, fact.resource == resource { return fact.exists }
        fact = nil
        let exists: Bool
        if source.kind == TodayScheduleSourceKind.officialLesson {
            guard let plan = content.decodePlan(resource) else { return false }
            exists = plan.lessons.contains { $0.id == (source.lessonID ?? source.sourceID) }
        } else {
            guard content.decodeDrill(resource) != nil else { return false }
            exists = true
        }
        fact = Fact(source: source, resource: resource, exists: exists)
        return exists
    }
}

struct TrainingDetailView: View {
    @Environment(\.cueLanguage) private var language
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    let sessionId: UUID
    let ownerKey: String

    init(sessionId: UUID, ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.sessionId = sessionId
        self.ownerKey = ownerKey
    }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.presentationMode) private var presentationMode

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppRouter.self) private var router
    @State private var session: TrainingSession?
    @State private var sourceResolver = TrainingSourceExistenceResolver()
    @State private var showOverflowMenu = false
    @State private var categoryMapping: [String: String] = [:]
    @State private var showDeleteConfirm = false
    @State private var showShareSheet = false
    @State private var showNoteEditor = false
    @State private var showDataEditor = false
    @State private var editingNote = ""
    @State private var actionError: String?
    @State private var savingAction = false
    /// 编辑保存后自增，强制重建正文让派生数字（成功率 / 进球 / 组）跟着刷新。
    @State private var revision = 0

    var body: some View {
        ProAccessGate(requiresPremium: session.map { !HistoryAccessController.isAccessible($0, isPremium: false) } ?? false) {
            authorizedContent
        }
    }

    private var authorizedContent: some View {
        Group {
            if let session {
                if session.isManualTraining {
                    List {
                        Section(language.text(.historyManual)) {
                            Text(session.sourceTitleSnapshot ?? language.text(.historyRecord))
                            // Format before creating Text so the sheet's system locale cannot
                            // override the language selected inside the app.
                            Text(verbatim: session.reportingDate.formatted(.dateTime.year().month().day().locale(language.historyLocale)))
                                .accessibilityIdentifier("trainingDetail.reportingDate")
                            Text(language.historyNumber(.historyMinutes, session.totalDurationMinutes))
                            Text(["chinese8": language.text(.historyChineseEight), "nineBall": language.text(.historyNineBall), "snooker": language.text(.historySnooker)][session.ballType] ?? session.ballType)
                        }
                        if !session.note.isEmpty { Section(language.text(.trainingNotes)) { Text(session.note) } }
                        Section {
                            NavigationLink(language.text(.historyEditManual)) {
                                // The detail sheet uses a principal item, leaving UIKit without a parent title.
                                ManualTrainingView(ownerKey: ownerKey, existing: session)
                                    .cueBackFromUntitledTab(language)
                            }
                            Button(language.text(.historyDeleteRecord), role: .destructive) { showDeleteConfirm = true }
                        }
                    }.font(.btBody).tint(.btPrimary)
                } else {
                    contentView(session).id(revision)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color.btBG.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.btFootnote14.weight(.medium))
                        .foregroundStyle(.btText)
                        .frame(width: 32, height: 32)
                        .background(Color.btBGTertiary.opacity(0.3))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(language.text(.tutorialClose))
                .accessibilityIdentifier("trainingDetail.close")
            }
            ToolbarItem(placement: .principal) {
                Text(displayTitle)
                    .accessibilityIdentifier("trainingDetail.title")
                    .font(.btHeadline)
                    .foregroundStyle(.btPrimary)
            }
        }
        .task {
            loadSession()
            let drills = await DrillContentService.shared.loadFallbackDrills()
            categoryMapping = Dictionary(uniqueKeysWithValues: drills.map { ($0.id, $0.category) })
        }
        .confirmationDialog(
            language.text(.historyDeleteQuestion),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(language.text(.historyDelete), role: .destructive) { deleteSession() }
            Button(language.text(.historyCancel), role: .cancel) {}
        } message: {
            Text(language.text(session?.isManualTraining == true ? .historyDeleteManualWarning : .historyDeleteWarning))
        }
        .sheet(isPresented: $showShareSheet) {
            if let session {
                TrainingShareView(session: shareSummary(session))
            }
        }
        .sheet(isPresented: $showNoteEditor) {
            noteEditorSheet
        }
        .sheet(isPresented: $showDataEditor) {
            if let session {
                TrainingDataEditorView(session: session, onSave: saveTrainingData)
            }
        }
        .alert(language.text(.historyActionFailed), isPresented: Binding(
            get: { actionError != nil },
            set: { if !$0 { actionError = nil } }
        )) {
            Button(language.text(.acknowledge), role: .cancel) {}
        } message: {
            if let actionError {
                Text(actionError)
            }
        }
    }

    // MARK: - Note Editor (reuses TrainingNoteView)

    private var noteEditorSheet: some View {
        NavigationStack {
            TrainingNoteView(
                note: $editingNote,
                onSkip: { showNoteEditor = false },
                onComplete: { saveNote() },
                skipTitle: language.text(.historyCancel)
            )
            .navigationTitle(language.text(.historyEditNotes))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var displayTitle: String {
        guard let session else { return language.text(.historyDetail) }
        if session.isManualTraining { return language.text(.historyManual) }
        return language.historyCategory(primaryCategory(for: session))
    }

    private func contentView(_ session: TrainingSession) -> some View {
        let scores = CueScoreText(language: language, includesNonBallScores: includesNonBallScores(session))
        return VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    sourceBreadcrumb(session)

                    statsRow(session, score: scores)

                    VStack(spacing: Spacing.md) {
                        ForEach(
                            session.historyEntriesInTrainingOrder,
                            id: \.id
                        ) { entry in
                            drillCard(entry, scores: scores)
                        }
                    }

                    if let sessionNote = TrainingItemNote.visible(session.note) {
                        noteSection(sessionNote)
                    }
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.bottom, 100)
            }
            .background(Color.btBG)

            bottomBar(session).btTrainingPillObstacle()
        }
    }

    // MARK: - Stats Row (horizontal scroll)
    // F-HI-10：去掉与 toolbar principal 重复的正文大标题。

    private func includesNonBallScores(_ session: TrainingSession) -> Bool {
        session.drillEntries.contains { entry in
            entry.sets.contains { CueScoreText.isNonBall($0.unitLabel) }
        }
    }

    private func statsRow(_ session: TrainingSession, score: CueScoreText) -> some View {
        let totals = scoreTotals(session)
        let percent = TrainingSuccessRate.percent(made: totals.made, target: totals.target) ?? 0
        let made = statItem(value: "\(totals.made)", label: score.metric)
        let sets = statItem(value: "\(totalSets(session))", label: language.text(.historySets))
        let rate = statItem(value: "\(percent)%", label: language.text(.historySuccessRate))
        let minutes = statItem(value: "\(session.totalDurationMinutes)", label: language.text(.historyMinuteUnit))
        let time = statItem(value: timeRange(session), label: language.text(.historyTimeRange))
        let date = statItem(value: dateLabel(session.date), label: language.text(.historyDate))

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xxl) {
                made; sets; rate; minutes; time; date
            }
            Grid(alignment: .leading, horizontalSpacing: Spacing.xl, verticalSpacing: Spacing.md) {
                GridRow { made; sets; rate }
                GridRow { time; date; minutes }
            }
            Grid(alignment: .leading, horizontalSpacing: Spacing.lg, verticalSpacing: Spacing.md) {
                GridRow { made; sets }
                GridRow { rate; minutes }
                GridRow { time; date }
            }
            VStack(alignment: .leading, spacing: Spacing.md) {
                made; sets; rate; minutes; time; date
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.xs)
    }

    private func statItem(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.btTitle)
                .foregroundStyle(.btText)
            Text(label)
                .font(.btCaption)
                .foregroundStyle(.btTextSecondary)
        }
    }

    // MARK: - Frozen training source

    @ViewBuilder
    private func sourceBreadcrumb(_ session: TrainingSession) -> some View {
        let exists = sourceStillExists(session)
        if let model = TrainingSourceBreadcrumbModel.make(
            sourceKind: session.sourceKind,
            title: CueRecordText.sourceTitle(session, language: language),
            subtitle: CueRecordText.sourceSubtitle(session, language: language),
            sourceExists: exists,
            language: language
        ) {
            Button {
                navigateToSource(session)
            } label: {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: sourceIcon(session.sourceKind))
                        .foregroundStyle(.btPrimary)
                    Text(model.text)
                        .font(.btSubheadline)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: Spacing.sm)
                    if model.isNavigable {
                        Image(systemName: "chevron.right")
                            .font(.btCaption.weight(.semibold))
                            .foregroundStyle(.btTextTertiary)
                    }
                }
                .padding(Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
            }
            .buttonStyle(.plain)
            .disabled(!model.isNavigable)
            .accessibilityIdentifier("trainingDetail.sourceBreadcrumb")
            .accessibilityLabel(language.text(model.isNavigable ? .historyOpenSource : .historyMissingSource)
                .replacingOccurrences(of: "{source}", with: model.text))
        }
    }

    private func sourceIcon(_ kind: String?) -> String {
        switch kind {
        case TodayScheduleSourceKind.officialLesson: return "book.closed"
        case TodayScheduleSourceKind.template: return "list.bullet.clipboard"
        case TodayScheduleSourceKind.libraryDrill: return "circle.grid.cross"
        default: return "link"
        }
    }

    private func sourceStillExists(_ session: TrainingSession) -> Bool {
        let source = TrainingSourceIdentity(ownerKey: ownerKey, sessionID: session.id,
            kind: session.sourceKind, parentID: session.sourceParentId,
            sourceID: session.sourceId, lessonID: session.lessonId)
        return sourceResolver.exists(source) { id in
            let descriptor = FetchDescriptor<CustomPlan>(predicate: #Predicate {
                $0.ownerKey == ownerKey && $0.id == id
            })
            return ((try? modelContext.fetchCount(descriptor)) ?? 0) > 0
        }
    }

    private func navigateToSource(_ session: TrainingSession) {
        guard sourceStillExists(session) else { return }
        // History presents this detail in a sheet. Changing the underlying tab
        // does not dismiss it; release the detail before exposing the source.
        dismiss()
        switch session.sourceKind {
        case TodayScheduleSourceKind.officialLesson:
            guard let planID = session.sourceParentId else { return }
            router.selectedTab = .training
            router.trainingPath = NavigationPath()
            router.trainingPath.append(TrainingRoute.planDetail(planId: planID))
        case TodayScheduleSourceKind.template:
            guard let rawID = session.sourceId, let id = UUID(uuidString: rawID) else { return }
            router.selectedTab = .training
            router.trainingPath = NavigationPath()
            router.trainingPath.append(TrainingRoute.customPlanEdit(planId: id))
        case TodayScheduleSourceKind.libraryDrill:
            guard let id = session.sourceId else { return }
            router.selectedTab = .drillLibrary
            router.drillLibraryPath = NavigationPath()
            router.drillLibraryPath.append(id)
        default:
            return
        }
    }

    // MARK: - Drill Card

    private func drillCard(_ entry: DrillEntry, scores: CueScoreText) -> some View {
        let made = entry.sets.reduce(0) { $0 + $1.madeBalls }
        let target = entry.sets.reduce(0) { $0 + $1.targetBalls }
        let rate = target > 0 ? Double(made) / Double(target) : 0
        let name = Text(entry.recordedName(in: language))
            .fixedSize(horizontal: false, vertical: true)
            .font(.btHeadline)
            .foregroundStyle(.btText)
        let result = HStack(spacing: Spacing.md) {
            Text(verbatim: scores.recordedScore(made: made, target: target, units: entry.sets.map(\.unitLabel)))
                .font(.btSubheadline)
                .foregroundStyle(.btText)
            Text("\(TrainingSuccessRate.percent(made: made, target: target) ?? 0)%")
                .font(.btSubheadlineMedium)
                .foregroundStyle(drillRateColor(rate))
        }
        return VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.md) {
                BTDrillListThumbnail(drillId: entry.drillId)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.sm) {
                        name
                        Spacer(minLength: 0)
                        result
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        name
                        result.fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            VStack(spacing: Spacing.md) {
                ForEach(entry.sets.sorted(by: { $0.setNumber < $1.setNumber }), id: \.id) { drillSet in
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        setRow(drillSet, scores: scores)
                        if let name = CueRecordText.layout(drillSet.formationName, drillID: entry.drillId,
                                                           token: drillSet.formationToken, language: language), !name.isEmpty {
                            Text(name)
                                .font(.btCaption)
                                .foregroundStyle(.btTextSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("history.detail.formation.\(drillSet.setNumber)")
                        }
                    }
                }
            }
            .padding(.leading, 52)

            if let itemNote = TrainingItemNote.visible(entry.note) {
                itemNoteRow(itemNote)
                    .padding(.leading, 52)
            }

            Rectangle()
                .fill(Color.btSeparator)
                .frame(height: 0.5)

            let hasNonBall = entry.sets.contains { CueScoreText.isNonBall($0.unitLabel) }
            Text(CueScoreText(language: language, includesNonBallScores: hasNonBall).total(made))
                .font(.btCaption)
                .foregroundStyle(.btTextSecondary)
        }
        .padding(Spacing.lg)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    private func setRow(_ drillSet: DrillSet, scores: CueScoreText) -> some View {
        HStack {
            Text(language.historyNumber(.historySetNumber, drillSet.setNumber))
                .font(.btSubheadline)
                .foregroundStyle(.btTextSecondary)

            Text(verbatim: scores.recordedScore(made: drillSet.madeBalls, target: drillSet.targetBalls,
                                                units: [drillSet.unitLabel]))
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btText)
                .padding(.leading, Spacing.lg)

            // DrillSet stores the score, but no per-set confirmation state.
            Spacer()
        }
    }

    private func itemNoteRow(_ note: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(language.text(.historyItemNote))
                .font(.btCaption)
                .foregroundStyle(.btTextSecondary)
            Text(note)
                .font(.btSubheadline)
                .foregroundStyle(.btText)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(language.text(.historyItemNoteLabel).replacingOccurrences(of: "{note}", with: note))
    }

    // MARK: - Note Section

    private func noteSection(_ note: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(language.text(.trainingNotes))
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btText)

            Text(note)
                .font(.btSubheadline)
                .foregroundStyle(.btText)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.lg)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    // MARK: - Bottom Bar

    private func bottomBar(_ session: TrainingSession) -> some View {
        HStack(spacing: Spacing.md) {
            Button {
                showDataEditor = true
            } label: {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "pencil")
                    Text(language.text(.historyEditData))
                }
            }
            .buttonStyle(BTButtonStyle.primary)
            .accessibilityIdentifier("trainingDetail.editData")
            .frame(maxWidth: .infinity)

            BTOverflowMenu(items: [
                BTMenuItem(icon: "square.and.arrow.up", iconColor: .btPrimary, label: language.text(.historyShareImage)) {
                    showShareSheet = true
                },
                BTMenuItem(icon: "pencil", iconColor: .btPrimary, label: language.text(.historyEditNotes)) {
                    editingNote = session.note
                    showNoteEditor = true
                },
                BTMenuItem(icon: "trash", iconColor: .btDestructive, label: language.text(.historyDelete), isDestructive: true) {
                    showDeleteConfirm = true
                },
            ])
            .accessibilityLabel(language.text(.moreOptions))
            .frame(width: 44, height: 44)
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
            .overlay(
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .stroke(Color.btPrimary, lineWidth: 1)
            )
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .background(
            Color.btBGSecondary
                .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.08), radius: 8, x: 0, y: -4)
                .ignoresSafeArea()
        )
    }

    // MARK: - Helpers

    private func loadSession() {
        let target = sessionId
        let descriptor = FetchDescriptor<TrainingSession>(
            predicate: #Predicate { $0.ownerKey == ownerKey && $0.id == target }
        )
        session = try? modelContext.fetch(descriptor).first
        if let session, session.sourceKind == TodayScheduleSourceKind.officialLesson
            || session.sourceKind == TodayScheduleSourceKind.libraryDrill {
            _ = sourceStillExists(session)
        }
    }

    /// Builds the share-card payload from the persisted record, so the card shows
    /// what was actually stored rather than re-deriving it from drill ids.
    private func shareSummary(_ session: TrainingSession) -> TrainingSessionSummary {
        TrainingSessionSummary(
            date: session.date,
            planName: displayTitle,
            durationMinutes: session.totalDurationMinutes,
            completedDrills: session.drillEntries.count,
            totalSets: totalSets(session),
            overallSuccessRate: overallRate(session),
            drills: session.historyEntriesInTrainingOrder.map { entry in
                let orderedSets = entry.sets.sorted { $0.setNumber < $1.setNumber }
                return .init(
                    name: entry.recordedName(in: language),
                    setsCount: entry.sets.count,
                    madeBalls: entry.sets.reduce(0) { $0 + $1.madeBalls },
                    targetBalls: entry.sets.reduce(0) { $0 + $1.targetBalls },
                    drillId: entry.drillId,
                    sets: orderedSets.map {
                        .init(id: $0.setNumber, madeBalls: $0.madeBalls, targetBalls: $0.targetBalls,
                              unitLabel: $0.unitLabel)
                    }
                )
            },
            note: session.note,
            includesNonBallScores: includesNonBallScores(session)
        )
    }

    private func saveNote() {
        guard !savingAction, let session else { return }
        savingAction = true
        let text = editingNote
        Task { @MainActor in
            defer { savingAction = false }
            do {
                try await TrainingUtilityStore.saveNote(context: modelContext, session: session,
                    entryID: nil, text: text, isPremium: subscriptionManager.isPremium)
                showNoteEditor = false
            } catch is CancellationError { }
            catch {
                PracticeRecoveryDiagnostics.record(error, stage: "history.noteSave")
                actionError = language.text(.historyNotesFailed)
            }
        }
    }

    /// 「编辑数据」保存：只写这条记录自身的成绩面，快照字段不动（契约 §6.5）。
    /// 返回 nil 表示成功；失败时回滚并把原因交回编辑器展示，不吞错。
    private func saveTrainingData(_ draft: TrainingDataDraft) async -> String? {
        guard let session else { return language.text(.historyRecordMissing) }
        do {
            try await TrainingUtilityStore.saveScores(context: modelContext, session: session,
                draft: draft, isPremium: subscriptionManager.isPremium)
            revision += 1
            return nil
        } catch is TrainingUtilityStore.ScoresChanged {
            return language.text(.historyScoresChanged)
        } catch {
            PracticeRecoveryDiagnostics.record(error, stage: "history.editScore")
            return language.text(.historyScoreFailed)
        }
    }

    private func deleteSession() {
        guard !savingAction, let target = session else { return }
        savingAction = true
        Task { @MainActor in
            defer { savingAction = false }
            do {
                try await LocalTrainingSessionRepository(context: modelContext).delete(target)
                session = nil; dismiss()
            } catch is CancellationError { }
            catch {
                PracticeRecoveryDiagnostics.record(error, stage: "history.delete")
                actionError = language.text(.historyDeleteFailed)
            }
        }
    }

    private func primaryCategory(for session: TrainingSession) -> DrillCategory {
        var counts: [String: Int] = [:]
        for entry in session.drillEntries {
            let cat = categoryMapping[entry.drillId] ?? "combined"
            counts[cat, default: 0] += 1
        }
        let topCat = DrillCategory.dominantCategory(in: counts)
        return DrillCategory(rawValue: topCat) ?? .combined
    }

    private func scoreTotals(_ session: TrainingSession) -> (made: Int, target: Int) {
        session.drillEntries.lazy.flatMap(\.sets).reduce(into: (made: 0, target: 0)) {
            $0.made += $1.madeBalls
            $0.target += $1.targetBalls
        }
    }

    private func totalSets(_ session: TrainingSession) -> Int {
        session.drillEntries.reduce(0) { $0 + $1.sets.count }
    }

    private func timeRange(_ session: TrainingSession) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "HH:mm"
        let start = fmt.string(from: session.date)
        let end = fmt.string(from: Calendar.current.date(
            byAdding: .minute, value: session.totalDurationMinutes, to: session.date
        ) ?? session.date)
        return "\(start)–\(end)"
    }

    private func dateLabel(_ date: Date) -> String {
        if language != .simplified {
            return date.formatted(.dateTime.month(.abbreviated).day().locale(language.historyLocale))
        }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "M月d日"
        return fmt.string(from: date)
    }

    private func overallRate(_ session: TrainingSession) -> Double {
        let (totalMade, totalTarget) = scoreTotals(session)
        guard totalTarget > 0 else { return 0 }
        return Double(totalMade) / Double(totalTarget)
    }

    private func drillRateColor(_ rate: Double) -> Color {
        if rate >= 0.7 { return .btPrimary }
        return colorScheme == .dark ? .btTextSecondary : .btWarning
    }
}

#Preview {
    NavigationStack {
        TrainingDetailView(sessionId: UUID())
    }
    .modelContainer(for: TrainingSession.self, inMemory: true)
    .environment(AppRouter())
}
