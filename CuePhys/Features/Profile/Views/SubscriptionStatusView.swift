import SwiftUI

private struct ProBrandSurfaceVisibilityKey: EnvironmentKey {
    static let defaultValue: (Bool) -> Void = { _ in }
}

extension EnvironmentValues {
    var proBrandSurfaceVisibility: (Bool) -> Void {
        get { self[ProBrandSurfaceVisibilityKey.self] }
        set { self[ProBrandSurfaceVisibilityKey.self] = newValue }
    }
}

/// Reports navigation appearance before animation, including cancelled edge swipes.
private struct ProBrandAppearanceLifecycle: UIViewControllerRepresentable {
    var onVisibilityChange: (Bool) -> Void

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.onVisibilityChange = onVisibilityChange
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onVisibilityChange = onVisibilityChange
    }

    final class Controller: UIViewController {
        var onVisibilityChange: (Bool) -> Void = { _ in }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            onVisibilityChange(true)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            onVisibilityChange(false)
            transitionCoordinator?.animate(alongsideTransition: nil) { [weak self] context in
                if context.isCancelled { self?.onVisibilityChange(true) }
            }
        }
    }
}

struct SubscriptionStatusView: View {
    @Environment(\.cueLanguage) private var language
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.proBrandSurfaceVisibility) private var setBrandSurfaceVisible
    @State private var showRestoreAlert = false
    @State private var showUpgrade = false
    @State private var restoreMessage: CueLanguage.Key = .proMissing

    var body: some View {
        ProOffer(status: true, unlocked: subscriptionManager.isPremium,
                 subtitle: language.text(subscriptionManager.isPremium ? .proUnlocked : .proLocked)) {
            EmptyView()
        } account: {
            statusCard
            actionsSection
        } footer: {
            EmptyView()
        }
        .environment(\.colorScheme, .dark)
        // RootView owns the temporary host appearance. A second preference here
        // would keep a system-following host dark until the pop finishes.
        .tint(Color.btOverviewDays)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(CueBrand.deep, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationTitle(subscriptionManager.purchasedProductIDs.contains(StoreKitService.lifetimeID) ? language.text(.profileBenefits) : language.text(.profileManage))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .background {
            ProBrandAppearanceLifecycle(onVisibilityChange: setBrandSurfaceVisible)
                .frame(width: 0, height: 0)
        }
        .modifier(MembershipPresentation(isPresented: $showUpgrade))
        .task { await subscriptionManager.checkEntitlements(coalescing: true, verifyLifetime: true) }
        .onChange(of: subscriptionManager.purchasedProductIDs) { _, ids in
            if showRestoreAlert, restoreMessage == .proRestoreUnresolved || restoreMessage == .proMissing,
               ids.contains(StoreKitService.lifetimeID) { showRestoreAlert = false }
        }
        .alert(language.text(.proRestore), isPresented: $showRestoreAlert) {
            Button(language.text(.syncNoticeOK)) {}
        } message: {
            Text(language.text(restoreMessage).replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
        }
    }

    // MARK: - Status Card

    private var statusCard: some View {
        VStack(spacing: Spacing.sm) {
            VStack(spacing: Spacing.sm) {
                Text(subscriptionTypeLabel).font(.btProHeadline)
                    .foregroundStyle(Color.btPremiumOnDark)
                Text(expiryLabel).font(.btProBody)
                    .foregroundStyle(Color("introLabMuted"))
            }
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, Spacing.lg)
    }

    // MARK: - Actions

    private var actionsSection: some View {
        VStack(spacing: Spacing.sm) {
            if !subscriptionManager.purchasedProductIDs.isDisjoint(with: [StoreKitService.monthlyID, StoreKitService.yearlyID]) {
                Button {
                    if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    HStack {
                        Image(systemName: "creditcard")
                            .font(.btProBody)
                        Text(language.text(.proManage))
                            .font(.btProBody.weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(Color.btOverviewDays)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.md)
                    .frame(minHeight: 44)
                    .background(Color.btOverviewDays.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("subscription.manage")
            }

            if let message = subscriptionManager.ownershipKey {
                Text(language.text(message)).font(.btProCaption).foregroundStyle(.btTextSecondary)
            } else if subscriptionManager.needsLifetimeRecovery {
                Button(language.text(.gateRefresh)) {
                    Task { await subscriptionManager.checkEntitlements(verifyLifetime: true) }
                }
                .disabled(subscriptionManager.isRefreshingEntitlements)
            } else if subscriptionManager.isPremium && subscriptionManager.canPurchase(productID: StoreKitService.lifetimeID) {
                Button { showUpgrade = true } label: {
                    HStack(spacing: Spacing.sm) {
                        BTProfileCrown(width: 32)
                        Text(language.text(.proUpgrade)).fixedSize(horizontal: false, vertical: true)
                    }
                }
                    .buttonStyle(ProBrandButtonStyle())
                    .accessibilityIdentifier("subscription.upgradeLifetime")
            }
            Button {
                Task { await handleRestore() }
            } label: {
                Group {
                    if subscriptionManager.isLoading {
                        ProgressView()
                            .tint(.btTextSecondary)
                    } else {
                        Text(language.text(.proRestore))
                            .font(.btProBody)
                            .foregroundStyle(.btTextSecondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(language.text(.proRestore))
            .accessibilityIdentifier("subscription.statusRestore")
            .disabled(subscriptionManager.isLoading)
        }
    }

    // MARK: - Computed

    private var subscriptionTypeLabel: String {
        let ids = subscriptionManager.purchasedProductIDs
        if ids.contains(StoreKitService.lifetimeID) { return language.text(.proLifetime) }
        if ids.contains(StoreKitService.yearlyID)   { return language.text(.proAnnual) }
        if ids.contains(StoreKitService.monthlyID)   { return language.text(.proMonthly) }
        return language.text(.proMember)
    }

    private var expiryLabel: String {
        if subscriptionManager.needsLifetimeRecovery && !subscriptionManager.isPremium {
            return language.text(.gateRestore)
        }
        let ids = subscriptionManager.purchasedProductIDs
        if ids.contains(StoreKitService.lifetimeID) { return language.text(.profileActiveForever) }
        return subscriptionManager.entitlementStatusLabel(in: language)
    }

    // MARK: - Actions

    private func handleRestore() async {
        guard let key = await subscriptionManager.restoreResult().noticeKey else { return }
        restoreMessage = key
        showRestoreAlert = true
    }
}

#Preview("Subscription Status") {
    NavigationStack {
        SubscriptionStatusView()
            .environmentObject(SubscriptionManager.shared)
    }
}

#Preview("Subscription Status Dark") {
    NavigationStack {
        SubscriptionStatusView()
            .environmentObject(SubscriptionManager.shared)
    }
    .preferredColorScheme(.dark)
}
