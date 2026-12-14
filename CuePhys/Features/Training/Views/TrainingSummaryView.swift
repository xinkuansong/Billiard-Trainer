import SwiftUI

struct TrainingSummaryView: View {
    let elapsedSeconds: Int
    let drillCount: Int
    let totalSets: Int
    let totalBallsMade: Int
    let overallSuccessRate: Double
    let drillSummaries: [DrillSummary]
    let trainingNote: String
    var planText: CuePlanText? = nil
    /// Returns `true` when the session was persisted successfully.
    let onSave: () async -> Bool
    let onGenerateShareImage: () -> Void
    let onViewHistory: () -> Void

    @Environment(\.cueLanguage) private var language
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @State private var isSaving = false
    @State private var hasSaved = false
    @State private var showSavedToast = false
    @State private var isOpeningHistory = false
    @State private var animatedRate: Double = 0
    @State private var statsRevealed = false

    /// F-TS-11: honest duration copy for sub-minute sessions.
    private var durationDisplay: (value: String, unit: String) {
        if elapsedSeconds < 60 {
            return (language.text(.summaryUnderOne), language.text(.summaryMinute))
        }
        return ("\(elapsedSeconds / 60)", language.text(.summaryMinute))
    }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: Spacing.xxl) {
                        statsGrid
                        drillBreakdownSection
                        if TrainingItemNote.visible(trainingNote) != nil {
                            noteSection
                        }
                    }
                    .padding(.horizontal, Spacing.xl)
                    .padding(.top, Spacing.lg)
                    .padding(.bottom, Spacing.xxxl)
                }

                bottomActionBar
            }

            if showSavedToast {
                savedToast
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .padding(.top, Spacing.md)
            }
        }
        .background(Color.btBG.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                shareButton
            }
        }
        .onAppear {
            // F-TS-01: restrained ceremony — bar grows, numbers transition in.
            withAnimation(BTMotion.springPanel) {
                animatedRate = overallSuccessRate
                statsRevealed = true
            }
        }
    }

    // MARK: - Saved Toast (F-TS-02)

    private var savedToast: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: BTIcon.checkmarkCircle)
                .foregroundStyle(.btSuccess)
            Text(language.text(.summarySaved))
                .accessibilityIdentifier("trainingSummary.saved")
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btText)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.08), radius: 8, y: 2)
    }

    // MARK: - Stats Grid (2×2 + 1 full-width)

    private var statsGrid: some View {
        VStack(spacing: Spacing.md) {
            HStack(spacing: Spacing.md) {
                statCard(
                    label: language.text(.summaryDuration),
                    value: durationDisplay.value,
                    unit: durationDisplay.unit,
                    icon: "clock.fill",
                    iconColor: .btPrimary,
                    spokenValue: elapsedSeconds < 60 ? language.text(.summaryUnderOneMinute) : nil
                )
                statCard(label: language.text(.summaryDrills), value: "\(drillCount)", unit: language == .english ? nil : language.text(.summaryDrillUnit), icon: "checklist", iconColor: .btPrimary)
            }
            HStack(spacing: Spacing.md) {
                statCard(label: language.text(.summarySets), value: "\(totalSets)", unit: language == .english ? nil : language.text(.summarySetUnit), icon: "square.grid.3x3.fill", iconColor: .btPrimary)
                statCard(label: language.text(.summarySuccesses), value: "\(totalBallsMade)", unit: language == .english ? nil : language.text(.summarySuccessUnit), icon: "circle.inset.filled", iconColor: .btDataSecondary)
            }
            successRateCard
        }
    }

    private func statCard(label: String, value: String, unit: String?, icon: String,
                          iconColor: Color, spokenValue: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(label)
                    .font(.btFootnote)
                    .foregroundStyle(.btTextTertiary)
                Spacer()
                Image(systemName: icon)
                    .font(.btHeadline)
                    .foregroundStyle(iconColor)
            }

            Spacer(minLength: Spacing.lg)

            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Text(statsRevealed ? value : "—")
                    .font(.btStatNumber).fontWeight(.heavy)
                    .foregroundStyle(.btText)
                    .contentTransition(.numericText())
                if let unit {
                    Text(unit)
                        .font(.btFootnote).fontWeight(.semibold)
                        .foregroundStyle(.btTextSecondary)
                }
            }
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.03), radius: 6, x: 0, y: 2)
        .opacity(statsRevealed ? 1 : 0.85)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spokenValue ?? [value, unit].compactMap { $0 }.joined(separator: " "))
    }

    private var successRateCard: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(language.text(.summarySuccessRate))
                    .font(.btFootnote)
                    .foregroundStyle(.btTextSecondary)
                Spacer()
                Image(systemName: "chart.bar.fill")
                    .font(.btHeadline)
                    .foregroundStyle(.btPrimary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(Int(animatedRate * 100))")
                    .font(.btLargeTitle)
                    .foregroundStyle(.btText)
                    .contentTransition(.numericText())
                Text("%")
                    .font(.btCallout).fontWeight(.bold)
                    .foregroundStyle(.btTextSecondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.btBGTertiary)
                    Capsule()
                        .fill(Color.btPrimary)
                        .frame(width: geo.size.width * animatedRate)
                }
            }
            .frame(height: 10)
            .clipShape(Capsule())
        }
        .padding(Spacing.xl)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.03), radius: 6, x: 0, y: 2)
    }

    // MARK: - Drill Breakdown

    private var drillBreakdownSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.summaryDetails))
                .font(.btHeadline)
                .foregroundStyle(.btText)
                .padding(.horizontal, 2)

            ForEach(drillSummaries) { drill in
                drillCard(drill)
            }
        }
    }

    private func levelName(_ level: DrillLevel) -> String {
        switch level {
        case .L0: return language.text(.summaryLevel0)
        case .L1: return language.text(.summaryLevel1)
        case .L2: return language.text(.summaryLevel2)
        case .L3: return language.text(.summaryLevel3)
        case .L4: return language.text(.summaryLevel4)
        }
    }

    private func drillCard(_ drill: DrillSummary) -> some View {
        let name = planText?.drillName(id: drill.drillId, original: drill.nameZh, language: language) ?? drill.nameZh
        let title = Text(name)
            .font(.btSubheadlineMedium).fontWeight(.bold)
            .foregroundStyle(.btText)
        let itemNote = TrainingItemNote.visible(drill.note)
        return VStack(spacing: 0) {
            // Header row
            HStack(spacing: Spacing.md) {
                drillThumbnail(drillId: drill.drillId)
                VStack(alignment: .leading, spacing: 2) {
                    if let level = drill.level {
                        let badge = BTLevelBadge(level: level, displayNameOverride: levelName(level))
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: Spacing.sm) { title; badge }
                                .fixedSize(horizontal: true, vertical: false)
                            VStack(alignment: .leading, spacing: Spacing.xs) {
                                title.fixedSize(horizontal: false, vertical: true)
                                badge
                            }
                        }
                    } else {
                        title.fixedSize(horizontal: false, vertical: true)
                    }
                    Text("\(language.sets(drill.sets.count)) · \(drill.totalBallsMade)/\(drill.totalBallsPossible)")
                        .font(.btCaption)
                        .foregroundStyle(.btTextTertiary)
                }
                Spacer()
                Text("\(Int(drill.successRate * 100))%")
                    .font(.btHeadline).fontWeight(.bold)
                    .foregroundStyle(drillRateColor(drill.successRate))
                    .fixedSize()
            }
            .padding(Spacing.lg)

            // Separator + set rows
            Rectangle()
                .fill(Color.btSeparator.opacity(0.3))
                .frame(height: 1)
                .padding(.horizontal, Spacing.lg)

            VStack(spacing: 0) {
                ForEach(drill.sets) { set in
                    setRow(set)
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, itemNote == nil ? Spacing.lg : Spacing.sm)

            if let itemNote {
                itemNoteRow(itemNote)
                    .padding(.horizontal, Spacing.lg)
                    .padding(.bottom, Spacing.lg)
            }
        }
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: BTRadius.lg)
                .stroke(Color.btSeparator.opacity(colorScheme == .dark ? 0.3 : 0.15), lineWidth: 1)
        )
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.02), radius: 4, x: 0, y: 1)
    }

    private func drillThumbnail(drillId: String) -> some View {
        BTDrillListThumbnail(drillId: drillId)
    }

    private func itemNoteRow(_ note: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(language.text(.summaryItemNote))
                .font(.btCaption)
                .foregroundStyle(.btTextSecondary)
            Text(note)
                .font(.btFootnote14)
                .fontWeight(.medium)
                .foregroundStyle(.btText)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(language.text(.summaryItemNote))
        .accessibilityValue(note)
        .accessibilityIdentifier("trainingSummary.itemNote")
    }

    private func setRow(_ set: DrillSummary.SetResult) -> some View {
        HStack {
            Text(language.text(.summarySetNumber).replacingOccurrences(of: "{index}", with: String(set.id)))
                .font(.btFootnote14)
                .foregroundStyle(.btTextSecondary)
            Spacer()
            Text("\(set.madeBalls)/\(set.targetBalls)")
                .font(.btFootnote14)
                .foregroundStyle(.btText)
            Image(systemName: "checkmark.circle.fill")
                .font(.btCallout)
                .foregroundStyle(.btPrimary)
        }
        .padding(.vertical, Spacing.sm)
    }

    private var shareButton: some View {
        Button(action: handleShare) {
            Image(systemName: "square.and.arrow.up")
                .font(.btBody)
                .foregroundStyle(.btPrimary)
        }
        .accessibilityLabel(language.text(.summaryCreateImage))
        .accessibilityIdentifier("trainingSummary.shareToolbar")
        .disabled(actionsDisabled)
    }

    private func drillRateColor(_ rate: Double) -> Color {
        if rate >= 0.7 { return .btPrimary }
        return colorScheme == .dark ? .btTextSecondary : .btWarning
    }

    // MARK: - Training Note

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: "square.and.pencil")
                    .font(.btHeadline)
                    .foregroundStyle(.btPrimary)
                Text(language.text(.trainingNotes))
                    .font(.btCallout).fontWeight(.bold)
                    .foregroundStyle(.btText)
            }

            Text(TrainingItemNote.visible(trainingNote) ?? trainingNote)
                .accessibilityIdentifier("trainingSummary.note")
                .font(.btFootnote14).fontWeight(.medium)
                .foregroundStyle(.btTextSecondary)
                .lineSpacing(4)
        }
        .padding(Spacing.xxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: BTRadius.lg)
                .stroke(Color.btSeparator.opacity(colorScheme == .dark ? 0.3 : 0.15), lineWidth: 1)
        )
    }

    // MARK: - Bottom Action Bar

    private var actionsDisabled: Bool {
        isSaving || showSavedToast || isOpeningHistory
    }

    private var bottomActionBar: some View {
        VStack(spacing: Spacing.md) {
            Button(action: handleSave) {
                Text(saveButtonTitle)
            }
            .buttonStyle(BTButtonStyle.primary)
            .accessibilityIdentifier("trainingSummary.save")

            Button(action: handleShare) {
                Label(language.text(.summaryCreateImage), systemImage: "square.and.arrow.up")
            }
            .buttonStyle(BTButtonStyle.secondary)
            .accessibilityIdentifier("trainingSummary.share")

            Button(action: handleViewHistory) {
                Text(language.text(hasSaved ? .summaryViewHistory : .summarySaveAndViewHistory))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .font(.btFootnote)
                    .fontWeight(.bold)
                    .foregroundStyle(.btTextSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("trainingSummary.history")
        }
        .disabled(actionsDisabled)
        .padding(.horizontal, Spacing.xl)
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.xl)
        .background(
            Color.btBGSecondary
                .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 8, x: 0, y: -2)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - Save (F-TS-02) + Share (DR-079)

    private var saveButtonTitle: String {
        if isSaving { return language.text(.summarySaving) }
        if hasSaved { return language.text(.summaryDone) }
        return language.text(.summarySaveTraining)
    }

    /// All three actions use the same session write, including retries after failure.
    private func persistIfNeeded(then action: @escaping @MainActor () -> Void) {
        guard !actionsDisabled else { return }
        if hasSaved {
            action()
            return
        }
        isSaving = true
        Task { @MainActor in
            defer { isSaving = false }
            guard await onSave() else { return }
            hasSaved = true
            action()
        }
    }

    private func handleSave() {
        persistIfNeeded {
            withAnimation(BTMotion.springPanel) { showSavedToast = true }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 700_000_000)
                dismiss()
            }
        }
    }

    /// Generate share image and persist the session in the same gesture.
    private func handleShare() {
        persistIfNeeded {
            onGenerateShareImage()
        }
    }

    private func handleViewHistory() {
        persistIfNeeded {
            isOpeningHistory = true
            onViewHistory()
        }
    }
}

