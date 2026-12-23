import SwiftUI

extension CueLanguage {
    func historyNumber(_ key: Key, _ count: Int) -> String {
        text(key).replacingOccurrences(of: "{count}", with: String(count))
    }

    var historyLocale: Locale {
        Locale(identifier: rawValue + (Locale.current.region.map { "-" + $0.identifier } ?? ""))
    }

    func historyCategory(_ category: DrillCategory) -> String {
        switch category {
        case .fundamentals: text(.historyBasics)
        case .accuracy: text(.historyAccuracy)
        case .cueAction: text(.historyCueAction)
        case .separation: text(.historySeparation)
        case .positioning: text(.historyPositioning)
        case .forceControl: text(.historyForceControl)
        case .specialShots: text(.historySpecial)
        case .combined: text(.historyCombined)
        }
    }

    // The calendar read model exposes the canonical short label, not a localized title.
    // Do not use it to look up a past drill, infer the owner or rebuild a snapshot.
    func historyShortCategory(_ label: String) -> String {
        guard self != .simplified, let category = DrillCategory.allCases.first(where: { $0.shortNameZh == label })
        else { return label }
        return category == .fundamentals ? text(.historyBasicsShort) : historyCategory(category)
    }
}

extension CueLanguage {
    func angleQuiz(_ value: String) -> (Key, String) {
        switch AngleQuizType(rawValue: value) {
        case .geometric: (.historyCognitivePrediction, "")
        case .table2D: (.historyTableAngle, "")
        case .aimPoint: (.historyGhostBall, "")
        case .scene2D: (.sceneAngle, " · 2D")
        case .scene3D: (.sceneAngle, " · 3D")
        case .aimPoint2D: (.sceneAimPoint, " · 2D")
        case .aimPoint3D: (.sceneAimPoint, " · 3D")
        case .unknown: (.statsAnglePractice, "")
        }
    }

    // Localize only a generated project title belonging to this kind of record.
    // Neither a note nor an unknown quiz can be identified by matching text alone.
    func practiceRecordTitle(_ original: String, kind: TrainingReadKind?, quiz: String? = nil) -> String {
        let project: TrainingProject
        switch kind {
        case .simulatedAccuracy: project = .accuracy
        case .separationPractice: project = .separation
        case .twoBallPractice: project = .twoBall
        case .threeBallPractice: project = .threeBall
        case .kBallPractice: project = .kBall
        case .kickPractice: project = .kick
        case .bankPractice: project = .bank
        case .defensePractice: project = .defense
        case .massePractice: project = .masse
        case .jumpPractice: project = .jump
        case .cognitive:
            guard let quiz else { return original }
            let type = AngleQuizType(rawValue: quiz)
            switch type {
            case .scene2D, .scene3D: project = .angle
            case .aimPoint2D, .aimPoint3D: project = .aimPoint
            case .geometric, .table2D, .aimPoint:
                guard self != .simplified, original == type.displayNameZh else { return original }
                let (key, suffix) = angleQuiz(quiz)
                return text(key) + suffix
            case .unknown: return original
            }
        case .drill, .tool, nil: return original
        }
        let title = project.title
        guard original.hasPrefix(title) else { return original }
        let suffix = String(original.dropFirst(title.count))
        guard ["", " · 2D", " · 3D", " · 2D+3D", " · 混合视图"].contains(suffix) else { return original }
        return (self == .simplified ? title : project.displayTitle(language: self))
            + (suffix == " · 混合视图" ? " · 2D+3D" : suffix)
    }
}

extension TrainingRecordSummary {
    func displayedToolTitle(language: CueLanguage) -> String {
        guard TrainingReadKind(rawValue: kind) == .tool else { return title }
        if usesToolTitleFallback == true { return language.text(.historyToolUse) }
        guard origin.sourceKind == ToolUsageEntry.sourceKind, let id = origin.sourceID,
              let entry = ToolUsageEntry(rawValue: id), entry.displayNameZh == title else { return title }
        return entry.title(in: language)
    }
}

