import SwiftUI

/// Single-session angle training detail. Mirrors the structure of
/// `TrainingDetailView` (drill-based) so the two kinds of "training records"
/// feel consistent when opened from `HistoryCalendarView`:
///
///   • header: training name + date
///   • stat grid: totals (题数 / 平均误差 / 最佳 / 正确率)
///   • per-question list (actual / user / error)
///
/// Everything is computed from the `CognitiveSessionItem` value type — the
/// view has no external side-effects and no SwiftData dependencies.
///
/// v29 W6：载体从 `AngleTrainingSession` 内存投影换成 `kind="cognitive"` 的真会话，
/// 标题用会话名快照（契约 §6.5），时长用会话真字段。
struct AngleSessionDetailView: View {
    let session: CognitiveSessionItem

    @Environment(\.cueLanguage) private var language
    private var recordTitle: String {
        language.practiceRecordTitle(session.displayNameZh, kind: .cognitive, quiz: session.quizType)
    }
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ProAccessGate(requiresPremium: !HistoryAccessController.isAccessible(date: session.startDate, isPremium: false)) {
            authorizedContent
        }
    }

    private var authorizedContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                header
                if session.results.contains(where: { $0.trainingMetadata != nil }) {
                    scoredSummary
                } else {
                    statsGrid
                }
                questionsSection
            }
            .padding(Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .background(.btBG)
        .navigationTitle(recordTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: AngleQuizType(rawValue: session.quizType).iconSystemName)
                    .font(.btTitle2)
                    .foregroundStyle(.btPrimary)
                    .frame(width: 36, height: 36)
                    .background(Color.btPrimary.opacity(colorScheme == .dark ? 0.15 : 0.12))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(recordTitle)
                        .font(.btSettingsHeading)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.btText)
                    Text(headerSubtitle)
                        .font(.btSettingsDetail)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.btTextSecondary)
                }
            }
        }
    }

    private var headerSubtitle: String {
        let day: String
        if language == .english {
            day = session.startDate.formatted(.dateTime.year().month(.abbreviated).day().locale(language.historyLocale))
        } else {
            let dateFmt = DateFormatter()
            dateFmt.locale = language == .simplified ? Locale(identifier: "zh_CN") : language.historyLocale
            dateFmt.dateFormat = "yyyy年M月d日"
            day = dateFmt.string(from: session.startDate)
        }
        let timeFmt = DateFormatter()
        timeFmt.locale = language == .simplified ? Locale(identifier: "zh_CN") : language.historyLocale
        timeFmt.dateFormat = "HH:mm"
        let start = timeFmt.string(from: session.startDate)
        let end   = timeFmt.string(from: session.endDate)
        let range = start == end ? start : "\(start)-\(end)"
        let duration = language.historyNumber(.historyMinutes, session.durationMinutes)
        return "\(day) · \(range) · \(duration)"
    }

    // MARK: - Stats grid

    private var unit: String { session.quizType.hasPrefix("aimPoint") ? "mm" : "°" }

    // Keep the live summary's first-answer rules and precision, even on mixed legacy records.
    private var scoredSummary: some View {
        let samples = session.firstResults.map { result in
            let metadata = result.trainingMetadata
            return SceneTrainingSample(
                angle: metadata?.angle ?? result.actualAngle,
                error: result.measurementError,
                signedError: metadata?.unit == "mm"
                    ? (metadata?.score?.straight == true ? nil : metadata?.score?.millimetres)
                    : result.userAngle - result.actualAngle,
                assisted: !(metadata?.independent ?? false)
            )
        }
        let metrics = SceneTrainingMetrics(samples: samples, unit: unit)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.md) { scoredCards(metrics) }
            VStack(spacing: Spacing.md) { scoredCards(metrics) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("training.summary")
    }

    @ViewBuilder
    private func scoredCards(_ metrics: SceneTrainingMetrics) -> some View {
        statCard(icon: "number", iconColor: .btPrimary,
                 label: language.text(.historyQuestionsShort), value: String(metrics.samples.count))
        statCard(icon: "checkmark.circle.fill", iconColor: .btPrimary,
                 label: language.text(.historyCorrectRate), value: metrics.rate)
        statCard(icon: "arrow.left.arrow.right", iconColor: .btDataSecondary,
                 label: language.text(.historyMeanShort), value: metrics.mean)
    }

    private var statsGrid: some View {
        VStack(spacing: Spacing.lg) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.lg) { countAndAverage }
                VStack(spacing: Spacing.lg) { countAndAverage }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.lg) { bestAndRate }
                VStack(spacing: Spacing.lg) { bestAndRate }
            }
        }
    }

    @ViewBuilder private var countAndAverage: some View {
        statCard(icon: "number", iconColor: .btPrimary,
                 label: language.text(.historyTotalQuestions), value: String(session.questionCount))
        statCard(icon: "arrow.left.arrow.right", iconColor: .btDataSecondary,
                 label: language.text(.historyMeanError), value: String(format: "%.1f%@", session.averageError, unit))
    }

    @ViewBuilder private var bestAndRate: some View {
        statCard(icon: "trophy.fill", iconColor: .btPrimary,
                 label: language.text(.historySmallestError), value: String(format: "%.1f%@", session.bestError, unit))
        statCard(icon: "checkmark.circle.fill", iconColor: .btPrimary,
                 label: language.text(.historyCorrectRate), value: String(format: "%.0f%%", session.accurateRate * 100))
    }

    private func statCard(icon: String, iconColor: Color, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: icon)
                    .font(.btSettingsAction)
                    .foregroundStyle(iconColor)
                Text(label)
                    .font(.btSettingsDetail)
                    .foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(value)
                .font(.btSettingsGroup)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.btText)
        }
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.lg)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(color: colorScheme == .dark ? .clear : Color.black.opacity(0.02),
                radius: 4, x: 0, y: 1)
    }

    // MARK: - Questions

    private var questionsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    questionsTitle
                    Spacer()
                    resultCount
                }
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    questionsTitle
                    resultCount
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            LazyVStack(alignment: .leading, spacing: Spacing.sm) {
                ForEach(Array(questionsSortedByTime.enumerated()), id: \.element.id) { idx, result in
                    questionRow(index: idx + 1, result: result)
                }
            }
        }
        .padding(Spacing.lg)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(color: colorScheme == .dark ? .clear : Color.black.opacity(0.02),
                radius: 4, x: 0, y: 1)
    }

    private var questionsSortedByTime: [AngleTestResult] {
        session.results.sorted { $0.date < $1.date }
    }

    private var questionsTitle: some View {
        Text(language.text(.historyAnswersTitle)).font(.btSettingsHeading).foregroundStyle(.btPrimary)
    }

    // All stored answers are listed, including repeats. The summary above counts first answers.
    private var resultCount: some View {
        let count = session.results.count
        return Text(language.historyNumber(count == 1 ? .historyQuestionOne : .historyQuestionMany, count))
            .font(.btSettingsDetail)
            .foregroundStyle(.btTextSecondary)
    }

    private func questionRow(index: Int, result: AngleTestResult) -> some View {
        let metadata = result.trainingMetadata
        let label = pocketLabel(for: result) + " · " + assistanceLabel(metadata)
        let ordinal = Text("#\(index)").font(.btSettingsDetail).fontWeight(.medium)
            .foregroundStyle(.btTextTertiary)
        let context = Text(label).font(.btSettingsDetail).foregroundStyle(.btTextTertiary)
        let error = measurement(result.measurementError, unit: result.measurementUnit,
                                threshold: result.measurementThreshold)
        let answer = answerValues(result, metadata: metadata)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.md) {
                ordinal.fixedSize()
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.md) { answer }
                    context
                }.fixedSize()
                Spacer(minLength: 0)
                error.fixedSize()
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ordinal
                context
                answer
                error
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func answerValues(_ result: AngleTestResult, metadata: SceneTrainingMetadata?) -> some View {
        if result.measurementUnit == "mm" {
            Text(language.text(metadata?.score?.historyLabel ?? .historyLegacyMM))
                .font(.btSettingsValue)
        } else {
            valueLabel(language.text(.historyActualAngle), value: String(format: "%.0f°", result.actualAngle))
            valueLabel(language.text(.historyYourAngle), value: String(format: "%.0f°", result.userAngle))
        }
    }

    @ViewBuilder
    private func measurement(_ error: Double?, unit: String, threshold: Double) -> some View {
        if let error {
            Text(String(format: "%.1f%@", error, unit)).font(.btSettingsDetail)
                .foregroundStyle(error <= threshold ? Color.btSuccess : .btDestructive)
        } else {
            Text(language.text(.historyMissedThreshold)).font(.btSettingsDetail).foregroundStyle(.btDestructive)
        }
    }

    private func valueLabel(_ label: String, value: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Text(label)
                .font(.btSettingsDetail)
                .foregroundStyle(.btTextTertiary)
            Text(value)
                .font(.btSettingsDetail)
                .fontWeight(.medium)
                .foregroundStyle(.btText)
                .fixedSize()
        }
    }

    private func assistanceLabel(_ metadata: SceneTrainingMetadata?) -> String {
        guard let metadata else { return language.text(.historyAidUnknown) }
        guard metadata.firstAttempt else { return language.text(.historyPracticeAgain) }
        return language.text(metadata.independent ? .historyIndependent : .historyAssisted)
    }

    private func errorBadge(_ error: Double) -> some View {
        let color: Color = {
            if error <= 3 { return .btSuccess }
            if error <= 10 { return .btWarning }
            return .btDestructive
        }()
        return Text(String(format: "±%.1f°", error))
            .font(.btCaption)
            .fontWeight(.semibold)
            .foregroundStyle(color)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, 2)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }

    private func pocketLabel(for result: AngleTestResult) -> String {
        switch result.pocketType {
        case "corner": return language.text(.historyCornerPocket)
        case "side":   return language.text(.historySidePocket)
        case "geometric": return language.text(.historyGeometry)
        default:       return result.pocketType
        }
    }
}

