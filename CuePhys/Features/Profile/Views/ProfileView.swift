import SwiftUI
import SwiftData

struct ProfileView: View {
    @Environment(\.cueLanguage) private var language
    let ownerKey: String
    @EnvironmentObject private var authState: AuthState
    @Environment(AppRouter.self) private var router
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @EnvironmentObject private var avatarStore: AvatarStore
    @Environment(\.calendar) private var calendar
    @Environment(TrainingReadService.self) private var readService
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var reads = TrainingAnalyticsPageState()
    @State private var readClock = Date()
    @State private var readRefresh = 0
    private var readIsActive: Bool {
        router.selectedTab == .profile && router.profilePath.isEmpty && scenePhase == .active && authState.hasLocalAccount
    }
    private var readScope: TrainingReadScope {
        .init(ownerKey:ownerKey,now:calendar.startOfDay(for:readClock),calendar:calendar,contentVersion:"monthly-overview-v1")
    }
    private var readKey: String {
        "\(readScope)|\(readService.refreshKey)|\(readIsActive)|\(readRefresh)"
    }
    private var usableRead: TrainingAnalyticsRead.Cached? {
        guard let month = readScope.calendar.dateInterval(of: .month, for: readScope.now) else { return nil }
        return reads.visibleValue(service: readService, request: .init(scope: readScope,
            purpose: .monthlyOverview(start: month.start, end: month.end)))
    }
    private func retryReads() { readService.retry(); readRefresh += 1 }
    @StateObject private var profile: OwnerProfileStore
    @State private var showLoginSheet = false
    @State private var pendingLoginUser: AppUser?
    @State private var showSubscription = false

    init(ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.ownerKey = ownerKey
        _profile = StateObject(wrappedValue: OwnerProfileStore(ownerKey: ownerKey))

    }