extension TrainingSimulationSummary {
    func displayedDetail(kind: String, language: CueLanguage) -> String {
        #if DEBUG
        guard language != .simplified, let facts = facts?.validated(against: detail, kind: kind) else { return detail }
        let keys: [CueLanguage.Key] = [
            .historyMadeValue, .historyScored, .historyFirstShotMean, .historyNotScored,
            .historyFirstAnswerMean, .practiceMatchPath, .historySkipped, .practicePlayPosition,
            .historyValid, .historyLegacyDifficulty, .historySafetyMean, .historySuccessful,
            .historyPlayedCount, .historyQuestionOne, .historyQuestionMany, .historyRateValue
        ]
        guard language.presentationLanguage(requiring: keys) == language else { return detail }
        func played(_ n: Int) -> String {
            let label: CueLanguage.Key = n == 1 ? .historyQuestionOne : .historyQuestionMany
            return language.historyNumber(language == .english ? label : .historyPlayedCount, n)
        }
        func average(_ key: CueLanguage.Key, _ score: Double?) -> String {
            language.text(key).replacingOccurrences(of: "{score}", with: score.map { String(format: "%.1f", $0) } ?? "—")
        }
        func rate(_ count: Int, _ wins: Int) -> String {
            language.text(.historyRateValue).replacingOccurrences(
                of: "{rate}", with: SceneTrainingMetrics.percentage(wins, of: count))
        }
        var fields: [String]
        switch facts {
        case .accuracy(let count, let made):
            fields = [played(count), language.historyNumber(.historyMadeValue, made)]
        case .separation(let count, let scored, let mean):
            fields = [played(count), mean == nil ? language.text(.historyNotScored) : average(.historyFirstShotMean, mean)]
            if scored != count { fields.append(language.historyNumber(.historyScored, scored)) }
        case .trajectory(let count, let skipped, let mean):
            fields = [language.text(.practiceMatchPath), played(count), average(.historyFirstAnswerMean, mean),
                      language.historyNumber(.historySkipped, skipped)]
        case .comfort(let scored, let mean):
            fields = [language.text(.practicePlayPosition), language.historyNumber(.historyScored, scored),
                      average(.historyFirstAnswerMean, mean)]
        case .difficulty(let count, let valid, let mean):
            let value = mean.map { String(format: "%.3f", $0) } ?? "—"
            fields = [language.text(.practicePlayPosition),
                      language.historyNumber(.historyValid, valid).replacingOccurrences(of: "{total}", with: String(count)),
                      language.text(.historyLegacyDifficulty).replacingOccurrences(of: "{value}", with: value)]
        case .threeBall(let count, let mean):
            fields = [played(count), average(.historyFirstAnswerMean, mean)]
        case .defense(let count, let mean):
            fields = [played(count), average(.historySafetyMean, mean)]
        case .rate(let count, let wins):
            fields = [played(count), rate(count, wins)]
        case .spatial(let count, let wins):
            fields = [played(count), language.historyNumber(.historySuccessful, wins), rate(count, wins)]
        }
        return fields.joined(separator: " · ")
        #else
        return detail
        #endif
    }
}

/// List cards contain values only. Full models and replay payloads are loaded by
/// the destination after the user opens a record.
struct HistorySummaryRow: View {
    @Environment(\.cueLanguage) private var language
    let row: TrainingRecordSummary
    let categoryLabel: String?
    let isPremium: Bool
    let openTraining: () -> Void
    let openCognitive: () -> Void
    let showSubscription: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var date: Date { row.historyDayDate.resolved(timeZone: .current) }
    private var end: Date { row.historySortDate.resolved(timeZone: .current) }
    private var manual: Bool { row.origin.sourceKind == "manualTraining" }
    private var requiresPro: Bool { !HistoryAccessController.isAccessible(date: date, isPremium: false) }
    private var locked: Bool { requiresPro && !isPremium }
    private var scene: Bool { ["scene2D", "scene3D", "aimPoint2D", "aimPoint3D"].contains(row.measurement?.quizType ?? "") }
    private var practiceTitle: String {
        language.practiceRecordTitle(row.title, kind: TrainingReadKind(rawValue: row.kind),
                                     quiz: row.measurement?.quizType)
    }

