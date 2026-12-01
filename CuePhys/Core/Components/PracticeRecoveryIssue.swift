import SwiftUI

/// Only current, actionable entry failures reach the settings form. Old damaged
/// history is handled in the repository and never becomes this page state.
enum PracticeRecoveryIssue: Equatable {
    case cannotContinue
    case readFailed

    var message: String {
        switch self {
        case .cannotContinue: "本次练习无法继续，可开始新练习。"
        case .readFailed: "未能读取练习，请重试。"
        }
    }
    var permitsNewPractice: Bool { self != .readFailed }
}

/// Shared native form content. The host owns retries and starting/cancelling.
struct PracticeRecoverySection: View {
    let issue: PracticeRecoveryIssue?
    let onRetry: (() -> Void)?
    var onNewPractice: (() -> Void)? = nil
    var body: some View {
        if let issue {
            Section {
                BTTrainingSettingsNote(onNewPractice == nil ? issue.message : "暂时无法继续上次练习，请重试或重新设置。")
                    .accessibilityIdentifier("training.recoveryIssue")
                if let onNewPractice {
                    Button("重新设置", action: onNewPractice)
                        .accessibilityIdentifier("training.newRecovery")
                }
                if issue == .readFailed, let onRetry {
                    Button("重试", action: onRetry)
                        .accessibilityIdentifier("training.retryRecovery")
                }
            }
        }
    }
}
