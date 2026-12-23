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

    static let groups: [Group] = groups(in: .simplified)

    #if DEBUG
    // Keep tool names and quantities in the same language as the surrounding copy.
    private static let requiredKeys: [CueLanguage.Key] = CueLanguage.Key.allCases.filter {
        $0.rawValue.hasPrefix("proBenefit")
    } + [.training, .drills, .history, .homeDaysOne, .homeDaysOther]
    #endif

    static func groups(in requested: CueLanguage) -> [Group] {
        #if DEBUG
        let language = requested.presentationLanguage(requiring: requiredKeys)
        #else
        let language = CueLanguage.simplified
        #endif
        func pageTitle(_ page: TablePreferencePage, _ key: CueLanguage.Key) -> String {
            language == .simplified ? page.layoutTitle : language.text(key)
        }

        let questions = TrainingProject.ordinaryFreeDailyLimit
        let racks = TrainingProject.multiBall.freeDailyLimit
        let terms = language.text(.proBenefitPracticeTerms)
            .replacingOccurrences(of: "{questions}", with: language.countText(
                questions == 1 ? .proBenefitQuestionOne : .proBenefitQuestionMany, questions))
            .replacingOccurrences(of: "{racks}", with: language.countText(
                racks == 1 ? .proBenefitRackOne : .proBenefitRackMany, racks))
        let position = language.text(.proBenefitPositionDetail)
            .replacingOccurrences(of: "{solver}", with: pageTitle(.silu, .proBenefitSolver))
            .replacingOccurrences(of: "{plan}", with: pageTitle(.planThree, .proBenefitPlanThree))
        let bank = language.text(.proBenefitBankDetail)
            .replacingOccurrences(of: "{bank}", with: pageTitle(.bankShot, .proBenefitBankTool))
            .replacingOccurrences(of: "{diamond}", with: pageTitle(.diamondSystem, .proBenefitDiamondTool))
        let history = language.text(.proBenefitHistoryDetail)
            .replacingOccurrences(of: "{days}", with: language.homeDays(HistoryAccessController.freeDaysLimit))

        // Follow the app's tab order, then each page's card order.
        return [
            .init(id: "training", title: language.text(.training), items: [
                .init(id: "daily", title: language.text(.proBenefitDaily), subtitle: language.text(.proBenefitDailyDetail)),
                .init(id: "plans", title: language.text(.proBenefitPlans), subtitle: language.text(.proBenefitPlansDetail))
            ]),
            .init(id: "library", title: language.text(.drills), items: [
                .init(id: "drills", title: language.text(.proBenefitDrills), subtitle: language.text(.proBenefitDrillsDetail))
            ]),
            .init(id: "accuracy", title: language.text(.proBenefitGroupAccuracy), detail: terms, items: [
                .init(id: "aiming", title: language.text(.proBenefitAiming), subtitle: language.text(.proBenefitAimingDetail))
            ]),
            .init(id: "control", title: language.text(.proBenefitGroupControl), items: [
                .init(id: "atlases", title: language.text(.proBenefitAtlases), subtitle: language.text(.proBenefitAtlasesDetail))
            ]),
            .init(id: "position", title: language.text(.proBenefitGroupPosition), items: [
                .init(id: "position", title: language.text(.proBenefitPosition), subtitle: position),
                .init(id: "positionPractice", title: language.text(.proBenefitPositionPractice), subtitle: language.text(.proBenefitPositionPracticeDetail)),
                .init(id: "snake", title: language.text(.proBenefitSnake), subtitle: language.text(.proBenefitSnakeDetail)),
                .init(id: "photo", title: language.text(.proBenefitPhoto), subtitle: language.text(.proBenefitPhotoDetail))
            ]),
            .init(id: "advanced", title: language.text(.proBenefitGroupAdvanced), items: [
                .init(id: "bank", title: language.text(.proBenefitBank), subtitle: bank),
                .init(id: "advancedPractice", title: language.text(.proBenefitAdvancedPractice), subtitle: language.text(.proBenefitAdvancedPracticeDetail))
            ]),
            .init(id: "records", title: language.text(.history), items: [
                .init(id: "history", title: language.text(.proBenefitHistory), subtitle: history),
                .init(id: "statistics", title: language.text(.proBenefitStatistics), subtitle: language.text(.proBenefitStatisticsDetail))
            ])
        ]
    }

    static var premium: [Item] { groups.flatMap(\.items) }
}

