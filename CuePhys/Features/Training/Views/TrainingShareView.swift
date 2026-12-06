import SwiftUI
import Photos
import CuePhysWeChat

struct TrainingShareView: View {
    let session: TrainingSessionSummary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedTheme: ShareCardTheme = .paper
    @State private var selectedFont: ShareCardFont = .system
    @State private var hideSuccessRate = false
    @State private var showErrorAlert = false
    @State private var errorTitle = "分享失败"
    @State private var errorMessage = ""
    @State private var activeExport: ExportDestination?
    @State private var exportTask: Task<Void, Never>?
    @State private var panelHeight: CGFloat = 0
    @ScaledMetric(relativeTo: .footnote) private var choiceFontSize: CGFloat = 14

    private enum ExportDestination: Equatable {
        case friend, timeline, photos
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    cardPreview
                    // Keep part of the sheet available for the preview. Larger
                    // control text scrolls independently instead of crushing it.
                    ScrollView {
                        customizationPanel
                            .frame(maxWidth: 600)
                            .frame(maxWidth: .infinity)
                            .background(GeometryReader { panel in
                                Color.clear.preference(key: SharePanelHeightKey.self, value: panel.size.height)
                            })
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(panelHeight, geometry.size.height * 0.6))
                    .background(Color.btBGSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.xl, style: .continuous))
                    .accessibilityIdentifier("shareControls")
                }
                .onPreferenceChange(SharePanelHeightKey.self) { height in
                    if panelHeight != height { panelHeight = height }
                }
            }
            .background(Color.btBG.ignoresSafeArea())
            .navigationTitle("分享训练")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        exportTask?.cancel()
                        dismiss()
                    } label: {
                        HStack(spacing: Spacing.xs) {
                            Image(systemName: "chevron.left").fontWeight(.semibold)
                            Text("返回")
                        }
                    }
                }
            }
            .alert(errorTitle, isPresented: $showErrorAlert) {
                Button("确定", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .onDisappear { exportTask?.cancel() }
        }
    }

    private var shareCard: some View {
        BTShareCard(session: session, theme: selectedTheme,
                    fontChoice: selectedFont, hideSuccessRate: hideSuccessRate)
    }

    private var cardPreview: some View {
        GeometryReader { geometry in
            let scale = min(1, max(1, geometry.size.width - Spacing.xxxl) / ShareCardImageRenderer.cardWidth)
            ScrollView {
                SharePreviewLayout(scale: scale) {
                    shareCard
                        .frame(width: ShareCardImageRenderer.cardWidth)
                        .fixedSize(horizontal: false, vertical: true)
                        .scaleEffect(scale, anchor: .topLeading)
                }
                .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.18), radius: 8, x: 0, y: 4)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.lg)
            }
            .accessibilityIdentifier("sharePreview")
        }
    }

    private var customizationPanel: some View {
        VStack(spacing: Spacing.lg) {
            choiceRow("背景") {
                HStack(spacing: Spacing.md) {
                    ForEach(ShareCardTheme.allCases) { themeCircle($0) }
                }
                .padding(Spacing.xs)
            }
            choiceRow("字体") {
                HStack(spacing: 0) {
                    ForEach(ShareCardFont.allCases, id: \.rawValue) { font in
                        Button {
                            selectedFont = font
                        } label: {
                            Text(font.rawValue)
                                .font(.system(size: choiceFontSize, weight: .medium))
                                .fixedSize()
                                .foregroundStyle(selectedFont == font ? .white : .btTextSecondary)
                                .padding(.horizontal, Spacing.lg)
                                .padding(.vertical, Spacing.sm)
                                .frame(minHeight: 44)
                                .background(selectedFont == font ? Color.btPrimary : Color.clear)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedFont == font ? .isSelected : [])
                    }
                }
                .background(Color.btBGTertiary)
                .clipShape(Capsule())
            }
            choiceRow("选项") {
                Button {
                    hideSuccessRate.toggle()
                } label: {
                    Text("隐藏成功率")
                        .font(.footnote)
                        .fixedSize()
                        .foregroundStyle(hideSuccessRate ? .white : .btTextSecondary)
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, Spacing.sm)
                        .frame(minHeight: 44)
                        .background(hideSuccessRate ? Color.btPrimary : Color.btBGTertiary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityValue(hideSuccessRate ? "已开启" : "已关闭")
            }
            Divider()
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Spacing.xl) { shareActions }
                VStack(alignment: .leading, spacing: Spacing.lg) { shareActions }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .disabled(activeExport != nil)
        .padding(.horizontal, Spacing.xxl)
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.xl)
    }

    private func choiceRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Spacing.md) {
                Text(title).font(.subheadline).foregroundStyle(.btTextSecondary).fixedSize()
                Spacer(minLength: 0)
                content().fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(title).font(.subheadline).foregroundStyle(.btTextSecondary)
                ScrollView(.horizontal) { content().fixedSize(horizontal: true, vertical: false) }
                    .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private func themeCircle(_ theme: ShareCardTheme) -> some View {
        Button {
            selectedTheme = theme
        } label: {
            VStack(spacing: Spacing.sm) {
                ZStack {
                    Circle().fill(theme.previewColor)
                    Circle().fill(theme.accentColor).frame(width: 12, height: 12)
                }
                .frame(width: 36, height: 36)
                .overlay(Circle().stroke(selectedTheme == theme ? Color.btPrimary : Color.clear, lineWidth: 2).padding(-3))
                .overlay(Circle().stroke(Color.btSeparator.opacity(0.5), lineWidth: 1))
                Text(theme.rawValue)
                    .font(.caption2)
                    .fixedSize()
                    .foregroundStyle(selectedTheme == theme ? .btText : .btTextSecondary)
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(BTPressableStyle.capsule)
        .accessibilityLabel(theme.rawValue)
        .accessibilityAddTraits(selectedTheme == theme ? .isSelected : [])
    }

    @ViewBuilder private var shareActions: some View {
        shareButton(.friend, icon: "message.fill", label: "微信好友", id: "shareWeChatFriend")
        shareButton(.timeline, icon: "camera.fill", label: "朋友圈", id: "shareWeChatTimeline")
        shareButton(.photos, icon: "arrow.down.to.line.compact", label: "保存相册", id: "shareSaveToPhotos")
    }

    private func shareButton(_ destination: ExportDestination, icon: String, label: String, id: String) -> some View {
        Button { beginExport(destination) } label: {
            VStack(spacing: Spacing.sm) {
                ZStack {
                    Circle()
                        .fill(destination == .photos ? Color.btPrimary : Color(red: 0.027, green: 0.757, blue: 0.376))
                        .frame(width: 52, height: 52)
                    if activeExport == destination {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: icon).font(.btTitle).foregroundStyle(.white)
                    }
                }
                Text(activeExport == destination ? (destination == .photos ? "保存中" : "处理中") : label)
                    .font(.caption2)
                    .foregroundStyle(.btTextSecondary)
                    .fixedSize()
            }
        }
        .buttonStyle(BTPressableStyle.capsule)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    @MainActor private func beginExport(_ destination: ExportDestination) {
        guard activeExport == nil else { return }
        activeExport = destination
        // Freeze the visible choices before yielding to paint progress.
        let theme = selectedTheme, font = selectedFont, hidesRate = hideSuccessRate
        exportTask = Task { @MainActor in
            defer { activeExport = nil; exportTask = nil }
            await Task.yield()
            do {
                try Task.checkCancellation()
                guard let image = ShareCardImageRenderer.render(session: session, theme: theme,
                        fontChoice: font, hideSuccessRate: hidesRate) else {
                    throw WeChatShareError.invalidImage
                }
                if destination == .photos {
                    try await saveToPhotos(image)
                    try Task.checkCancellation()
                    dismiss()
                } else {
                    let payload = try WeChatShareImage(image: image)
                    try await WeChatClient.shared.share(image: payload,
                        destination: destination == .friend ? .friend : .timeline,
                        appID: AppConfig.wechatAppId, link: AppConfig.wechatUniversalLink)
                    // Returning from WeChat is not proof that anything was sent.
                }
            } catch is CancellationError {
                // Leaving the sheet releases the operation without an alert.
            } catch {
                guard !Task.isCancelled else { return }
                errorTitle = destination == .photos ? "保存失败" : "分享提示"
                errorMessage = error.localizedDescription
                showErrorAlert = true
            }
        }
    }

    @MainActor private func saveToPhotos(_ image: UIImage) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        try Task.checkCancellation()
        guard status == .authorized || status == .limited else {
            throw PhotoExportError.denied
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
        } catch {
            PracticeRecoveryDiagnostics.record(error, stage: "training.sharePhoto")
            throw PhotoExportError.failed
        }
    }
}

private enum PhotoExportError: LocalizedError {
    case denied, failed
    var errorDescription: String? {
        switch self {
        case .denied: "未获得相册权限，请在系统设置中允许 \(AppMetadata.displayName) 写入照片"
        case .failed: "保存到相册失败，请稍后重试"
        }
    }
}

private struct SharePanelHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Measure at the export width, then reserve precisely the scaled height.
/// The child transform and layout use the same scale without a feedback loop.
private struct SharePreviewLayout: Layout {
    let scale: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(.init(width: ShareCardImageRenderer.cardWidth, height: nil))
        return .init(width: size.width * scale, height: size.height * scale)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading,
                             proposal: .init(width: ShareCardImageRenderer.cardWidth, height: nil))
    }
}

// MARK: - Previews

private let previewSession = TrainingSessionSummary(
    date: Date(),
    planName: "力量训练 Day 1",
    durationMinutes: 48,
    completedDrills: 3,
    totalSets: 12,
    overallSuccessRate: 0.72,
    drills: [
        .init(name: "定点红球进袋", setsCount: 4, madeBalls: 31, targetBalls: 40),
        .init(name: "斯诺克直线进袋", setsCount: 3, madeBalls: 28, targetBalls: 30),
        .init(name: "走位练习 A", setsCount: 5, madeBalls: 28, targetBalls: 50),
    ]
)

#Preview("Light") {
    TrainingShareView(session: previewSession)
}

#Preview("Dark") {
    TrainingShareView(session: previewSession)
        .preferredColorScheme(.dark)
}