// MARK: - Previews

private let previewSummaries: [DrillSummary] = [
    DrillSummary(
        id: UUID(), drillId: "drill_c001", nameZh: "定点红球进袋", level: .L1,
        totalBallsMade: 31, totalBallsPossible: 40,
        sets: [
            .init(id: 1, madeBalls: 8, targetBalls: 10),
            .init(id: 2, madeBalls: 7, targetBalls: 10),
            .init(id: 3, madeBalls: 8, targetBalls: 10),
            .init(id: 4, madeBalls: 8, targetBalls: 10),
        ],
        note: "低杆容易扎杆，下一组改中杆"
    ),
    DrillSummary(
        id: UUID(), drillId: "drill_c002", nameZh: "斯诺克直线进袋", level: .L0,
        totalBallsMade: 28, totalBallsPossible: 30,
        sets: [
            .init(id: 1, madeBalls: 10, targetBalls: 10),
            .init(id: 2, madeBalls: 9, targetBalls: 10),
            .init(id: 3, madeBalls: 9, targetBalls: 10),
        ]
    ),
    DrillSummary(
        id: UUID(), drillId: "drill_c003", nameZh: "走位练习 A", level: .L2,
        totalBallsMade: 28, totalBallsPossible: 50,
        sets: [
            .init(id: 1, madeBalls: 6, targetBalls: 10),
            .init(id: 2, madeBalls: 5, targetBalls: 10),
            .init(id: 3, madeBalls: 6, targetBalls: 10),
            .init(id: 4, madeBalls: 5, targetBalls: 10),
            .init(id: 5, madeBalls: 6, targetBalls: 10),
        ]
    ),
]