/// Shared editorial presentation for the purchase and membership-status pages.
struct ProBenefitsSections: View {
    @Environment(\.cueLanguage) private var language
    let isUnlocked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxxl) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(language.text(.proBenefitHeading))
                    .font(.btProSection)
                    .foregroundStyle(Color("introLabWhite"))
                    .accessibilityAddTraits(.isHeader)
                Text(language.text(isUnlocked ? .proBenefitActive : .proBenefitOffer))
                    .font(.btProBody)
                    .foregroundStyle(Color("introLabMuted"))
            }
            .fixedSize(horizontal: false, vertical: true)
            ForEach(ProBenefits.groups(in: language)) { group in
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
                    Text(isUnlocked ? language.text(.proBenefitUnlocked) : "PRO")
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

struct ProBrandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.btProHeadline).foregroundStyle(CueBrand.deep)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 56)
            .background(CueBrand.champagne, in: Capsule())
            .opacity(configuration.isPressed ? 0.78 : 1)
    }
}

struct SubscriptionView: View {
    var initialProductID: String? = nil
    var handlesAccountConsent = false
    @Environment(\.cueLanguage) private var language
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @EnvironmentObject private var authState: AuthState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedProductID: String?
    @State private var showRestoreAlert = false
    @State private var restoreMessage: CueLanguage.Key = .proMissing
    @State private var showPurchaseErrorAlert = false
    @State private var showLogin = false
    @State private var pendingLoginUser: AppUser?

    @State private var purchaseMessage: CueLanguage.Key = .proFailed