    private var formalTitle: Text {
        if manual { return Text(row.origin.sourceTitle ?? language.text(.historyManual)) }
        let names = row.drills.sorted { $0.orderIndex < $1.orderIndex }.map {
            CueRecordText.display($0.title, id: $0.drillID, language: language)
        }.filter { !$0.isEmpty }
        guard let first = names.first else { return Text(language.text(.historyRecord)) }
        guard names.count > 1 else { return Text(first) }
        let format = language.historyNumber(.historyManyDrills, names.count)
        let title = format.replacingOccurrences(of: "{name}", with: first)
        guard language == .english, let gap = format.firstIndex(of: " ") else { return Text(title) }
        // Only bind the generated count phrase. The drill name still wraps at its own spaces.
        let suffix = format[format.index(after: gap)...].replacingOccurrences(of: " ", with: "\u{00A0}")
        let display = String(format[...gap]).replacingOccurrences(of: "{name}", with: first) + suffix
        return Text(display).accessibilityLabel(title)
    }

    @ViewBuilder var body: some View {
        switch TrainingReadKind(rawValue: row.kind) {
        case .drill:
            Button { if locked { showSubscription() } else { openTraining() } } label: { formal }
                .buttonStyle(BTPressableStyle.row).accessibilityIdentifier("history.drill")
        case .cognitive:
            if scene { cognitive.accessibilityIdentifier("history.cognitive." + (row.measurement?.quizType ?? "")) }
            else {
                Button { if locked { showSubscription() } else { openCognitive() } } label: { cognitive }
                    .buttonStyle(BTPressableStyle.row)
                    .accessibilityIdentifier("history.cognitive." + (row.measurement?.quizType ?? ""))
            }
        case .tool: tool.accessibilityIdentifier("history.tool")
        default: simulation
        }
    }

    private var formalMetadata: String {
        var fields: [String] = []
        if let categoryLabel { fields.append(language.historyShortCategory(categoryLabel)) }
        if manual {
            fields.append(language.text(.historyManualTag))
        } else {
            fields.append(language.drillCount(row.drills.count))
            fields.append(language.sets(row.drills.reduce(0) { $0 + $1.sets }))
        }
        fields.append(language.historyNumber(.historyMinutes, row.durationMinutes))
        if !manual {
            fields.append(timeRange(row.sourceDate,
                Calendar.current.date(byAdding: .minute, value: row.durationMinutes, to: row.sourceDate) ?? row.sourceDate,
                alwaysRange: true))
        }
        return fields.joined(separator: " · ")
    }

