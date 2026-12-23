import SwiftUI

struct SnakePracticeView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var configuration = SnakePracticeConfiguration.load()
    @State private var started = false

    var body: some View {
        Group {
            if started { FreePlayView(snakeConfiguration: configuration) }
            else {
                SnakePracticeSettingsView(configuration: configuration, isRestart: false,
                    onStart: { configuration = $0; started = true }, onCancel: { dismiss() })
            }
        }
        .onAppear {
            if !started { SnakePracticeHistory.shared.recoverInterruptedAttempt() }
        }
    }
}

struct SnakePracticeSettingsView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.locale) private var locale
    @State var configuration: SnakePracticeConfiguration
    @ObservedObject private var history = SnakePracticeHistory.shared
    @StateObject private var resetNotice = BTRuleNoticeCenter()
    @State private var historyExpanded = true
    let isRestart: Bool
    let onStart: (SnakePracticeConfiguration) -> Void
    let onCancel: () -> Void

    var body: some View {
        List {
            Section(language.text(.snakeOrder)) {
                Picker(language.text(.snakeOrder), selection: $configuration.mode) {
                    ForEach(SnakePracticeConfiguration.Mode.allCases) { Text($0.snakeTitle(in: language)).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("snake.mode")
            }
            Section(language.text(.practiceInstructions)) {
                BTTrainingSettingsNote(configuration.mode.snakeInstructions(in: language))
            }
            Section(language.text(.multiTargetCount)) {
                Picker(language.text(.snakeQuantity), selection: $configuration.count) {
                    ForEach(SnakePracticeConfiguration.counts, id: \.self) { count in
                        Text(language.text(.multiBallCount).replacingOccurrences(of: "{count}", with: String(count)))
                            .tag(count).accessibilityIdentifier("snake.count.\(count)")
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("snake.count")
            }
            Section {
                DisclosureGroup(language.text(.snakeRecent), isExpanded: $historyExpanded) {
                    if history.records.isEmpty {
                        Text(language.text(.snakeEmpty)).foregroundStyle(.secondary)
                    } else {
                        ForEach(history.records.prefix(10)) { record in
                            recordRow(record)
                        }
                    }
                }.accessibilityIdentifier("snake.recentPractice")
            }
            BTTrainingSettingsResetSection {
                configuration = .init()
                resetNotice.show(language.text(.practiceDefaultsRestored), tone: .success, priority: .mode)
            }
        }
        .overlay {
            if let message = resetNotice.message { BTToastBanner(message: message) }
        }
        .navigationTitle(language.text(.templateSettings))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                ViewThatFits(in: .horizontal) {
                    Text(language.text(.templateSettings)).fixedSize()
                    Text(language.text(.training))
                }
                .font(.btHeadline).foregroundStyle(.btPrimary)
                .accessibilityLabel(language.text(.templateSettings))
                .accessibilityAddTraits(.isHeader)
            }
            ToolbarItem(placement: .topBarLeading) {
                Button(language.text(isRestart ? .layoutCancel : .back), action: onCancel)
                    .accessibilityIdentifier("snake.settingsCancel")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(language.text(isRestart ? .snakeStartNew : .practiceStart)) {
                    var next = configuration
                    next.regenerate()
                    onStart(next)
                }
                    .fontWeight(.semibold).accessibilityIdentifier("snake.start")
            }
        }
        .onDisappear { resetNotice.clear() }
    }

    private func recordRow(_ record: SnakePracticeRecord) -> some View {
        let title = language.text(.snakeAttempt)
            .replacingOccurrences(of: "{count}", with: String(record.count))
            .replacingOccurrences(of: "{mode}", with: record.mode.snakeTitle(in: language))
        let result = language.text(record.succeeded ? .contactWon : .snakeFailed)
        let progress = Text("\(result) · \(record.completed)/\(record.count)")
            .foregroundStyle(record.succeeded ? Color.btSuccess : Color.btTextSecondary)
        let date = Text(record.date, format: .dateTime.month().day().hour().minute())
            .environment(\.locale, language == .simplified ? locale : language.historyLocale)
        let reason = language.snakeReason(record.reason)
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                    Spacer(minLength: Spacing.sm)
                    progress
                }
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(title)
                    progress
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    date
                    if !reason.isEmpty { Text("· \(reason)") }
                }
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    date
                    if !reason.isEmpty { Text(reason) }
                }
            }
            .font(.footnote).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("snake.record.\(record.id.uuidString)")
    }
}

private extension SnakePracticeConfiguration.Mode {
    func snakeTitle(in language: CueLanguage) -> String {
        switch self {
        case .alongLine: language.text(.snakeLeftToRight)
        case .rightToLeft: language.text(.snakeRightToLeft)
        case .numbered: language.text(.snakeByNumber)
        }
    }

    func snakeInstructions(in language: CueLanguage) -> String {
        switch self {
        case .alongLine: language.text(.snakeLeftInstructions)
        case .rightToLeft: language.text(.snakeRightInstructions)
        case .numbered: language.text(.snakeNumberInstructions)
        }
    }
}

extension CueLanguage {
    // Local history stores the original reason. Only known, complete messages are display keys.
    func snakeReason(_ reason: String) -> String {
        switch reason {
        case "本杆未完成": text(.multiIncomplete)
        case "母球落袋": text(.multiScratch)
        case "碰到非目标球": text(.snakeOtherBall)
        case "未碰到指定球": text(.snakeNoContact)
        case "目标球未进": text(.multiMiss)
        case "已清台": text(.multiCleared)
        case "提前结束": text(.snakeEndedEarly)
        case "更换设置": text(.snakeChanged)
        case "重新开始": text(.layoutRestart)
        default: reason
        }
    }

    func snakeSetupMessage(_ message: String) -> String {
        switch message {
        case "请先把母球摆上桌": text(.snakePlaceCue)
        case "从下方球库摆球，点选目标球与袋口": text(.snakeSetup)
        default: multiMessage(message)
        }
    }
}

#Preview("Light") { NavigationStack { SnakePracticeView() }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { SnakePracticeView() }.preferredColorScheme(.dark) }