    private let proCardDarkBG = Color(red: 0.11, green: 0.11, blue: 0.12)
    private let proCardSubtitle = Color.white.opacity(0.7)

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.profilePath) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: Spacing.lg) {
                        if authState.hasLocalAccount {
                            loggedInHeader
                            monthlyOverviewCard
                            if case .offlineAccount = authState.phase {
                                VStack(spacing: Spacing.sm) {
                                    Text(language.text(.profileOffline))
                                        .font(.btCaption).foregroundStyle(.btTextSecondary)
                                    Button {
                                        Task { await authState.retryBootstrap() }
                                    } label: {
                                        Text(language.text(.profileReconnect))
                                            .frame(minHeight: 44).contentShape(Rectangle())
                                    }
                                        .buttonStyle(.plain)
                                        .foregroundStyle(.tint)
                                        .font(.btCallout)
                                }
                            }
                        } else {
                            guestHeader
                            guestWarning
                            proPromotionCard
                        }

                        primaryMenuGroup
                        secondaryMenuGroup

                        if authState.hasLocalAccount || authState.canExitGuestMode {
                            logoutButton
                        }

                        Text(AppMetadata.versionDisplay(in: language))
                            .font(.btCaption)
                            .foregroundStyle(.btTextTertiary)
                            .padding(.top, Spacing.sm)
                            .padding(.bottom, 80)
                    }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.top, Spacing.sm)
                }
            }
            .background { BTBlueprintBackground(style: .profile).ignoresSafeArea() }
            .scrollContentBackground(.hidden)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { destination in
                switch destination {
                case "favorites":
                    FavoriteDrillsView(ownerKey: ownerKey)
                        .cueBackFromUntitledTab(language)
                case "personalInfo":
                    PersonalInfoView(ownerKey: ownerKey, profile: profile)
                        .cueBackFromUntitledTab(language)
                case "trainingGoal":
                    TrainingGoalView(ownerKey: ownerKey, profile: profile)
                        .cueBackFromUntitledTab(language)
                case "subscriptionStatus":
                    SubscriptionStatusView()
                        .cueBackFromUntitledTab(language)
                case "settings":
                    SettingsView()
                        .cueBackFromUntitledTab(language)
                case "dataManagement":
                    SettingsView(page: .data)
                        .cueBackFromUntitledTab(language)
                case "accountSecurity":
                    SettingsView(page: .account)
                        .cueBackFromUntitledTab(language)
                case "about":
                    AboutView()
                        .cueBackFromUntitledTab(language)
                default:
                    DrillDetailView(drillId: destination, ownerKey: ownerKey)
                }
            }
        }
        .sheet(isPresented: $showLoginSheet, onDismiss: {
            if let user = pendingLoginUser {
                pendingLoginUser = nil
                authState.login(user: user)
            }
        }) {
            LoginView(onAuthenticated: { pendingLoginUser = $0 })
        }
        .modifier(MembershipPresentation(isPresented: $showSubscription))
        .task(id:readKey) {
            guard readIsActive, let month = readScope.calendar.dateInterval(of:.month,for:readScope.now) else { return }
            _ = await reads.load(service:readService, request:.init(scope:readScope,
                purpose:.monthlyOverview(start:month.start,end:month.end)))
        }
        .onChange(of:scenePhase) { _, value in if value == .active { readClock = Date() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in readClock = Date() }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in readClock = Date(); readRefresh += 1 }
        .task(id: authState.currentUser) {
            profile.load(from: authState.currentUser)
            await avatarStore.load(user: authState.currentUser, ownerKey: ownerKey)
        }
    }

    // MARK: - Logged In Header

    private var loggedInHeader: some View {
        let name = profile.presentedName(for: authState.currentUser, in: language)
        return NavigationLink(value: "personalInfo") {
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack(spacing: Spacing.md) {
                    ProfileAvatarView(size: 56, gender: profile.gender)

                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(name)
                            .font(.btHeadline)
                            .foregroundStyle(.btText)
                            .lineLimit(1)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: Spacing.sm) { accountID; editProfileLabel }
                            VStack(alignment: .leading, spacing: Spacing.xs) { accountID; editProfileLabel }
                        }
                    }
                    Spacer(minLength: Spacing.sm)
                    BTProfileGameBall(sport: profile.preferredSport, isPremium: subscriptionManager.isPremium)
                }

            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.lg)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile.accountHeader")
        .accessibilityLabel(language.text(.profileOpenInfo).replacingOccurrences(of: "{name}", with: name))
        .accessibilityValue(subscriptionManager.isPremium ? language.text(.profilePro) : language.text(.profileFree))
    }

    private var accountID: some View {
        Text("ID: \(OwnerProfileStore.shortID(authState.currentUser))")
            .font(.btCaption).foregroundStyle(.btTextTertiary).fixedSize()
            .accessibilityIdentifier("profile.accountID")
    }

    private var editProfileLabel: some View {
        HStack(spacing: Spacing.xs) {
            Text(language.text(.profileEditInfo)).font(.btCaption)
            Image(systemName: BTIcon.chevronRight).font(.btMicro)
        }
        .foregroundStyle(.btTextSecondary).fixedSize()
        .accessibilityIdentifier("profile.editInfo")
    }

    // MARK: - Monthly Overview

    private var monthlyOverviewCard: some View {
        VStack(spacing:Spacing.sm) {
            if case .monthly(let result) = usableRead {
                ProfileMonthlyOverviewCard(trainingDays:result.value.activityDays,
                    durationMinutes:result.value.durationMinutes,longestStreak:result.value.longestStreak)
                    .accessibilityElement(children:.contain)
                    .accessibilityIdentifier("profile.monthly.ready")
            } else if reads.errorMessage == nil && !readService.preparationFailed {
                ProgressView().frame(maxWidth:.infinity,minHeight:100)
            }
            TrainingReadStatus(isPending:false,
                failed:readService.preparationFailed || reads.errorMessage != nil,hasUsableContent:usableRead != nil,retry:retryReads)
        }
    }

    // MARK: - Guest Header

    private var guestHeader: some View {
        let nickname = profile.nickname(for: authState.currentUser)
        let title = nickname ?? language.text(.profileLocalGuest)
        let detail = language.text(authState.localTrainingOnly ? .profileLocalDetails : .loginTap)
        return Button { showLoginSheet = true } label: {
            HStack(spacing: Spacing.md) {
                ProfileAvatarView(size: 56, gender: profile.gender)

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(title)
                        .font(.btHeadline)
                        .foregroundStyle(.btText)
                    Text(detail)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.btPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: Spacing.sm)
                BTProfileGameBall(sport: profile.preferredSport, isPremium: subscriptionManager.isPremium)

                Image(systemName: BTIcon.chevronRight)
                    .font(.btFootnote)
                    .foregroundStyle(.btTextSecondary)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.lg)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile.login")
        .accessibilityLabel("\(title), \(detail)")
    }

    private var guestWarning: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Image(systemName: BTIcon.warningTriangle)
                .font(.btHeadline)
                .foregroundStyle(.btWarning)

            Text(language.text(authState.guestSyncRestriction ?? .profileGuestWarning))
                .font(.btFootnote)
                .foregroundStyle(.btText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.lg)
        .background(Color.btWarning.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(
            RoundedRectangle(cornerRadius: BTRadius.md)
                .stroke(Color.btWarning.opacity(0.32), lineWidth: 1)
        )
    }

    private var proPromotionCard: some View {
        let restricted = authState.localTrainingOnly
        return Button(action: { showSubscription = true }) {
            HStack {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text(restricted ? language.text(.profileBenefits) :
                         language.text(.profileUnlock).replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
                        .font(.btHeadline).fontWeight(.bold)
                        .foregroundStyle(.white)
                    Text(language.text(.profilePromo))
                        .font(.btCaption)
                        .foregroundStyle(proCardSubtitle)
                    HStack(spacing: Spacing.xs) {
                        Text(language.text(.profileMore))
                            .font(.btFootnote).fontWeight(.medium)
                            .foregroundStyle(.btPremiumOnDark)
                        Image(systemName: BTIcon.chevronRight)
                            .font(.btMicro).fontWeight(.semibold)
                            .foregroundStyle(.btPremiumOnDark)
                    }
                    .padding(.top, 2)
                }

                Spacer()

                ZStack {
                    Circle()
                        .fill(Color.btPremiumSurface.opacity(0.22))
                        .frame(width: 56, height: 56)
                    BTProfileCrown(width: 44)
                }
            }
            .padding(Spacing.xl)
            .background(proCardDarkBG)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile.proPromotion")
    }

    // MARK: - Primary Menu Group

    private var primaryMenuGroup: some View {
        VStack(spacing: 0) {
            NavigationLink(value: "favorites") {
                ProfileMenuRow(
                    icon: BTIcon.heartFilled,
                    foregroundColor: .btFavorite,
                    title: language.text(.profileFavorites)
                )
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 56)

            NavigationLink(value: "personalInfo") {
                ProfileMenuRow(
                    icon: BTIcon.personOutline,
                    foregroundColor: .btProfileInformation,
                    title: language.text(.profileTitle),
                    detail: profile.personalInfoSummary(in: language)
                )
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 56)

            NavigationLink(value: "trainingGoal") {
                ProfileMenuRow(
                    icon: BTIcon.target,
                    foregroundColor: .btPrimary,
                    title: language.text(.profileGoals),
                    detail: language.countText(profile.weeklyGoalDays == 1 ? .profileWeeklyOne : .profileWeeklyMany, profile.weeklyGoalDays)
                )
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 56)

            subscriptionRow
        }
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    @ViewBuilder
    private var subscriptionRow: some View {
        if subscriptionManager.isPremium {
            NavigationLink(value: "subscriptionStatus") {
                ProfileMenuRow(
                    icon: BTIcon.crownOutline,
                    foregroundColor: .btPremiumForeground,
                    title: subscriptionManager.purchasedProductIDs.contains(StoreKitService.lifetimeID)
                        ? language.text(.profileBenefits) : language.text(.profileManage),
                    detail: subscriptionManager.entitlementStatusLabel(in: language),
                    detailColor: .btTextSecondary
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile.subscription")
        } else {
            Button { showSubscription = true } label: {
                ProfileMenuRow(
                    icon: BTIcon.crownOutline,
                    foregroundColor: .btPremiumForeground,
                    title: language.text(.profileLifetime),
                    detail: language.text(membershipAction),
                    detailColor: .btPremiumForeground
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile.subscription")
        }
    }

    private var membershipAction: CueLanguage.Key {
        if authState.guestSyncRestriction == .loginAgeLocal { return .profileMore }
        if subscriptionManager.needsLifetimeRecovery { return .proRestore }
        if subscriptionManager.ownershipKey != nil { return .proCheckAccount }
        if authState.hasLocalAccount && !subscriptionManager.hasResolvedEntitlements { return .gateChecking }
        return .profileUpgrade
    }

    // MARK: - Secondary Menu Group

    private var secondaryMenuGroup: some View {
        VStack(spacing: 0) {
            NavigationLink(value: "settings") {
                ProfileMenuRow(
                    icon: BTIcon.gearOutline,
                    foregroundColor: .btProfileSettings,
                    title: language.text(.general)
                )
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 56)

            NavigationLink(value: "dataManagement") {
                ProfileMenuRow(icon: BTIcon.externalDrive, foregroundColor: .btProfileInformation, title: language.text(.syncDataManagement))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile.dataManagement")

            if authState.isLoggedIn {
                Divider().padding(.leading, 56)
                NavigationLink(value: "accountSecurity") {
                    ProfileMenuRow(icon: BTIcon.lockShield, foregroundColor: .btProfileSecurity, title: language.text(.accountSecurity))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile.accountSecurity")
            }

            Divider().padding(.leading, 56)

            NavigationLink(value: "about") {
                ProfileMenuRow(
                    icon: BTIcon.infoPlain,
                    foregroundColor: .btProfileAbout,
                    title: language.text(.profileAbout)
                )
            }
            .buttonStyle(.plain)
        }
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    // MARK: - Logout

    private var logoutButton: some View {
        let account = authState.hasLocalAccount
        return Button {
            if account {
                Task { await authState.logout() }
            } else {
                authState.exitGuestMode()
            }
        } label: {
            Text(language.text(account ? .profileSignOut : .guestExit))
                .font(account ? .btHeadline : .headline)
                .foregroundStyle(account ? Color.btDestructive : Color.btPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.md)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(account ? "profile.logout" : "profile.exitGuest")
    }
}

struct ProfileMonthlyOverviewCard: View {
    @Environment(\.cueLanguage) private var language
    let trainingDays: Int
    let durationMinutes: Int
    let longestStreak: Int
    @Environment(\.colorScheme) private var colorScheme

    private var durationValue: Text {
        let hours = max(0, durationMinutes) / 60
        let minutes = max(0, durationMinutes) % 60
        let hr = unit(" " + language.text(.profileHourUnit))
        let min = unit(" " + language.text(.profileMinuteUnit))
        if hours == 0 { return number(minutes) + min }
        if minutes == 0 { return number(hours) + hr }
        return number(hours) + hr + unit(" ") + number(minutes) + min
    }

    private func days(_ count: Int) -> Text {
        number(count) + unit(" " + language.text(count == 1 ? .profileDayUnit : .profileDaysUnit))
    }

    private func spokenDays(_ count: Int) -> String {
        language.homeDays(count).replacingOccurrences(of: " ", with: language == .english ? " " : "")
    }

    static func spokenDuration(_ total: Int, in language: CueLanguage) -> String {
        let hours = max(0, total) / 60
        let minutes = max(0, total) % 60
        let h = language.countText(hours == 1 ? .profileHourOne : .profileHourMany, hours)
        let m = language.countText(minutes == 1 ? .profileMinuteOne : .profileMinuteMany, minutes)
        if hours == 0 { return m }
        if minutes == 0 { return h }
        return h + (language == .english ? " " : "") + m
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Label(language.text(.profileMonth), systemImage: BTIcon.calendar)
                .font(.btFootnote.weight(.semibold))
                .foregroundStyle(.btTextSecondary)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.sm) { metrics(compact: false) }
                VStack(spacing: Spacing.sm) { metrics(compact: true) }
            }
            Text(language.text(.profileIncludes))
                .font(.btCaption2)
                .foregroundStyle(.btTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.lg)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    @ViewBuilder private func metrics(compact: Bool) -> some View {
        statColumn(value: days(trainingDays), label: language.text(.profileDays),
                   spokenValue: spokenDays(trainingDays), identifier: "trainingDays", color: .btOverviewDays, compact: compact)
        statColumn(value: durationValue, label: language.text(.profileDuration), spokenValue: Self.spokenDuration(durationMinutes, in: language),
                   identifier: "duration", color: .btOverviewDuration, compact: compact)
        statColumn(value: days(longestStreak), label: language.text(.profileStreak),
                   spokenValue: language.text(.profileLongest).replacingOccurrences(of: "{days}", with: spokenDays(longestStreak)), identifier: "longestStreak",
                   color: .btOverviewStreak, compact: compact)
    }

    private func number(_ value: Int) -> Text {
        Text("\(value)").font(.btTitle).monospacedDigit()
    }

    private func unit(_ value: String) -> Text {
        Text(value).font(.btCaption)
    }

    private func statColumn(value: Text, label: String, spokenValue: String,
                            identifier: String, color: Color, compact: Bool) -> some View {
        Group {
            if compact {
                HStack(spacing: Spacing.md) {
                    Text(label).font(.btCaption).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: Spacing.sm)
                    value.fixedSize(horizontal: true, vertical: false)
                }
            } else {
                VStack(spacing: Spacing.sm) {
                    value.fixedSize(horizontal: true, vertical: false)
                    Text(label).font(.btCaption).fixedSize()
                }
            }
        }
        .foregroundStyle(color)
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.md)
        .frame(maxWidth: .infinity)
        .background(color.opacity(colorScheme == .dark ? 0.16 : 0.08),
                    in: RoundedRectangle(cornerRadius: BTRadius.sm))
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("profile.monthlyOverview.\(identifier)")
        .accessibilityLabel(label + (language == .english ? ", " : "，") + spokenValue)
    }
}

// MARK: - Profile Menu Row

private struct ProfileMenuRow: View {
    let icon: String
    let foregroundColor: Color
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    var detail: String? = nil
    var detailColor: Color = .btTextSecondary

    private var rowTitle: some View {
        Text(title).font(.btCallout).foregroundStyle(.btText)
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            BTIconBadge(
                systemName: icon,
                size: 32,
                weight: .medium,
                foregroundColor: foregroundColor,
                backgroundColor: foregroundColor.opacity(colorScheme == .dark ? 0.18 : 0.10)
            )
            .frame(width: 40)
            .accessibilityHidden(true)

            if let detail {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.sm) {
                        rowTitle.fixedSize()
                        Spacer(minLength: 0)
                        Text(detail).font(.btCaption).foregroundStyle(detailColor).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        rowTitle
                        Text(detail).font(.btCaption).foregroundStyle(detailColor)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                rowTitle.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            Image(systemName: BTIcon.chevronRight)
                .font(.btCaption).fontWeight(.medium)
                .foregroundStyle(.btTextTertiary)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .contentShape(Rectangle())
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Guest") {
    ProfileView()
        .environmentObject(AuthState())
                .environmentObject(SubscriptionManager.shared)
        .environmentObject(AvatarStore.shared)
        .trainingReadPreview(tab:.profile)
}

#Preview("Logged In") {
    let state = AuthState()
    state.login(user: AppUser(id: "2086753", provider: .apple, displayName: "台球小王子"))
    return ProfileView()
        .environmentObject(state)
                .environmentObject(SubscriptionManager.shared)
        .environmentObject(AvatarStore.shared)
        .trainingReadPreview(tab:.profile)
}

#Preview("Guest Dark") {
    ProfileView()
        .environmentObject(AuthState())
                .environmentObject(SubscriptionManager.shared)
        .environmentObject(AvatarStore.shared)
        .trainingReadPreview(tab:.profile)
        .preferredColorScheme(.dark)
}

#Preview("Logged In Dark") {
    let state = AuthState()
    state.login(user: AppUser(id: "2086753", provider: .apple, displayName: "台球小王子"))
    return ProfileView()
        .environmentObject(state)
                .environmentObject(SubscriptionManager.shared)
        .environmentObject(AvatarStore.shared)
        .trainingReadPreview(tab:.profile)
        .preferredColorScheme(.dark)
}
#endif