    private var formal: some View {
        HStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(spacing: Spacing.sm) {
                    Circle().fill(locked ? Color.btTextTertiary : Color.btPrimary).frame(width: 10, height: 10)
                    formalTitle.font(.btHeadline).foregroundStyle(locked ? .btTextTertiary : .btText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(formalMetadata)
                    .font(.btFootnote14)
                    .foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            Spacer()
            if requiresPro { BTProBadge(isUnlocked: isPremium) }
            Image(systemName: BTIcon.chevronRight).font(.btCaption).foregroundStyle(.btTextTertiary)
        }
        .padding(Spacing.lg).background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.04), radius: 8, x: 0, y: 2)
        .opacity(locked ? 0.7 : 1)
    }

    private var cognitiveFields: [String] {
        let measurement = row.measurement
        let count = measurement?.firstAnswerCount ?? 0
        let countKey: CueLanguage.Key = count == 1 ? .historyQuestionOne : .historyQuestionMany
        let average = measurement?.averageError
        #if DEBUG
        let display = language.presentationLanguage(requiring: [countKey, .historyCorrectPercent,
            average == nil ? .historyAverageUnavailable : .historyAverageError])
        #else
        let display = language
        #endif
        let error = average.map {
            display.text(.historyAverageError)
                .replacingOccurrences(of: "{value}", with: String(format: "%.1f", $0))
                .replacingOccurrences(of: "{unit}", with: measurement?.unit ?? "°")
        } ?? display.text(.historyAverageUnavailable)
        let percent = String(format: "%.0f", (measurement?.accurateRate ?? 0) * 100)
        return [display.historyNumber(countKey, count), error,
                display.text(.historyCorrectPercent).replacingOccurrences(of: "{value}", with: percent),
                timeRange(date, end)]
    }

    private func metrics(_ fields: [String]) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.lg) {
                ForEach(fields.indices, id: \.self) { Text(verbatim: fields[$0]) }
            }.fixedSize()
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(fields.indices, id: \.self) { Text(verbatim: fields[$0]) }
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .font(.btFootnote14)
    }

    private var cognitive: some View {
        HStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(spacing: Spacing.sm) {
                    Circle().fill(Color.btDataSecondary).frame(width: 10, height: 10)
                    Text(practiceTitle).font(.btHeadline).foregroundStyle(.btText)
                }
                metrics(cognitiveFields).foregroundStyle(.btTextSecondary)
            }
            Spacer()
            if requiresPro && !scene { BTProBadge(isUnlocked: isPremium) }
            if !scene { Image(systemName: BTIcon.chevronRight).font(.btCaption).foregroundStyle(.btTextTertiary) }
        }
        .padding(Spacing.lg).background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }

    private var tool: some View {
        HStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(spacing: Spacing.sm) {
                    Circle().fill(Color.btTextTertiary.opacity(0.5)).frame(width: 10, height: 10)
                    Text(row.displayedToolTitle(language: language))
                        .font(.btSubheadlineMedium).foregroundStyle(.btText)
                }
                metrics([language.text(.historyToolUse), language.historyNumber(.historyMinutes, row.durationMinutes),
                         timeRange(date, date)]).foregroundStyle(.btTextAnnotation)
            }
            Spacer()
        }
        .padding(Spacing.lg).background(Color.btBGSecondary.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    private var simulation: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: "scope").foregroundStyle(.btPrimary)
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(practiceTitle).font(.btHeadline)
                Text(row.simulation?.displayedDetail(kind: row.kind, language: language) ?? "")
                    .font(.btFootnote).foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let minutes = row.simulation?.activeMinutes {
                    Text(language.historyNumber(.historyActiveMinutes, minutes))
                        .font(.btFootnote).foregroundStyle(.btTextSecondary)
                }
            }
            Spacer()
        }
        .padding(Spacing.lg).background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.lg))
        .accessibilityElement(children: .combine).accessibilityIdentifier("history." + simulationIdentifier)
    }

    private var simulationIdentifier: String {
        switch TrainingReadKind(rawValue: row.kind) {
        case .simulatedAccuracy: "accuracy"
        case .separationPractice: "separation"
        case .twoBallPractice: "twoBall"
        case .threeBallPractice: "threeBall"
        case .kBallPractice: "kBall"
        case .kickPractice: "kick"
        case .bankPractice: "bank"
        case .defensePractice: "defense"
        default: row.kind
        }
    }

    private func timeRange(_ start: Date, _ end: Date, alwaysRange: Bool = false) -> String {
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "zh_CN"); formatter.dateFormat = "HH:mm"
        let a = formatter.string(from: start), b = formatter.string(from: end)
        return !alwaysRange && a == b ? a : "\(a)-\(b)"
    }
}
