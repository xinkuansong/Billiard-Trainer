import SwiftUI

/// The rest of the page remains usable while an old local store is prepared.
struct TrainingReadStatus: View {
    let isPending: Bool
    let failed: Bool
    var hasUsableContent: Bool = false
    let retry: () -> Void

    var surface: UserNoticePolicy.Surface {
        if failed { return UserNoticePolicy.surface(for: .readFailed) }
        guard isPending else { return .silent }
        return UserNoticePolicy.surface(for: .initialRead,
            context: .init(hasUsableContent: hasUsableContent))
    }

    var body: some View {
        if surface == .inline {
            Button(action: retry) {
                Text("训练记录暂时无法更新，轻点重试")
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trainingRead.retry")
        } else if surface == .loading {
            ProgressView()
                .accessibilityLabel("正在加载记录")
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.xs)
                .accessibilityIdentifier("trainingRead.pending")
        }
    }
}

#Preview("读取状态 · 浅色") {
    VStack {
        TrainingReadStatus(isPending: true, failed: false, retry: {})
        TrainingReadStatus(isPending: false, failed: true, retry: {})
    }.padding().preferredColorScheme(.light)
}

#Preview("读取状态 · 深色") {
    VStack {
        TrainingReadStatus(isPending: true, failed: false, retry: {})
        TrainingReadStatus(isPending: false, failed: true, retry: {})
    }.padding().preferredColorScheme(.dark)
}
