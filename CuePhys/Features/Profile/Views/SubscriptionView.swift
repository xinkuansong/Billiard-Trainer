import SwiftUI
import StoreKit

enum ProBenefits {
    struct Item: Identifiable {
        let id: String
        let title: String
        let subtitle: String
    }

    struct Group: Identifiable {
        let id: String
        let title: String
        var detail: String? = nil
        let items: [Item]
    }

    // Follow the app's tab order, then each page's card order.
    static let groups: [Group] = [
        .init(id: "training", title: "训练", items: [
            .init(id: "daily", title: "每日清台不限局数", subtitle: "从每天免费 1 局变为不限局数，随时再开一局。"),
            .init(id: "plans", title: "官方进阶计划", subtitle: "围绕准度、杆法与走位，按计划安排专项练习。")
        ]),
        .init(id: "library", title: "动作库", items: [
            .init(id: "drills", title: "进阶动作与配套精讲", subtitle: "解锁 Pro 动作与配套精讲，理解练习要点与走位思路。")
        ]),
        .init(id: "accuracy", title: "练习 · 准度",
              detail: "准度、走位与进阶专项练习，免费版每项每天 \(TrainingProject.ordinaryFreeDailyLimit) 题，多球走位每天 \(TrainingProject.multiBall.freeDailyLimit) 局。Pro 不限题数或局数，也可选择持续练习。支持 2D 和 3D 的项目，两种视角均可免费体验。",
              items: [
            .init(id: "aiming", title: "准度专项不限题数", subtitle: "角度练习、瞄准点练习、准度练习，从判断切角到实际击球检验进袋。")
        ]),
        .init(id: "control", title: "练习 · 控球", items: [
            .init(id: "atlases", title: "分离角图谱与加塞吃库图谱", subtitle: "调整母球打点，对比分离角与加塞吃库后的出射方向，观察母球路线的变化。")
        ]),
        .init(id: "position", title: "练习 · 走位", items: [
            .init(id: "position", title: "走位规划工具", subtitle: "用「\(TablePreferencePage.silu.layoutTitle)」指定落位要求并求解击球方案，用「\(TablePreferencePage.planThree.layoutTitle)」规划当前进球与后续走位。"),
            .init(id: "positionPractice", title: "走位专项不限题数与局数", subtitle: "分离角练习、两球走位、三球走位、多球走位，从单杆控制到连续衔接。"),
            .init(id: "snake", title: "蛇彩练习", subtitle: "解锁蛇彩练习，按指定顺序连续进球，练习衔接下一杆。"),
            .init(id: "photo", title: "拍照建球形", subtitle: "将球桌照片转成可继续编辑和推演的球形。")
        ]),
        .init(id: "advanced", title: "练习 · 进阶", items: [
            .init(id: "bank", title: "翻袋与颗星解球", subtitle: "用「\(TablePreferencePage.bankShot.layoutTitle)」查看目标球碰库入袋的路线与瞄准点，用「\(TablePreferencePage.diamondSystem.layoutTitle)」结合刻度与公式理解吃库线路。"),
            .init(id: "advancedPractice", title: "进阶专项不限题数", subtitle: "翻袋、解球、扎杆、跳球、K球与防守练习，逐项练习复杂球形的处理。")
        ]),
        .init(id: "records", title: "记录", items: [
            .init(id: "history", title: "完整历史记录与心得", subtitle: "从免费版最近 \(HistoryAccessController.freeDaysLimit) 天扩展到全部历史，回看更早的训练详情与心得。"),
            .init(id: "statistics", title: "训练统计与趋势", subtitle: "查看训练统计与趋势，回顾长期练习的积累。")
        ])
    ]

    static var premium: [Item] { groups.flatMap(\.items) }
}

