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
        // Older read summaries retain the former view label until rebuilt.
        let legacySuffix = " · 混合视图"
        guard row.title.hasSuffix(legacySuffix) else { return row.title }
        return String(row.title.dropLast(legacySuffix.count)) + " · 2D+3D"
    }

    private var formalTitle: String {
        if manual { return row.origin.sourceTitle ?? language.text(.historyManual) }
        let names = row.drills.sorted { $0.orderIndex < $1.orderIndex }.map(\.title).filter { !$0.isEmpty }
        guard let first = names.first else { return language.text(.historyRecord) }
        guard names.count > 1 else { return first }
        return language.historyNumber(.historyManyDrills, names.count)
            .replacingOccurrences(of: "{name}", with: first)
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
                    Text(formalTitle).font(.btHeadline).foregroundStyle(locked ? .btTextTertiary : .btText)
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

    private var cognitive: some View {
        HStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(spacing: Spacing.sm) {
                    Circle().fill(Color.btDataSecondary).frame(width: 10, height: 10)
                    Text(practiceTitle).font(.btHeadline).foregroundStyle(.btText)
                }
                HStack(spacing: Spacing.lg) {
                    Text("\(row.measurement?.firstAnswerCount ?? 0) 题")
                    Text(row.measurement?.averageError.map {
                        String(format: "平均 %.1f%@", $0, row.measurement?.unit ?? "°")
                    } ?? "平均 —")
                    Text(String(format: "正确率 %.0f%%", (row.measurement?.accurateRate ?? 0) * 100))
                    Text(timeRange(date, end))
                }.font(.btFootnote14).foregroundStyle(.btTextSecondary)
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
                    Text(row.title).font(.btSubheadlineMedium).foregroundStyle(.btTextSecondary)
                }
                HStack(spacing: Spacing.lg) {
                    Text("工具使用"); Text("\(row.durationMinutes) 分钟"); Text(timeRange(date, date))
                }.font(.btFootnote14).foregroundStyle(.btTextTertiary)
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
                Text(row.simulation?.detail ?? "").font(.btFootnote).foregroundStyle(.btTextSecondary)
                if let minutes = row.simulation?.activeMinutes {
                    Text("时长 \(minutes) 分钟").font(.btFootnote).foregroundStyle(.btTextSecondary)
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
