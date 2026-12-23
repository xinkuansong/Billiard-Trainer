import SwiftUI
import Photos
import CuePhysWeChat
#if DEBUG && targetEnvironment(simulator)
import SwiftData
#endif

struct TrainingShareView: View {
    let session: TrainingSessionSummary
    @Environment(\.cueLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedTheme: ShareCardTheme = .paper
    @State private var selectedFont: ShareCardFont = .system
    @State private var hideSuccessRate = false
    @State private var showErrorAlert = false
    @State private var errorTitle = CueLanguage.Key.shareNotice
    @State private var errorMessage = CueLanguage.Key.shareInvalidImage
    @State private var activeExport: ExportDestination?
    @State private var exportTask: Task<Void, Never>?
    #if DEBUG && targetEnvironment(simulator)
    @Environment(\.modelContext) private var modelContext
    @State private var photoAttempt = 0
    private var simulatePhotoErrors: Bool {
        ProcessInfo.processInfo.arguments.contains("-languagePilot.photoErrors")
    }
    #endif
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
            .navigationTitle(language.text(.shareTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        exportTask?.cancel()
                        dismiss()
                    } label: {
                        HStack(spacing: Spacing.xs) {
                            Image(systemName: "chevron.left").fontWeight(.semibold)
                            Text(language.text(.back))
                        }
                    }
                }
            }
            .alert(language.text(errorTitle), isPresented: $showErrorAlert) {
                Button(language.text(.acknowledge), role: .cancel) {}
            } message: {
                Text(language.text(errorMessage).replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
            }
            .onDisappear { exportTask?.cancel() }
        }
    }

    private var shareCard: some View {
        BTShareCard(session: session, theme: selectedTheme,
                    fontChoice: selectedFont, hideSuccessRate: hideSuccessRate, language: language)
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
            if language == .english {
                // Keep every colour visible before falling back to the scrollable row.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Spacing.md) {
                        backgroundTitle
                        Spacer(minLength: 0)
                        themeChoices(spacing: Spacing.md)
                    }
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        backgroundTitle
                        themeChoices(spacing: Spacing.sm)
                    }
                    choiceRow(language.text(.shareBackground)) {
                        themeChoices(spacing: Spacing.xs)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                choiceRow(language.text(.shareBackground)) {
                    themeChoices(spacing: Spacing.md)
                }
            }
            choiceRow(language.text(.shareFont)) {
                HStack(spacing: 0) {
                    ForEach(ShareCardFont.allCases, id: \.rawValue) { font in
                        Button {
                            selectedFont = font
                        } label: {
                            Text(language.text(font == .system ? .automatic : .shareRounded))
                                .font(.system(size: choiceFontSize, weight: .medium))
                                .fixedSize()
                                .foregroundStyle(selectedFont == font ? .white : .btTextSecondary)
                                .padding(.horizontal, Spacing.lg)
                                .padding(.vertical, Spacing.sm)
                                .frame(minHeight: 44)
                                .background(selectedFont == font ? Color.btPrimary : Color.clear)
                                .clipShape(Capsule())
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedFont == font ? .isSelected : [])
                    }
                }
                .background(Color.btBGTertiary)
                .clipShape(Capsule())
            }
            choiceRow(language.text(.shareOptions)) {
                Button {
                    hideSuccessRate.toggle()
                } label: {
                    Text(language.text(.shareHideRate))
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
                .accessibilityValue(language == .simplified ? (hideSuccessRate ? "已开启" : "已关闭")
                                    : language.text(hideSuccessRate ? .settingsOn : .settingsOff))
                .accessibilityIdentifier("share.hideRate")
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

    private var backgroundTitle: some View {
        Text(language.text(.shareBackground)).font(.subheadline)
            .foregroundStyle(.btTextSecondary).fixedSize()
    }

    private func themeChoices(spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(ShareCardTheme.allCases) { themeCircle($0) }
        }
        .padding(Spacing.xs)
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
                Text(language.text(theme.titleKey))
                    .font(.caption2)
                    .fixedSize()
                    .foregroundStyle(selectedTheme == theme ? .btText : .btTextSecondary)
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(BTPressableStyle.capsule)
        .accessibilityLabel(language.text(theme.titleKey))
        .accessibilityAddTraits(selectedTheme == theme ? .isSelected : [])
    }

    @ViewBuilder private var shareActions: some View {
        shareButton(.friend, icon: "message.fill", label: language.text(.shareFriend), id: "shareWeChatFriend")
        shareButton(.timeline, icon: "camera.fill", label: language.text(.shareTimeline), id: "shareWeChatTimeline")
        shareButton(.photos, icon: "arrow.down.to.line.compact", label: language.text(.sharePhotos), id: photoButtonID)
    }

    private var photoButtonID: String {
        #if DEBUG && targetEnvironment(simulator)
        if simulatePhotoErrors { return "share.simulatedPhotos" }
        #endif
        return "shareSaveToPhotos"
    }

    private func shareButton(_ destination: ExportDestination, icon: String, label: String, id: String) -> some View {
        let progress = destination == .photos
            ? (language == .simplified ? "保存中" : language.text(.summarySaving))
            : language.text(.shareProcessing)
        return Button { beginExport(destination) } label: {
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
                Text(activeExport == destination ? progress : label)
                    .font(.caption2)
                    .foregroundStyle(.btTextSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(BTPressableStyle.capsule)
        .accessibilityLabel(activeExport == destination ? progress : label)
        .accessibilityIdentifier(id)
    }

    @MainActor private func beginExport(_ destination: ExportDestination) {
        guard activeExport == nil else { return }
        activeExport = destination
        // Freeze the visible choices before yielding to paint progress.
        let theme = selectedTheme, font = selectedFont, hidesRate = hideSuccessRate, exportLanguage = language
        exportTask = Task { @MainActor in
            defer { activeExport = nil; exportTask = nil }
            await Task.yield()
            do {
                try Task.checkCancellation()
                guard let image = ShareCardImageRenderer.render(session: session, theme: theme,
                        fontChoice: font, hideSuccessRate: hidesRate, language: exportLanguage) else {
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
                errorTitle = destination == .photos ? .saveFailed : .shareNotice
                errorMessage = Self.message(for: error, savingPhoto: destination == .photos)
                showErrorAlert = true
            }
        }
    }

    static func message(for error: Error, savingPhoto: Bool) -> CueLanguage.Key {
        if let photoError = error as? PhotoExportError {
            switch photoError {
            case .denied: return .sharePhotoDenied
            case .restricted: return .sharePhotoRestricted
            case .failed: return .sharePhotoFailed
            }
        }
        guard let error = error as? WeChatShareError else {
            return savingPhoto ? .sharePhotoFailed : .shareWeChatUnavailable
        }
        switch error {
        case .notInstalled: return .shareWeChatMissing
        case .unavailable: return .shareWeChatUnavailable
        case .busy: return .shareWeChatBusy
        case .invalidImage: return .shareInvalidImage
        case .imageTooLarge: return .shareLargeImage
        case .unconfirmed: return .shareWeChatUnconfirmed
        }
    }

    @MainActor private func saveToPhotos(_ image: UIImage) async throws {
        #if DEBUG && targetEnvironment(simulator)
        if simulatePhotoErrors {
            guard ProcessInfo.processInfo.arguments.contains("-v50.inMemoryStore"),
                  modelContext.container.configurations.allSatisfy({ $0.isStoredInMemoryOnly }) else {
                throw PhotoExportError.failed
            }
            photoAttempt += 1
            let status: PHAuthorizationStatus = photoAttempt == 1 ? .denied : (photoAttempt == 2 ? .restricted : .authorized)
            return try await Self.exportPhoto(authorize: { status }, write: { throw PhotoExportError.failed })
        }
        #endif
        try await Self.exportPhoto(authorize: {
            await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        }, write: {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
        })
    }

    @MainActor
    static func exportPhoto(authorize: () async -> PHAuthorizationStatus, write: () async throws -> Void) async throws {
        try Task.checkCancellation()
        let status = await authorize()
        try Task.checkCancellation()
        if let failure = PhotoExportError.authorizationFailure(status) { throw failure }
        do {
            try await write()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()
            PracticeRecoveryDiagnostics.record(error, stage: "training.sharePhoto")
            throw PhotoExportError.failed
        }
        // A submitted write cannot be undone. Cancellation suppresses subsequent UI work.
        try Task.checkCancellation()
    }
}

enum PhotoExportError: Error, Equatable {
    case denied, restricted, failed

    static func authorizationFailure(_ status: PHAuthorizationStatus) -> Self? {
        switch status {
        case .authorized, .limited: return nil
        case .denied: return .denied
        case .restricted: return .restricted
        case .notDetermined: return .failed
        @unknown default: return .failed
        }
    }
}

private extension ShareCardTheme {
    var titleKey: CueLanguage.Key {
        switch self {
        case .paper: .light
        case .defaultGreen: .shareCharcoal
        case .blackWhite: .shareMonochrome
        case .nightBlue: .shareNightBlue
        case .deepPurple: .shareDeepPurple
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
    overallSuccessRate: 87.0 / 120,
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