/// Shared editorial presentation for the purchase and membership-status pages.
struct ProBenefitsSections: View {
    let isUnlocked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxxl) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Pro 专属权益")
                    .font(.btProSection)
                    .foregroundStyle(Color("introLabWhite"))
                    .accessibilityAddTraits(.isHeader)
                Text(isUnlocked ? "以下进阶内容与工具已解锁" : "解锁进阶内容与工具，让练习与回顾更完整")
                    .font(.btProBody)
                    .foregroundStyle(Color("introLabMuted"))
            }
            ForEach(ProBenefits.groups) { group in
                section(group)
            }
        }
    }

    private func section(_ group: ProBenefits.Group) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(group.title)
                    .font(.btProSection)
                    .foregroundStyle(Color.btPremiumOnDark)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("subscription.group.\(group.id)")
                if let detail = group.detail {
                    Text(detail)
                        .font(.btProBody)
                        .foregroundStyle(Color("introLabMuted"))
                        .lineSpacing(Spacing.xs)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("subscription.practiceTerms")
                }
            }
            ForEach(group.items) { item in
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text(item.title).font(.btProHeadline)
                        .foregroundStyle(Color("introLabWhite"))
                    Text(item.subtitle).font(.btProBody)
                        .foregroundStyle(Color("introLabMuted"))
                        .lineSpacing(Spacing.xs)
                    Text(isUnlocked ? "PRO · 已解锁" : "PRO")
                        .font(.btProCaption)
                        .foregroundStyle(Color.btPremiumOnDark)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("subscription.feature.\(item.id)")
            }
        }
        .padding(.top, Spacing.xxl)
        .overlay(alignment: .top) {
            Rectangle().fill(Color("introLabWhite").opacity(0.12)).frame(height: 1)
        }
    }
}

struct ProBrandHero: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: Spacing.lg) {
            Image("BrandLogoMark").resizable().scaledToFit()
                .frame(width: 88, height: 88).accessibilityHidden(true)
            VStack(spacing: Spacing.sm) {
                Text(title).font(.btProTitle).foregroundStyle(Color("introLabWhite"))
                    .accessibilityAddTraits(.isHeader)
                Text("让每一杆，都更有把握。")
                    .font(.btProHeadline).foregroundStyle(Color.btOverviewDays)
            }
            Text(detail).font(.btProBody).foregroundStyle(Color("introLabMuted"))
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xxl)
    }
}

struct ProBrandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        BTProUnlockButtonStyle(font: .btProHeadline, minHeight: 56)
            .makeBody(configuration: configuration)
            // Subscription pages retain their always-dark brand background.
            .environment(\.colorScheme, .dark)
    }
}

struct SubscriptionView: View {
    var initialProductID: String? = nil
    var handlesAccountConsent = false
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @EnvironmentObject private var authState: AuthState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedProductID: String?
    @State private var showRestoreAlert = false
    @State private var restoreMessage = ""
    @State private var showPurchaseErrorAlert = false
    @State private var showLogin = false
    @State private var pendingLoginUser: AppUser?

