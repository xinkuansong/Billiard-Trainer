import SwiftUI

/// 「练」分区答题成绩落库失败时的可见错误态（问题集合 v29 W1）。
/// 4 个答题页原先用 `try?` 吞掉保存错误 —— 用户无从得知这题没进历史。
/// 现在失败时把成绩留在 ViewModel 的 `unsavedResults` 里并置错误文案，
/// 由本横幅展示 + 提供重试入口。
enum AngleResultSaveFailure {

    static func message(_ error: Error) -> String {
        PracticeRecoveryDiagnostics.record(error, stage: "angle.resultSave")
        return "成绩未能保存。本题答案已保留，请重试。"
    }
}

struct AngleSaveErrorBanner: View {
    @Environment(\.cueLanguage) private var language
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .top, spacing: Spacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
                Text(language.angleSaveMessage(message))
                    .accessibilityIdentifier("angleRecovery.message")
                    .font(.footnote)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            HStack {
                Spacer()
                Button(action: retry) {
                    Text(language.text(.accountRetry))
                        .font(.system(.footnote, design: .rounded, weight: .semibold))
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.black.opacity(0.18)))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("angleRecovery.retry")
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(.white)
        .padding(Spacing.md)
        .background {
            // Keep white copy legible over both the light quiz and the dark scene.
            Color.btDestructive
                .overlay(Color.black.opacity(0.20))
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(language.text(.angleRecoveryBanner))
    }
}

private struct AngleSaveErrorBannerModifier: ViewModifier {
    let message: String?
    let retry: () -> Void

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let message {
                AngleSaveErrorBanner(message: message, retry: retry)
                    .padding(.horizontal, Spacing.lg)
                    .padding(.top, Spacing.sm)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(BTMotion.easeChrome, value: message)
    }
}

extension View {
    /// 常驻（非自动消失）保存失败横幅：错误态必须可见到用户重试成功为止。
    func angleSaveErrorBanner(message: String?,
                              retry: @escaping () -> Void) -> some View {
        modifier(AngleSaveErrorBannerModifier(message: message, retry: retry))
    }
}

extension CueLanguage {
    /// Only the app's known recovery states have translations. Keep unrecognized
    /// content intact instead of guessing whether the last answer was retained.
    func angleSaveMessage(_ source: String) -> String {
        switch source {
        case "成绩未能保存。本题答案已保留，请重试。": text(.angleAnswerUnsaved)
        case "本次操作未能保存，请重试。": text(.angleActionUnsaved)
        case "暂时无法继续上次练习，请重试或重新设置。": text(.practiceRetryOrReset)
        default: source
        }
    }
}
