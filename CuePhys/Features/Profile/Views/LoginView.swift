import SwiftUI

struct LoginView: View {
    /// The presenter commits the identity after this sheet has finished dismissing.
    var onAuthenticated: ((AppUser) -> Void)?
    var onContinueAsGuest: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cueLanguage) private var language
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var authState: AuthState
    @State private var wechat: WeChatLoginAvailability = .unconfigured
    @State private var activeMethod: MobileLoginMethod?
    @State private var confirmingAge = false
    @State private var requestedMethod: MobileLoginMethod?
    @State private var age14Confirmed = false
    @State private var newIdentity: MobileLoginMethod?
    @State private var operation: Task<Void, Never>?
    @State private var errorMessage: String?


    var body: some View {
        ZStack {
            Color.btBG.ignoresSafeArea()

            GeometryReader { geometry in
                ScrollView {
                    loginContent
                        .frame(minHeight: geometry.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .onDisappear { operation?.cancel() }
        .confirmationDialog(language.text(.loginAgeQuestion), isPresented: $confirmingAge, titleVisibility: .visible) {
            Button(language.text(.loginAgeEligible)) {
                age14Confirmed = true
                if let requestedMethod { signIn(requestedMethod) }
            }
            Button(language.text(.loginAgeUnder)) {
                authState.chooseLocalTrainingForAge()
                continueAsGuest()
            }
            Button(language.text(.loginAgeSkip), role: .cancel) {
                continueAsGuest()
            }
        }
        .alert(item: $newIdentity) { method in
            let canSwitch = method == .wechat || wechat == .available
            return Alert(title: Text(language.text(.loginUnlinked)),
                         message: Text(language.text(method == .apple ? .loginLinkApple : .loginLinkWeChat)),
                         primaryButton: .default(Text(language.text(.loginCreate))) { signIn(method, create: true) },
                         secondaryButton: .cancel(Text(language.text(canSwitch ? .loginChooseMethod : .back))))
        }
    }

    private var loginContent: some View {
        VStack(spacing: 0) {
            Spacer(minLength: Spacing.xl)

            loginPhotoHero
                .frame(height: 208)
                .padding(.horizontal, Spacing.xxl)
                .padding(.bottom, Spacing.xl)

            Text(language.text(.loginHeadline))
                .font(.btChapterNumber)
                .foregroundStyle(.btText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.xxl)
                .padding(.bottom, Spacing.sm)

            Text(language.text(.loginBenefits))
                .font(.btCallout)
                .foregroundStyle(.btTextSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.xxl)
                .padding(.bottom, Spacing.xxxl)

            if let msg = errorMessage {
                Text(msg)
                    .font(.btFootnote)
                    .foregroundStyle(.btDestructive)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.xxl)
                    .padding(.bottom, Spacing.md)
            }

            if authState.localTrainingOnly {
                Text(language.text(.loginAgeLocal))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.xxl)
            } else {
                loginButtons
            }

            Button {
                continueAsGuest()
            } label: {
                Text(language.text(.loginGuest))
                    .font(.btLoginSecondary)
                    .foregroundStyle(LoginPalette.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.lg)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(BTPressableStyle.row)
            .disabled(activeMethod != nil)
            .padding(.top, Spacing.md)
            .padding(.horizontal, Spacing.xxl)
            .accessibilityIdentifier("login.anonymous")

            Spacer(minLength: Spacing.xxl)

            legalFooter
                .padding(.horizontal, Spacing.xxl)
                .padding(.bottom, Spacing.xxxl)
        }
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
    }

    private var loginPhotoHero: some View {
        ZStack(alignment: .topLeading) {
            BTTrainingAtmosphere()

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Spacing.sm) {
                    BTBrandLogo(size: 34, style: .onDisc)
                    Text(AppMetadata.displayName)
                        .font(.btSubheadlineSemibold)
                }
                Spacer()
                Text(language.text(.loginHero))
                    .font(.btCaption2)
            }
            .foregroundStyle(TrainingPhotoStyle.foreground)
            .padding(Spacing.lg)
        }
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(AppMetadata.displayName), \(language.text(.loginHero))")
    }

    @ViewBuilder
    private var legalFooter: some View {
        if let termsURL = AppConfig.termsURL,
           let privacyURL = AppConfig.privacyURL {
            VStack(spacing: Spacing.sm) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .bottom, spacing: Spacing.sm) {
                        legalLink(language.text(.loginTerms), url: termsURL, id: "login.terms")
                        Text("·")
                            .foregroundStyle(LoginPalette.secondaryText)
                            .accessibilityHidden(true)
                        legalLink(language.text(.loginPrivacy), url: privacyURL, id: "login.privacy")
                    }
                    VStack(spacing: Spacing.sm) {
                        legalLink(language.text(.loginTerms), url: termsURL, id: "login.terms")
                        legalLink(language.text(.loginPrivacy), url: privacyURL, id: "login.privacy")
                    }
                }
                .font(.btLoginLegal)
                .foregroundStyle(.btPrimary)
                Text(language.text(.loginLegalNotice))
                    .font(.btLoginLegal)
                    .foregroundStyle(LoginPalette.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("login.legalNotice")
            }
        } else {
            Text(language.text(.loginLegalPending))
                .font(.btCaption)
                .foregroundStyle(LoginPalette.secondaryText)
                .multilineTextAlignment(.center)
        }
    }

    private func legalLink(_ title: String, url: URL, id: String) -> some View {
        Link(destination: url) {
            Text(title)
                .fixedSize()
                .frame(minHeight: 44, alignment: .bottom)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    // MARK: - Login Buttons

    private var loginButtons: some View {
        VStack(spacing: Spacing.md) {
            loginButton(.apple)

            // Keep the cancel action reachable if the client disappears mid-authorization.
            if wechat == .available || activeMethod == .wechat {
                loginButton(.wechat)
                if activeMethod == .wechat {
                    Button(language.text(.loginCancelAuthorization)) { operation?.cancel() }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                }
            }
        }
        .padding(.horizontal, Spacing.xxl)
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { wechat = .current }
        }
    }

    private func loginButton(_ method: MobileLoginMethod) -> some View {
        let foreground = method == .apple ? LoginPalette.appleForeground : LoginPalette.wechatForeground
        return Button {
            signIn(method)
        } label: {
            HStack(spacing: Spacing.sm) {
                ZStack {
                    if activeMethod == method {
                        ProgressView().tint(foreground)
                    } else if method == .apple {
                        Image(systemName: "applelogo")
                            .resizable()
                            .scaledToFit()
                    } else {
                        Image("loginWeChat")
                            .resizable()
                            .scaledToFit()
                    }
                }
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
                Text(language.text(method == .apple ? .loginApple : .loginWeChat))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.btLoginButton)
            .foregroundStyle(foreground)
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(method == .apple ? LoginPalette.appleBackground : LoginPalette.wechatBackground)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: BTRadius.md, style: .continuous))
            .opacity(activeMethod != nil && activeMethod != method ? 0.5 : 1)
        }
        .buttonStyle(BTPressableStyle.capsule)
        .disabled(activeMethod != nil)
        .accessibilityIdentifier("login.\(method.rawValue)")
        .accessibilityValue(activeMethod == method ? language.text(.loginBusy) : "")
    }

    private enum LoginPalette {
        static let appleBackground = Color("loginAppleBackground")
        static let appleForeground = Color("loginAppleForeground")
        static let wechatBackground = Color("loginWeChatBackground")
        static let wechatForeground = Color("loginWeChatForeground")
        static let secondaryText = Color("loginSecondaryText")
    }

    // MARK: - Sign in with Apple

    private func continueAsGuest() {
        authState.loginAnonymously()
        if let onContinueAsGuest { onContinueAsGuest() }
        else { dismiss() }
    }

    private func signIn(_ method: MobileLoginMethod, create: Bool = false) {
        guard activeMethod == nil, !authState.localTrainingOnly else { return }
        let confirmed = age14Confirmed || authState.hasEligibleGuestAgeAnswer
        guard confirmed else {
            requestedMethod = method
            confirmingAge = true
            return
        }
        activeMethod = method
        errorMessage = nil
        operation = Task { @MainActor in
            defer { activeMethod = nil; operation = nil }
            do {
                let user = try await AuthService.shared.signIn(method, create: create, age14Confirmed: confirmed, state: authState)
                if let onAuthenticated { onAuthenticated(user) }
                else { authState.login(user: user) }
                dismiss()
            } catch is CancellationError {
                return
            } catch AccountIdentityError.unregistered {
                newIdentity = method
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// Profile 页面族私有的品牌构图：使用屏幕局部归一化坐标表达瞄准、碰撞与复盘，
/// 只承担产品识别，不声明真实球桌角度、袋口或物理结果。
struct ProfileBrandTrainingHero: View {
    enum Mode {
        case route
        case review
        case identity

        var eyebrow: String {
            switch self {
            case .route: return "球路计算"
            case .review: return "训练复盘"
            case .identity: return AppMetadata.displayName
            }
        }

        var footer: String {
            switch self {
            case .route: return "瞄准点 · 碰撞点 · 行进路径"
            case .review: return "训练量 · 趋势 · 薄弱项"
            case .identity: return "球路计算 · 训练记录 · 数据复盘"
            }
        }

        var accessibilityLabel: String {
            switch self {
            case .route: return "球路计算示意"
            case .review: return "训练复盘示意"
            case .identity: return "\(AppMetadata.displayName)，球路计算、训练记录与数据复盘"
            }
        }
    }

    let mode: Mode
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            ZStack {
                RoundedRectangle(cornerRadius: BTRadius.xl, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.btBGSecondary,
                                Color.btPrimary.opacity(colorScheme == .dark ? 0.12 : 0.07),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: BTRadius.xl, style: .continuous)
                            .stroke(Color.btPrimary.opacity(0.16), lineWidth: 1)
                    }

                routeDiagram(width: width, height: height)

                VStack(spacing: 0) {
                    HStack(spacing: Spacing.sm) {
                        BTBrandLogo(size: 34, style: .onDisc)
                        Text(mode.eyebrow)
                            .font(.btSubheadlineSemibold)
                            .foregroundStyle(.btPrimary)
                        Spacer()
                        Text("路径 / 复盘")
                            .font(.btCaption2)
                            .foregroundStyle(.btTextTertiary)
                    }

                    Spacer()

                    Text(mode.footer)
                        .font(.btCaption2)
                        .foregroundStyle(.btTextSecondary)
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, Spacing.sm)
                        .background(Color.btBG.opacity(colorScheme == .dark ? 0.72 : 0.82))
                        .clipShape(Capsule())
                }
                .padding(Spacing.lg)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mode.accessibilityLabel)
    }

    private func routeDiagram(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: width * 0.20, y: height * 0.64))
                path.addLine(to: CGPoint(x: width * 0.55, y: height * 0.48))
            }
            .stroke(
                Color.btPrimary.opacity(colorScheme == .dark ? 0.72 : 0.54),
                style: StrokeStyle(lineWidth: 3, lineCap: .round)
            )

            Path { path in
                path.move(to: CGPoint(x: width * 0.57, y: height * 0.47))
                path.addLine(to: CGPoint(x: width * 0.84, y: height * 0.30))
            }
            .stroke(
                Color.btPathTarget,
                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [7, 5])
            )

            Path { path in
                path.move(to: CGPoint(x: width * 0.57, y: height * 0.50))
                path.addLine(to: CGPoint(x: width * 0.76, y: height * 0.68))
            }
            .stroke(Color.btPrimary.opacity(0.26), lineWidth: 1)

            Circle()
                .stroke(Color.btPrimary.opacity(0.34), lineWidth: 2)
                .frame(width: 34, height: 34)
                .position(x: width * 0.56, y: height * 0.48)

            Circle()
                .fill(Color.btBallCue)
                .overlay(Circle().stroke(Color.btSeparator, lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                .frame(width: 28, height: 28)
                .position(x: width * 0.20, y: height * 0.64)

            Circle()
                .fill(Color.btBallTarget)
                .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                .frame(width: 26, height: 26)
                .position(x: width * 0.56, y: height * 0.48)

            Circle()
                .fill(Color.btPrimary)
                .frame(width: 8, height: 8)
                .position(x: width * 0.84, y: height * 0.30)
        }
    }
}

