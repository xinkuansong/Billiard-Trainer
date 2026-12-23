import SwiftUI

/// Only current, actionable entry failures reach the settings form. Old damaged
/// history is handled in the repository and never becomes this page state.
enum PracticeRecoveryIssue: Equatable {
    case cannotContinue
    case readFailed

    var messageKey: CueLanguage.Key {
        switch self {
        case .cannotContinue: .practiceCannotContinue
        case .readFailed: .practiceReadFailed
        }
    }
    var permitsNewPractice: Bool { self != .readFailed }
}

/// Shared native form content. The host owns retries and starting/cancelling.
struct PracticeRecoverySection: View {
    @Environment(\.cueLanguage) private var language
    let issue: PracticeRecoveryIssue?
    let onRetry: (() -> Void)?
    var onNewPractice: (() -> Void)? = nil
    var body: some View {
        if let issue {
            Section {
                BTTrainingSettingsNote(language.text(onNewPractice == nil ? issue.messageKey : .practiceRetryOrReset))
                    .accessibilityIdentifier("training.recoveryIssue")
                if let onNewPractice {
                    Button(language.text(.practiceSetUpAgain), action: onNewPractice)
                        .accessibilityIdentifier("training.newRecovery")
                }
                if issue == .readFailed, let onRetry {
                    Button(language.text(.accountRetry), action: onRetry)
                        .accessibilityIdentifier("training.retryRecovery")
                }
            }
        }
    }
}