    @State private var purchaseMessage = ""

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    heroSection
                    pricingSection
                    featuresList
                    legalSection
                    #if DEBUG && targetEnvironment(simulator)
                    simulatorUnlockSection
                    #endif
                }
                .padding(.horizontal, Spacing.xxl)
                .padding(.bottom, Spacing.xxl)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("subscription.scroll")
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            subscribeButton
                .padding(.horizontal, Spacing.xxl)
                .padding(.vertical, Spacing.md)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .background(Color("introLabBackground"))
        }
        .background { IntroBackground() }
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .tint(Color.btOverviewDays)
        .task {
            if selectedProductID == nil { selectedProductID = initialProductID }
            await subscriptionManager.loadProducts()
            selectAvailableProduct()
        }
        .onChange(of: subscriptionManager.products.map(\.id)) { _, _ in
            selectAvailableProduct()
        }
        .sheet(isPresented: $showLogin, onDismiss: {
            if let user = pendingLoginUser {
                pendingLoginUser = nil
                authState.membershipProductBeforeLogin = selectedProductID
                authState.returnToMembershipAfterLogin = true
                authState.login(user: user)
            }
        }) {
            LoginView(onAuthenticated: { pendingLoginUser = $0 })
        }
        .modifier(AccountConsentAlerts(isActive: handlesAccountConsent))
        .alert("恢复购买", isPresented: $showRestoreAlert) {
            Button("确定") {}
        } message: {
            Text(restoreMessage)
        }
        .alert("购买状态", isPresented: $showPurchaseErrorAlert) {
            Button("确定") {}
        } message: {
            Text(purchaseMessage)
        }
    }

    private var topBar: some View {
        HStack(spacing: Spacing.md) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.btProHeadline)
                    .foregroundStyle(.btTextSecondary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
            .accessibilityIdentifier("subscription.close")
            Spacer(minLength: Spacing.sm)
            Button("恢复购买") {
                if authState.hasLocalAccount { Task { await handleRestore() } }
                else { showLogin = true }
            }
            .buttonStyle(.plain)
            .font(.btProCaption)
            .foregroundStyle(Color.btOverviewDays)
            .frame(minHeight: 44)
            .disabled(subscriptionManager.isLoading)
            .accessibilityIdentifier("subscription.restore")
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.sm)
        .frame(maxWidth: 600)
    }

    private var heroSection: some View {
        ProBrandHero(title: "解锁 \(AppMetadata.displayName) Pro", detail: "从看懂球路，到有方向地练习。\n进阶内容与工具，陪你把思路练成手感。")
    }

    private var featuresList: some View {
        ProBenefitsSections(isUnlocked: subscriptionManager.isPremium)
    }

    private var pricingSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("永久会员")
                .font(.btProBody)
                .foregroundStyle(.btTextSecondary)
            if subscriptionManager.products.isEmpty {
                VStack(spacing: Spacing.sm) {
                    if subscriptionManager.isLoading {
                        ProgressView("正在加载会员商品…")
                            .tint(.btPrimary)
                    } else {
                        Text(productLoadingMessage)
                            .font(.btProCaption)
                            .foregroundStyle(.btTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("重新加载") {
                            Task { await reloadProducts() }
                        }
                        .buttonStyle(.plain)
                        .font(.btProBody)
                        .foregroundStyle(.btPrimary)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("subscription.retry")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(Spacing.lg)
                .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
            } else {
                if let product = subscriptionManager.lifetimeProduct {
                    pricingCard(product, title: "永久会员", period: "一次性购买")
                }
            }
            if let message = subscriptionManager.purchaseOwnershipMessage {
                Text(message).font(.btProCaption).foregroundStyle(.btTextSecondary)
            }
            if !authState.hasLocalAccount {
                Text("请先登录 CuePhys，再购买或恢复永久会员。")
                    .font(.btProCaption)
                    .foregroundStyle(.btTextSecondary)
            }
        }
    }

    private func pricingCard(_ product: Product, title: String, period: String) -> some View {
        let isSelected = selectedProductID == product.id
        return Button { selectedProductID = product.id } label: {
            VStack(spacing: Spacing.sm) {
                Text(title).font(.btProBody)
                Text(product.displayPrice).font(.btProHeadline)
                Text(period).font(.btProCaption)
                    .foregroundStyle(.btTextSecondary)
            }
            .foregroundStyle(.btText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.lg)
            .padding(.horizontal, Spacing.xs)
            .background(isSelected ? Color.btOverviewDays.opacity(0.16) : Color("introLabWhite").opacity(0.04),
                        in: RoundedRectangle(cornerRadius: BTRadius.md))
            .overlay {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .stroke(isSelected ? Color.btOverviewDays : Color("introLabWhite").opacity(0.18), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(BTPressableStyle.row)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("subscription.product.\(product.id)")
    }

    @ViewBuilder
    private var subscribeButton: some View {
        if subscriptionManager.isLoading || (selectedProductID.map { !subscriptionManager.canPurchase(productID: $0) } ?? false) {
            Button {} label: {
                subscribeButtonLabel
                    .font(.btProHeadline)
                    .foregroundStyle(.btTextSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .background(Color.btBGQuaternary, in: RoundedRectangle(cornerRadius: BTRadius.sm))
            }
            .buttonStyle(.plain)
            .disabled(true)
            .accessibilityIdentifier("subscription.purchase")
        } else {
            Button {
                if selectedProduct == nil { Task { await reloadProducts() } }
                else if authState.hasLocalAccount { Task { await handlePurchase() } }
                else { showLogin = true }
            } label: {
                subscribeButtonLabel.frame(maxWidth: .infinity)
            }
            .buttonStyle(ProBrandButtonStyle())
            .accessibilityIdentifier("subscription.purchase")
        }
    }

    private var subscribeButtonLabel: some View {
        HStack {
            if subscriptionManager.isLoading && !subscriptionManager.isPremium {
                ProgressView().tint(.btTextSecondary)
            }
            if selectedProduct != nil && !subscriptionManager.isLoading {
                BTProfileCrown(width: 32)
            }
            Text(subscribeButtonText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var selectedProduct: Product? {
        subscriptionManager.products.first(where: { $0.id == selectedProductID })
    }

    private var subscribeButtonText: String {
        if subscriptionManager.purchaseOwnershipMessage != nil { return "请核对购买账号" }
        if subscriptionManager.awaitingProductID != nil { return "等待 Apple 确认，可恢复购买刷新" }
        if let id = selectedProductID, subscriptionManager.isPremium, !subscriptionManager.canPurchase(productID: id) { return "已拥有 Pro 权益" }
        if subscriptionManager.isLoading {
            return selectedProduct == nil ? "正在加载会员商品…" : "正在处理…"
        }
        guard let product = selectedProduct else {
            return "重新加载会员商品"
        }
        return "解锁 Pro · \(product.displayPrice) / 一次性"
    }

    private var productLoadingMessage: String {
        let message = subscriptionManager.errorMessage ?? "暂时无法加载会员商品"
        #if DEBUG && targetEnvironment(simulator)
        if message == "模拟器未注入商店配置，无法购买。请点下方「模拟器解锁 Pro」。" {
            return "模拟器未注入商店配置，当前无法购买。请配置商店后重新加载会员商品。"
        }
        #endif
        return message
    }

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("永久会员为一次性购买，确认后通过 Apple 账户付款。")
                .font(.btProCaption)
                .foregroundStyle(.btTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if subscriptionManager.awaitingProductID != nil {
                Text("等待 Apple 确认期间无需重复购买，可通过恢复购买刷新权益。")
                    .font(.btProCaption).foregroundStyle(.btTextSecondary)
                if subscriptionManager.purchaseOutcome == .pending {
                    Button("购买已取消或被拒绝，重新选择") {
                        subscriptionManager.resetWaitingPurchaseAfterCancellation()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint).font(.btProCaption)
                }
            }
            Text("Pro 权益以当前 Apple 购买为依据；\(AppMetadata.displayName) 账号分别保存各自的训练数据。")
                .font(.btProCaption).foregroundStyle(.btTextSecondary)
            HStack(spacing: Spacing.lg) {
                if let termsURL = AppConfig.termsURL, let privacyURL = AppConfig.privacyURL {
                    Link("服务条款", destination: termsURL)
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                    Link("隐私政策", destination: privacyURL)
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                } else {
                    Text("法律文件链接待发布")
                        .foregroundStyle(.btTextSecondary)
                }
            }
            .font(.btProCaption)
            .tint(.btPrimary)
            .frame(minHeight: 44)
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    @ViewBuilder
    private var simulatorUnlockSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if ProcessInfo.processInfo.arguments.contains(SubscriptionManager.forceNonPremiumArgument) {
                Text("当前为强制免费评审，无法在此解锁 Pro。")
            } else if ProcessInfo.processInfo.arguments.contains(SubscriptionManager.forcePremiumArgument) {
                Text("当前为强制 Pro 评审，无法在此切换会员状态。")
            } else if !authState.hasLocalAccount {
                Text("模拟器解锁 Pro 需先登录。")
                Button("登录") { showLogin = true }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("subscription.simulatorLogin")
            } else if subscriptionManager.isPremium &&
                        (!subscriptionManager.isDebugPremiumPersisted || !subscriptionManager.purchasedProductIDs.isEmpty) {
                Text("当前已是 Pro 会员，无需模拟器解锁。")
            } else {
                Button(subscriptionManager.isPremium ? "关闭模拟器 Pro" : "模拟器解锁 Pro") {
                    subscriptionManager.setDebugPremiumUnlocked(!subscriptionManager.isPremium)
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .frame(minHeight: 44)
                .accessibilityIdentifier(subscriptionManager.isPremium
                                         ? "simulatorLockProButton" : "simulatorUnlockProButton")
            }
        }
        .font(.btProCaption)
        .foregroundStyle(.btTextSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    #endif

    private func reloadProducts() async {
        await subscriptionManager.retryLoadProducts()
        selectAvailableProduct()
    }

    private func selectAvailableProduct() {
        guard !subscriptionManager.products.contains(where: { $0.id == selectedProductID }) else { return }
        selectedProductID = subscriptionManager.lifetimeProduct?.id
    }

    private func handlePurchase() async {
        guard let product = selectedProduct else { return }
        switch await subscriptionManager.purchaseResult(product) {
        case .unlocked: dismiss(); return
        case .cancelled, .busy: return
        case .pending: purchaseMessage = "购买待批准。批准后会自动刷新权益，无需重复购买。"
        case .confirming: purchaseMessage = "购买已完成，权益正在确认。请稍后刷新或恢复购买，无需重复付款。"
        case .sessionChanged: purchaseMessage = "\(AppMetadata.displayName) 账号已切换，请在当前账号刷新权益或恢复购买。"
        case .failed: purchaseMessage = subscriptionManager.errorMessage ?? "购买未完成，请稍后重试"
        }
        showPurchaseErrorAlert = true
    }

    private func handleRestore() async {
        let success = await subscriptionManager.restorePurchases()
        restoreMessage = success ? "已恢复购买，Pro 功能已解锁"
            : subscriptionManager.errorMessage ?? "未找到可恢复的购买记录"
        showRestoreAlert = true
    }
}

#Preview("Light") {
    SubscriptionView().environmentObject(SubscriptionManager.shared).environmentObject(AuthState())
}
#Preview("Dark") {
    SubscriptionView().environmentObject(SubscriptionManager.shared).environmentObject(AuthState())
        .preferredColorScheme(.dark)
}