#Preview("Light") {
    LoginView()
        .environmentObject(AuthState())
        .environment(AppRouter())
}

#Preview("Dark") {
    LoginView()
        .environmentObject(AuthState())
        .environment(AppRouter())
        .preferredColorScheme(.dark)
}

/// Shared post-login choices; only the topmost stable presentation owns the alerts.
struct AccountConsentAlerts: ViewModifier {
    var isActive = true
    @EnvironmentObject private var authState: AuthState

    func body(content: Content) -> some View {
        content
        .alert("开启训练数据云同步？", isPresented: activeBinding(\.showCloudSyncPrompt)) {
            Button("开启云同步") { authState.setCloudSyncEnabled(true) }
            Button("仅保存在本机", role: .cancel) { authState.setCloudSyncEnabled(false) }
        } message: {
            Text("开启后会上传本机的账号训练记录、成绩和自定义球形，并下载云端数据。你可以随时在“我的 → 数据管理”中关闭，不影响登录和 Pro 权益。")
        }
        .alert("合并本机游客记录？", isPresented: activeBinding(\.showMigrationPrompt)) {
            Button("合并并同步") { authState.confirmMigration() }
            Button("不合并", role: .cancel) { authState.dismissMigration() }
        } message: {
            Text("合并后，游客期间的数据将归入当前账号，训练记录、角度与瞄准成绩和自定义球形会上传。收藏、计划和训练安排目前仅保存在本机。不合并则保留在游客模式下，账号云同步仍保持开启。")
        }
        .alert("同步失败", isPresented: Binding(
            get: { isActive && authState.errorMessage != nil },
            set: { if isActive && !$0 { authState.errorMessage = nil } }
        )) {
            Button("确定", role: .cancel) { authState.errorMessage = nil }
        } message: {
            Text(authState.errorMessage ?? "数据同步失败，稍后会自动重试")
        }
    }

    private func activeBinding(_ key: ReferenceWritableKeyPath<AuthState, Bool>) -> Binding<Bool> {
        Binding(get: { isActive && authState[keyPath: key] },
                set: { if isActive { authState[keyPath: key] = $0 } })
    }
}
