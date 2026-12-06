import SwiftUI

/// List cards contain values only. Full models and replay payloads are loaded by
/// the destination after the user opens a record.
struct HistorySummaryRow: View {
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
        if manual { return row.origin.sourceTitle ?? "补记训练" }
        let names = row.drills.sorted { $0.orderIndex < $1.orderIndex }.map(\.title).filter { !$0.isEmpty }
        guard let first = names.first else { return "训练记录" }
        return names.count == 1 ? first : "\(first) 等 \(names.count) 项"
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

    private var formal: some View {
        HStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(spacing: Spacing.sm) {
                    Circle().fill(locked ? Color.btTextTertiary : Color.btPrimary).frame(width: 10, height: 10)
                    Text(formalTitle).font(.btHeadline).foregroundStyle(locked ? .btTextTertiary : .btText).lineLimit(1)
                }
                HStack(spacing: Spacing.lg) {
                    if let categoryLabel { Text(categoryLabel) }
                    if manual { Text("补记") }
                    else { Text("\(row.drills.count) 项目"); Text("\(row.drills.reduce(0) { $0 + $1.sets }) 组") }
                    Text("\(row.durationMinutes) 分钟")
                    if !manual {
                        Text(timeRange(row.sourceDate,
                            Calendar.current.date(byAdding: .minute, value: row.durationMinutes, to: row.sourceDate) ?? row.sourceDate,
                            alwaysRange: true))
                    }
                }.font(.btFootnote14).foregroundStyle(.btTextSecondary)
            }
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