private extension SceneAimScore {
    // Mirror SceneAimScore.label without using its display string as an identifier.
    var historyLabel: CueLanguage.Key {
        switch status {
        case .backwards: return .historyAimBackwards
        case .wrongSide: return .historyAimWrongSide
        case .missesTarget: return .historyAimMiss
        case .valid:
            guard let mm = millimetres else { return .historyAimMiss }
            if abs(mm) < 0.05 { return .historyAimAligned }
            if straight { return mm > 0 ? .historyAimLeft : .historyAimRight }
            return mm > 0 ? .historyAimThin : .historyAimThick
        }
    }
}

#Preview("Light") {
    NavigationStack {
        AngleSessionDetailView(session: CognitiveSessionItem.preview)
    }
}

#Preview("Dark") {
    NavigationStack {
        AngleSessionDetailView(session: CognitiveSessionItem.preview)
    }
    .preferredColorScheme(.dark)
}

private extension CognitiveSessionItem {
    static var preview: CognitiveSessionItem {
        let now = Date()
        let results: [AngleTestResult] = (0..<8).map { i in
            let r = AngleTestResult(
                actualAngle: Double.random(in: 10...80),
                userAngle: Double.random(in: 10...80),
                pocketType: i % 2 == 0 ? "corner" : "side",
                quizType: "scene2D"
            )
            r.date = now.addingTimeInterval(-Double(8 - i) * 60)
            return r
        }
        return CognitiveSessionItem(
            id: UUID(),
            displayNameZh: "角度练习 · 2D",
            quizType: "scene2D",
            startDate: results.first?.date ?? now,
            endDate: results.last?.date ?? now,
            durationMinutes: 8,
            results: results
        )
    }
}