#Preview("Light") {
    NavigationStack {
        TrainingSummaryView(
            elapsedSeconds: 2880,
            drillCount: 3,
            totalSets: 12,
            totalBallsMade: 87,
            overallSuccessRate: 0.72,
            drillSummaries: previewSummaries,
            trainingNote: "今天练习走位感觉明显进步，斯诺克直线进袋成功率很高，走位A还需要加强，下组尝试控制力道。",
            onSave: { true },
            onGenerateShareImage: {},
            onViewHistory: {}
        )
        .navigationTitle("训练总结")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Dark") {
    NavigationStack {
        TrainingSummaryView(
            elapsedSeconds: 2880,
            drillCount: 3,
            totalSets: 12,
            totalBallsMade: 87,
            overallSuccessRate: 0.72,
            drillSummaries: previewSummaries,
            trainingNote: "今天练习走位感觉明显进步，斯诺克直线进袋成功率很高，走位A还需要加强，下组尝试控制力道。",
            onSave: { true },
            onGenerateShareImage: {},
            onViewHistory: {}
        )
        .navigationTitle("训练总结")
        .navigationBarTitleDisplayMode(.inline)
    }
    .preferredColorScheme(.dark)
}

#Preview("No Note") {
    NavigationStack {
        TrainingSummaryView(
            elapsedSeconds: 45,
            drillCount: 2,
            totalSets: 6,
            totalBallsMade: 42,
            overallSuccessRate: 0.42,
            drillSummaries: [
                DrillSummary(
                    id: UUID(), drillId: "drill_c004", nameZh: "握杆稳定性训练", level: .L0,
                    totalBallsMade: 8, totalBallsPossible: 20,
                    sets: [
                        .init(id: 1, madeBalls: 4, targetBalls: 10),
                        .init(id: 2, madeBalls: 4, targetBalls: 10),
                    ]
                ),
                DrillSummary(
                    id: UUID(), drillId: "drill_c005", nameZh: "中杆定杆基础", level: .L0,
                    totalBallsMade: 5, totalBallsPossible: 20,
                    sets: [
                        .init(id: 1, madeBalls: 2, targetBalls: 10),
                        .init(id: 2, madeBalls: 3, targetBalls: 10),
                    ]
                ),
            ],
            trainingNote: "",
            onSave: { true },
            onGenerateShareImage: {},
            onViewHistory: {}
        )
        .navigationTitle("训练总结")
        .navigationBarTitleDisplayMode(.inline)
    }
}