    var body: some View {
        ProOffer(status: false, unlocked: subscriptionManager.isPremium,
                 subtitle: showsGuestRestrictions ? language.text(.loginAgeLocal) :
                    language.text(.offerUnlocks)) {
            topBar
        } account: {
            pricingSection
            legalSection
            #if DEBUG && targetEnvironment(simulator)
            simulatorUnlockSection
            #endif
        } footer: {
            VStack(spacing: 9) {
                subscribeButton
                if !showsGuestRestrictions, let selectedProduct,
                   subscriptionManager.canPurchase(productID: selectedProduct.id) {
                    Text(language.text(.offerNoRenewal))
                        .font(.caption).foregroundStyle(CueBrand.paper.opacity(0.75))
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .tint(Color.btOverviewDays)
        .task {
            if selectedProductID == nil { selectedProductID = initialProductID }
            if authState.hasLocalAccount {
                await subscriptionManager.checkEntitlements(coalescing: true, verifyLifetime: true)
            }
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
        .onChange(of: subscriptionManager.purchasedProductIDs) { _, ids in
            if showRestoreAlert, restoreMessage == .proRestoreUnresolved || restoreMessage == .proMissing,
               ids.contains(StoreKitService.lifetimeID) { showRestoreAlert = false }
        }
        .alert(language.text(.proRestore), isPresented: $showRestoreAlert) {
            Button(language.text(.syncNoticeOK)) {}
        } message: {
            Text(language.text(restoreMessage).replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
        }
        .alert(language.text(.proPurchaseState), isPresented: $showPurchaseErrorAlert) {
            Button(language.text(.syncNoticeOK)) {}
        } message: {
            Text(language.text(purchaseMessage).replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
        }
    }

    // For a restricted guest the existing actions open the local-practice
    // explanation. A previous decision to keep records local is independent.
    private var showsGuestRestrictions: Bool {
        !authState.hasLocalAccount && authState.localTrainingOnly
    }

    private var topBar: some View {
        HStack(spacing: Spacing.md) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.btProHeadline)
                    .foregroundStyle(CueBrand.paper)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(language.text(.tutorialClose))
            .accessibilityIdentifier("subscription.close")
            Spacer(minLength: Spacing.sm)
            Button {
                if authState.hasLocalAccount { Task { await handleRestore() } }
                else { showLogin = true }
            } label: {
                Text(language.text(showsGuestRestrictions ? .proRestoreLimits : .proRestore))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14).frame(minWidth: 44, minHeight: 44)
                    .background(.ultraThinMaterial, in: Capsule())
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .font(.btProCaption)
            .foregroundStyle(CueBrand.paper)
            .disabled(subscriptionManager.isLoading)
            .accessibilityIdentifier("subscription.restore")
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.sm)
    }

    private var pricingSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.profileLifetime))
                .font(.btProBody)
                .foregroundStyle(.btTextSecondary)
            if subscriptionManager.products.isEmpty {
                VStack(spacing: Spacing.sm) {
                    if subscriptionManager.isLoading {
                        ProgressView(language.text(.proLoading))
                            .tint(.btPrimary)
                    } else {
                        Text(productLoadingMessage)
                            .font(.btProCaption)
                            .foregroundStyle(.btTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            Task { await reloadProducts() }
                        } label: {
                            Text(language.text(.proReload)).frame(minHeight: 44).contentShape(Rectangle())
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
                    pricingCard(product, title: language.text(.profileLifetime), period: language.text(.proOnce))
                }
            }
            if subscriptionManager.needsLifetimeRecovery {
                Button(language.text(.gateRefresh)) {
                    Task { await subscriptionManager.checkEntitlements(verifyLifetime: true) }
                }
                .disabled(subscriptionManager.isRefreshingEntitlements || subscriptionManager.isTransacting)
                .accessibilityIdentifier("subscription.refreshLifetime")
            }
            if let message = subscriptionManager.ownershipKey {
                Text(language.text(message)).font(.btProCaption).foregroundStyle(.btTextSecondary)
            }
            if !authState.hasLocalAccount && !showsGuestRestrictions {
                Text(language.text(.proLoginHint))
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
        if subscriptionManager.needsLifetimeRecovery {
            Button { Task { await handleRestore() } } label: {
                Text(language.text(.proRestore))
                    .font(.btProHeadline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(ProBrandButtonStyle())
            .disabled(subscriptionManager.isTransacting)
            .accessibilityIdentifier("subscription.recoverLifetime")
        } else if authState.hasLocalAccount && !subscriptionManager.hasResolvedEntitlements {
            ProgressView(language.text(.gateChecking)).frame(minHeight: 52)
        } else if subscriptionManager.isLoading || (selectedProductID.map { !subscriptionManager.canPurchase(productID: $0) } ?? false) {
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
                if dynamicTypeSize.isAccessibilitySize, !showsGuestRestrictions, let product = selectedProduct {
                    // Keep StoreKit’s currency and amount together. The plan above
                    // shows the billing period. VoiceOver reads the full offer.
                    VStack(spacing: 0) {
                        Text(language.text(.proUnlockAction))
                        Text(product.displayPrice).font(.btProBody)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.xs)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(subscribeButtonText)
                } else {
                    subscribeButtonLabel.frame(maxWidth: .infinity)
                }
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
            Text(offerTitle)
                .accessibilityLabel(subscribeButtonText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var offerTitle: String {
        guard let product = selectedProduct,
              !showsGuestRestrictions, !subscriptionManager.isLoading,
              subscriptionManager.ownershipKey == nil, subscriptionManager.awaitingProductID == nil,
              subscriptionManager.canPurchase(productID: product.id) else { return subscribeButtonText }
        return language.text(.offerLifetime).replacingOccurrences(of: "{price}", with: product.displayPrice)
    }

    private var selectedProduct: Product? {
        subscriptionManager.products.first(where: { $0.id == selectedProductID })
    }

    private var subscribeButtonText: String {
        if subscriptionManager.ownershipKey != nil { return language.text(.proCheckAccount) }
        if subscriptionManager.awaitingProductID != nil { return language.text(.proWaiting) }
        if let id = selectedProductID, subscriptionManager.isPremium, !subscriptionManager.canPurchase(productID: id) { return language.text(.proOwned) }
        if subscriptionManager.isLoading {
            return selectedProduct == nil ? language.text(.proLoading) : language.text(.proProcessing)
        }
        guard let product = selectedProduct else {
            return language.text(.proReloadProduct)
        }
        if showsGuestRestrictions { return language.text(.proPurchaseLimits) }
        return language.text(.proPrice).replacingOccurrences(of: "{price}", with: product.displayPrice)
    }

    private var productLoadingMessage: String {
        language.text(subscriptionManager.productErrorKey ?? .proUnavailable)
    }

    @ViewBuilder
    private func legalLinks(_ terms: URL, _ privacy: URL) -> some View {
        Link(destination: terms) {
            Text(language.text(.proTerms)).frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityIdentifier("subscription.terms")
        Link(destination: privacy) {
            Text(language.text(.proPrivacy)).frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityIdentifier("subscription.privacy")
    }

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(language.text(.proPayment))
                .font(.btProCaption)
                .foregroundStyle(.btTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if subscriptionManager.awaitingProductID != nil {
                Text(language.text(.proWaitHint))
                    .font(.btProCaption).foregroundStyle(.btTextSecondary)
                if subscriptionManager.purchaseOutcome == .pending {
                    Button {
                        subscriptionManager.resetWaitingPurchaseAfterCancellation()
                    } label: {
                        Text(language.text(.proReselect)).frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint).font(.btProCaption)
                }
            }
            Text(language.text(.proAccounts).replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
                .font(.btProCaption).foregroundStyle(.btTextSecondary)
            Group {
                if let termsURL = AppConfig.termsURL, let privacyURL = AppConfig.privacyURL {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Spacing.lg) { legalLinks(termsURL, privacyURL) }
                            .fixedSize(horizontal: true, vertical: false)
                        VStack(alignment: .leading, spacing: 0) { legalLinks(termsURL, privacyURL) }
                    }
                } else {
                    Text(language.text(.proLegalPending)).foregroundStyle(.btTextSecondary)
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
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
                Text(language.text(.proSimFree))
            } else if ProcessInfo.processInfo.arguments.contains(SubscriptionManager.forcePremiumArgument) {
                Text(language.text(.proSimPro))
            } else if !authState.hasLocalAccount {
                if !showsGuestRestrictions { Text(language.text(.proSimLogin)) }
                Button { showLogin = true } label: {
                    Text(language.text(showsGuestRestrictions ? .profileLocalDetails : .proLogin))
                        .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .accessibilityIdentifier("subscription.simulatorLogin")
            } else if subscriptionManager.isPremium &&
                        (!subscriptionManager.isDebugPremiumPersisted || !subscriptionManager.purchasedProductIDs.isEmpty) {
                Text(language.text(.proSimOwned))
            } else {
                Button(subscriptionManager.isPremium ? language.text(.proSimLock) : language.text(.proSimUnlock)) {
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
        case .pending: purchaseMessage = .proPending
        case .confirming: purchaseMessage = .proConfirming
        case .sessionChanged: purchaseMessage = .proSwitched
        case .failed: purchaseMessage = subscriptionManager.transactionErrorKey ?? .proFailed
        }
        showPurchaseErrorAlert = true
    }

    private func handleRestore() async {
        guard let key = await subscriptionManager.restoreResult().noticeKey else { return }
        restoreMessage = key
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
