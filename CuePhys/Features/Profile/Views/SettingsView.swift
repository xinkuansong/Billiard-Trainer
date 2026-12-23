import SwiftUI

extension AuthState {
    /// A past choice to keep guest data local can outlast the sign-in restriction.
    var guestSyncRestriction: CueLanguage.Key? {
        guard isAnonymous else { return nil }
        if localTrainingOnly { return .loginAgeLocal }
        return canImportGuestData ? nil : .syncGuestLocalOnly
    }
}

struct SettingsView: View {
    enum Page: String {
        case general = "通用设置"
        case data = "数据管理"
        case account = "账号安全"
    }

    let page: Page
    @Environment(\.cueLanguage) private var language

    init(page: Page = .general) {
        self.page = page
    }

    @ObservedObject private var prefs = UserPreferences.shared
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    @State private var transparencyDraft = 0.5
    @State private var editingTransparency = false
    @State private var bindingMethod: MobileLoginMethod?
    @State private var wechat: WeChatLoginAvailability = .unconfigured
    @Environment(\.scenePhase) private var scenePhase
    @State private var bindingTask: Task<Void, Never>?
    @State private var bindingError: MobileAccountNotice?
    @EnvironmentObject private var authState: AuthState
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @EnvironmentObject private var ownerContext: CurrentOwnerContext
    @EnvironmentObject private var dataCoordinator: AccountDataCoordinator
    @EnvironmentObject private var avatarStore: AvatarStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showDeleteConfirmation = false
    @State private var isDeletingAccount = false
    @State private var showDeleteErrorAlert = false
    @State private var showClearCacheConfirmation = false
    @State private var cacheSize: String?

    var body: some View {
        ZStack {
            Color.btBG.ignoresSafeArea()

            ScrollView {
                VStack(spacing: Spacing.lg) {
                    switch page {
                    case .general:
                        displaySection
                        soundSection
                        equipmentSection
                        practiceDisplaySection
                        trainingAidSection
                        dailyClearanceSection
                        #if DEBUG && targetEnvironment(simulator)
                        simulatorDebugSection
                        #endif
                    case .data:
                        dataSection
                    case .account:
                        if authState.isLoggedIn {
                            accountSection
                        }
                    }
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.xxxl)
            }
            .accessibilityIdentifier(page == .general ? "settings.content" : page == .data ? "settings.data.content" : "settings.account.content")
            .accessibilityValue(language.text(colorScheme == .dark ? .dark : .light))
        }
        .navigationTitle(pageTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task {
            if page == .data { cacheSize = calculateCacheSize() }
            transparencyDraft = tablePreferences.general[.transparency]
        }
        .onChange(of: tablePreferences.revision) { _, _ in
            if !editingTransparency { transparencyDraft = tablePreferences.general[.transparency] }
        }
        .toolbar {
            if page == .general {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Section(language.text(.settingsApplySection)) {
                            ForEach(TablePreferenceField.allCases, id: \.self) { field in
                                Button(language.text(field.settingKey) + " · " + preferenceLabel(field)) {
                                    applyPreference(field, tablePreferences.general[field])
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel(language.text(.settingsApply))
                    .accessibilityIdentifier("settings.reapply")
                }
            }
        }
        // F-OV-02: destructive clear/delete → confirmationDialog (cancel first).
        .onDisappear { bindingTask?.cancel() }
        .confirmationDialog(
            language.text(.syncClearCache),
            isPresented: $showClearCacheConfirmation,
            titleVisibility: .visible
        ) {
            Button(language.text(.accountCancel), role: .cancel) {}
            Button(language.text(.syncClearConfirm), role: .destructive) { clearCache() }
        } message: {
            Text(language.text(.syncClearWarning).replacingOccurrences(of: "{size}", with: cacheDetail))
        }
        .confirmationDialog(
            language.text(.accountDelete),
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button(language.text(.accountCancel), role: .cancel) {}
            Button(language.text(.accountDeleteConfirm), role: .destructive) { deleteAccount() }
        } message: {
            Text(language.text(.accountDeleteWarning))
        }
        .alert(language.text(.accountDeleteFailed), isPresented: Binding(
            get: { showDeleteErrorAlert },
            set: { if !$0 { dismissDeleteError() } }
        )) {
            Button(language.text(.accountRetry)) { deleteAccount() }
            Button(language.text(.accountCancel), role: .cancel) { dismissDeleteError() }
        } message: {
            Text(language.text(.accountDeleteRetry))
        }
        .overlay {
            if isDeletingAccount {
                ZStack {
                    Color.black.opacity(0.25).ignoresSafeArea()
                    VStack(spacing: Spacing.md) {
                        ProgressView()
                            .tint(.btPrimary)
                        Text(language.text(.accountDeleting))
                            .font(.btCallout)
                            .foregroundStyle(.btText)
                    }
                    .padding(Spacing.xxl)
                    .background(Color.btBGSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                }
                .allowsHitTesting(true)
            }
        }
    }

    private var cacheDetail: String { cacheSize ?? language.text(.syncCacheCalculating) }

    private var pageTitle: String {
        switch page {
        case .general: language.text(.general)
        case .account: language.text(.accountSecurity)
        case .data: language.text(.syncDataManagement)
        }
    }

    // MARK: - Appearance

    private var displaySection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            sectionHeading(language.text(.display))
            VStack(alignment: .leading, spacing: 0) {
                #if DEBUG
                NavigationLink {
                    CueLanguageSettingsView()
                } label: {
                    HStack(spacing: Spacing.sm) {
                        Image(systemName: "globe").foregroundStyle(.btPrimary)
                        Text(language.text(.language)).foregroundStyle(.btText)
                        Spacer()
                        Text(language.nativeName).foregroundStyle(.btTextSecondary)
                        Image(systemName: "chevron.right").foregroundStyle(.btTextSecondary)
                            .accessibilityHidden(true)
                    }
                    .font(.btBody)
                    .padding(Spacing.lg)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.language")
                equipmentDivider
                #endif
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text(language.text(.appearance)).font(.btBody).foregroundStyle(.btText)
                    BTTogglePillGroup(options: AppearanceMode.allCases,
                                      selected: $prefs.appearanceMode) { mode in
                        switch mode {
                        case .system: language.text(.automatic)
                        case .light: language.text(.light)
                        case .dark: language.text(.dark)
                        }
                    }
                }
                .padding(Spacing.lg)
                equipmentDivider
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text(language.text(.frameRate)).font(.btBody).foregroundStyle(.btText)
                    BTTogglePillGroup(options: RenderFrameRate.allCases,
                                      selected: $prefs.renderFrameRate,
                                      disabledOptions: Set(RenderFrameRate.allCases.filter { !$0.isSelectable })) {
                        language.frameRate($0.rawValue)
                    }
                        .accessibilityIdentifier("settings.frameRate")
                    Text(language.text(.frameHelp))
                        .font(.btFootnote)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Spacing.lg)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.btSettingsSection)
            .foregroundStyle(.btTextSecondary)
            .padding(.leading, Spacing.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private var equipmentSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            sectionHeading(language.text(.styleEquipment))
            VStack(spacing: 0) {
                equipmentLink(language.text(.styleRoom), value: prefs.roomStyle.displayName(in: language),
                              identifier: "settings.roomStyle") { RoomStyleSelectionView() }
                equipmentDivider
                equipmentLink(language.text(.styleTable), value: prefs.tableStyle.displayName(in: language),
                              identifier: "settings.tableStyle") { TableStyleSelectionView() }
                equipmentDivider
                equipmentLink(language.text(.styleCloth), value: prefs.clothColor.displayName(in: language),
                              identifier: "settings.clothColor") { ClothColorSelectionView() }
                equipmentDivider
                equipmentLink(language.text(.styleBall), value: prefs.ballStickerStyle.displayName(in: language),
                              identifier: "settings.ballSticker.open") { BallStickerSettingsView() }
                equipmentDivider
                equipmentLink(language.text(.styleCue), value: prefs.cueStyle.displayName(in: language),
                              identifier: "settings.cueStyle.open") { CueStyleSettingsView() }
                equipmentDivider
                equipmentLink(language.text(.styleBreakCue), value: prefs.breakCueStyle.displayName(in: language),
                              identifier: "settings.breakCueStyle.open") { BreakCueStyleSettingsView() }
            }
            .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    private var equipmentDivider: some View { Divider().padding(.leading, Spacing.lg) }

    private func equipmentLink<Destination: View>(_ title: String, value: String,
                                                   identifier: String,
                                                   @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: Spacing.md) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.md) {
                        Text(title).font(.btSettingsTitle).foregroundStyle(.btText).fixedSize()
                        Spacer(minLength: Spacing.sm)
                        Text(value).font(.btSettingsValue).foregroundStyle(.btTextSecondary).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(title).font(.btSettingsTitle).foregroundStyle(.btText)
                        Text(value).font(.btSettingsValue).foregroundStyle(.btTextSecondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.right").font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                    .accessibilityHidden(true)
            }
            .padding(Spacing.lg).frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - Sound

    private var soundSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.settingsSound))
                .accessibilityIdentifier("settings.sound")
                .font(.btSettingsSection)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(spacing: 0) {
                Toggle(isOn: $prefs.backgroundMusicEnabled) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(language.text(.settingsMusic))
                            .font(.btSettingsTitle)
                            .foregroundStyle(.btText)
                        Text(language.text(.settingsMusicHint))
                            .font(.btSettingsFootnote)
                            .foregroundStyle(.btTextSecondary)
                    }
                }
                .tint(.btPrimary)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .accessibilityIdentifier("settings.backgroundMusic")

                Divider().padding(.leading, Spacing.lg)

                Toggle(isOn: $prefs.soundEffectsEnabled) {
                    Text(language.text(.settingsShotSound))
                        .font(.btSettingsTitle)
                        .foregroundStyle(.btText)
                }
                .tint(.btPrimary)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .accessibilityIdentifier("settings.shotSoundEffects")
            }
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    // MARK: - Training Aids

    private var dailyClearanceSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.homeRunout))
                .font(.btSettingsSection)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.sm) {
                        gameTitle.fixedSize()
                        Spacer(minLength: 0)
                        gamePicker.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        gameTitle
                        gamePicker
                    }
                }

                Text(language.text(.settingsGameHint))
                    .font(.btSettingsDetail)
                    .foregroundStyle(.btTextTertiary)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    private var gameTitle: some View {
        Label(language.text(.settingsGame), systemImage: "circle.grid.3x3.fill")
            .font(.btSettingsTitle)
            .foregroundStyle(.btText)
    }

    private var gamePicker: some View {
        Picker(language.text(.settingsGame), selection: Binding(
            get: { prefs.dailyClearanceGame },
            set: { prefs.selectDailyClearanceGame($0) }
        )) {
            ForEach(DailyClearanceGame.allCases) { game in
                Text(game.displayName(in: language)).tag(game)
            }
        }
        .pickerStyle(.menu)
        .tint(.btPrimary)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityIdentifier("settings.dailyClearanceGame")
    }

    private func applyPreference(_ field: TablePreferenceField, _ value: Double) {
        tablePreferences.apply(field, value: value)
    }

    private func generalToggle(_ field: TablePreferenceField) -> Binding<Bool> {
        Binding(get: { tablePreferences.general.enabled(field) },
                set: { applyPreference(field, $0 ? 1 : 0) })
    }

    private func preferenceLabel(_ field: TablePreferenceField) -> String {
        let values = tablePreferences.general
        switch field {
        case .view3D: return values.enabled(field) ? "3D" : "2D"
        case .transparency: return "\(Int((values[field] * 100).rounded()))%"
        case .trajectory: return language.text(values.trajectoryDetail.settingKey)
        default: return language.text(values.enabled(field) ? .settingsOn : .settingsOff)
        }
    }

    private var practiceDisplaySection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            sectionHeading(language.text(.settingsDisplay))
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack {
                    Text(language.text(.settingsView)).font(.btSettingsTitle)
                    Spacer()
                    BTTogglePillGroup(options: [false, true], selected: generalToggle(.view3D)) { $0 ? "3D" : "2D" }
                }
                .accessibilityIdentifier("settings.defaultView")
                Divider()
                Toggle(language.text(.settingsGrid), isOn: generalToggle(.grid)).accessibilityIdentifier("settings.grid")
                Divider()
                Toggle(language.text(.settingsCloseup), isOn: generalToggle(.closeup)).accessibilityIdentifier("settings.closeup")
                Divider()
                HStack {
                    Text(language.text(.settingsOpacity))
                    Spacer()
                    Text("\(Int((transparencyDraft * 100).rounded()))%").monospacedDigit()
                }
                Slider(value: $transparencyDraft, in: 0...1, onEditingChanged: { editing in
                    editingTransparency = editing
                    if !editing { applyPreference(.transparency, transparencyDraft) }
                }).accessibilityLabel(language.text(.settingsOpacity)).accessibilityIdentifier("settings.transparency")
                Divider()
                Menu {
                    ForEach(TrajectoryDetail.allCases, id: \.rawValue) { detail in
                        Button { applyPreference(.trajectory, Double(detail.rawValue)) } label: {
                            Label(language.text(detail.settingKey), systemImage: detail == tablePreferences.general.trajectoryDetail
                                ? BTIcon.checkmarkSquare : BTIcon.square)
                        }
                    }
                } label: {
                    HStack {
                        SettingsLabelPair(
                            title: language.text(.settingsPaths),
                            detail: language.text(tablePreferences.general.trajectoryDetail.settingKey)
                        )
                        Image(systemName: "chevron.up.chevron.down")
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("settings.trajectory")
                Divider()
                Toggle(language.text(.settings3DPaths), isOn: generalToggle(.shows3DTrajectory)).accessibilityIdentifier("settings.trajectory3D")
                Divider()
                Toggle(language.text(.styleShowSights), isOn: $prefs.showsTableSights)
                    .accessibilityIdentifier("settings.tableSights")
            }
            .font(.btSettingsTitle).foregroundStyle(.btText).tint(.btPrimary)
            .padding(Spacing.lg).background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    private var trainingAidSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            sectionHeading(language.text(.settingsAids))
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Toggle(language.text(.settingsShowSeparation), isOn: generalToggle(.separation))
                    Text(language.text(.settingsSeparationHint))
                        .font(.btSettingsDetail)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Spacing.lg)
                equipmentDivider
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Toggle(language.text(.settingsRehearsal), isOn: generalToggle(.rehearsal))
                        .accessibilityIdentifier("settings.cueRehearsal")
                    Text(language.text(.settingsRehearsalHint))
                        .font(.btSettingsDetail)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Spacing.lg)
            }
            .font(.btSettingsTitle).foregroundStyle(.btText).tint(.btPrimary)
            .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    private var simulatorDebugSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.settingsDeveloper))
                .font(.btSettingsSection)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Toggle(isOn: debugPremiumBinding) {
                    Text(language.text(.settingsUnlock))
                        .font(.btSettingsTitle)
                        .foregroundStyle(.btText)
                }
                .tint(.btPrimary)
                .accessibilityIdentifier("simulatorUnlockProToggle")
                Text(language.text(.settingsSimHint))
                    .font(.btSettingsDetail)
                    .foregroundStyle(.btTextTertiary)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    private var debugPremiumBinding: Binding<Bool> {
        Binding(
            get: { subscriptionManager.isDebugPremiumPersisted },
            set: { subscriptionManager.setDebugPremiumUnlocked($0) }
        )
    }
    #endif

    // MARK: - Data Management

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.syncDataManagement))
                .font(.btSettingsSection)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(spacing: 0) {
                if authState.isLoggedIn {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Toggle(language.text(.syncCloudToggle), isOn: Binding(
                            get: { authState.cloudSyncEnabled },
                            set: { authState.setCloudSyncEnabled($0) }
                        ))
                        .font(.btBody)
                        .tint(.btPrimary)
                        .accessibilityIdentifier("settings.cloudSync")
                        Text(language.text(.syncOffDetails))
                            .font(.btCaption)
                            .foregroundStyle(.btTextSecondary)
                        Text(language.text(.syncScope))
                            .font(.btCaption)
                            .foregroundStyle(.btTextSecondary)
                        if authState.cloudSyncEnabled {
                            Button {
                                guard let userId = authState.currentUser?.id else { return }
                                Task {
                                    await dataCoordinator.handleCompletedLogin(userId: userId, authState: authState,
                                                                               trigger: .syncNow)
                                }
                            } label: {
                                Text(language.text(dataCoordinator.syncingOwnerKey == ownerContext.ownerKey ? .syncBusy : .syncNow))
                                    .font(.btCallout)
                                    .foregroundStyle(.btPrimary)
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(dataCoordinator.syncingOwnerKey == ownerContext.ownerKey)
                            .accessibilityIdentifier("settings.syncNow")
                            if dataCoordinator.statusOwnerKey == ownerContext.ownerKey,
                               let status = dataCoordinator.syncStatus {
                                Text(status.text(in: language))
                                    .font(.btCaption)
                                    .foregroundStyle(.btTextSecondary)
                                    .accessibilityIdentifier("settings.syncStatus")
                            }
                        }
                    }
                    .padding(Spacing.lg)
                    Divider().padding(.leading, Spacing.lg)
                } else if authState.isAnonymous || authState.hasLocalAccount {
                    Text(language.text(authState.guestSyncRestriction ?? (authState.isAnonymous ? .syncGuestHelp : .accountOffline)))
                        .font(.btBody)
                        .foregroundStyle(.btText)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Spacing.lg)
                        .accessibilityIdentifier("settings.syncGuidance")
                    Divider().padding(.leading, Spacing.lg)
                }
                Button { showClearCacheConfirmation = true } label: {
                    settingsRow(title: language.text(.syncClearCache), detail: cacheDetail)
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, Spacing.lg)

                settingsRow(title: language.text(.syncDataExport), detail: language.text(.syncExportSoon), detailColor: .btTextTertiary)
                    .opacity(0.5)
            }
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    // MARK: - Account Security

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.accountSecurity))
                .font(.btSettingsSection)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            if authState.currentUser?.linkedProviders == [.wechat] {
                Text(language.text(.accountAppleTip))
                    .font(.btLoginSecondary)
                    .foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.xs)
                    .accessibilityIdentifier("settings.bind.appleTip")
            }

            VStack(spacing: 0) {
                ForEach(MobileLoginMethod.allCases) { method in
                    let linked = authState.currentUser?.linkedProviders.contains(method.provider) == true
                    Button {
                        bind(method)
                    } label: {
                        settingsRow(title: language.text(method == .apple ? .accountApple : .accountWeChat),
                                    detail: linked ? language.text(.accountLinked) : bindingDetail(method))
                    }
                    .buttonStyle(.plain)
                    .disabled(linked || (method == .wechat && wechat != .available) || bindingMethod != nil || isDeletingAccount)
                    .accessibilityIdentifier("settings.bind." + method.rawValue)
                    Divider()
                }
                if bindingMethod == .wechat {
                    Button { bindingTask?.cancel() } label: {
                        Text(language.text(.loginCancelAuthorization))
                            .font(.btSettingsTitle)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Spacing.lg)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                }
                if let bindingError {
                    Text(bindingError.text(in: language))
                        .font(.btSettingsDetail)
                        .foregroundStyle(.btDestructive)
                        .padding(Spacing.md)
                }
                Button {
                    guard !isDeletingAccount else { return }
                    showDeleteConfirmation = true
                } label: {
                    settingsRow(
                        title: language.text(.accountDelete),
                        detail: isDeletingAccount ? language.text(.accountDeleting) : nil,
                        detailColor: .btDestructive,
                        titleColor: .btDestructive
                    )
                }
                .buttonStyle(.plain)
                .disabled(isDeletingAccount || bindingMethod != nil)
            }
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { wechat = .current }
        }
    }

    private func bindingDetail(_ method: MobileLoginMethod) -> String {
        if bindingMethod == method { return language.text(.accountAuthorizing) }
        if method == .apple { return language.text(.accountLink) }
        switch wechat {
        case .available: return language.text(.accountLink)
        case .notInstalled: return language.text(.accountNoWeChat)
        case .unconfigured: return language.text(.accountUnavailable)
        }
    }

    private func bind(_ method: MobileLoginMethod) {
        guard bindingMethod == nil else { return }
        bindingMethod = method
        bindingError = nil
        bindingTask = Task { @MainActor in
            defer { bindingMethod = nil; bindingTask = nil }
            do { try await AuthService.shared.bind(method, state: authState) }
            catch is CancellationError { return }
            catch { bindingError = MobileAccountNotice(error, operation: .link) }
        }
    }

    // MARK: - Row Helper

    private func settingsRow(
        title: String,
        detail: String?,
        detailColor: Color = .btTextSecondary,
        titleColor: Color = .btText
    ) -> some View {
        HStack {
            SettingsLabelPair(title: title, detail: detail, titleColor: titleColor, detailColor: detailColor)
            Image(systemName: "chevron.right")
                .font(.btCaption).fontWeight(.medium)
                .foregroundStyle(.btTextTertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func calculateCacheSize() -> String {
        let totalBytes = Int64(URLCache.shared.currentDiskUsage) + avatarStore.diskUsage
        if totalBytes < 1024 * 1024 {
            return String(format: "%.0f KB", Double(totalBytes) / 1024.0)
        }
        return String(format: "%.1f MB", Double(totalBytes) / (1024.0 * 1024.0))
    }

    private func clearCache() {
        URLCache.shared.removeAllCachedResponses()
        _ = avatarStore.clearDiskCache()
        cacheSize = calculateCacheSize()
        Task {
            await avatarStore.load(user: authState.currentUser, ownerKey: ownerContext.ownerKey)
        }
    }

    private func deleteAccount() {
        guard !isDeletingAccount else { return }
        guard let userId = authState.currentUser?.id, authState.isLoggedIn else { return }
        isDeletingAccount = true
        showDeleteErrorAlert = false
        Task {
            do {
                let wasAppleUser = authState.currentUser?.linkedProviders.contains(.apple) == true
                let result = try await BackendSyncService.shared.deleteAccount(userID: userId)
                let accountOwner = OwnerKey.account(userId)
                dataCoordinator.markAccountDeletionForLocalCleanup(userId: userId)
                var localDataPreserved = true
                do {
                    try await dataCoordinator.preserveDeletedAccountDataAwaitingAdmission(userId: userId)
                } catch {
                    localDataPreserved = false
                }
                SyncRestoreService.shared.clearAnchors(userId: userId)
                OwnerProfileStore.removeLocalProfile(ownerKey: accountOwner)
                let clearedAvatarCache = avatarStore.removeCachedAccountData(userId: userId)
                isDeletingAccount = false
                authState.finishAccountDeletion()
                if let notice = AccountNotice.deletion(
                    appleRevocation: result.appleRevocation, wasAppleUser: wasAppleUser,
                    localDataPreserved: localDataPreserved, clearedAvatarCache: clearedAvatarCache
                ) {
                    authState.accountNotice = notice
                }
            } catch {
                isDeletingAccount = false
                showDeleteErrorAlert = true
            }
        }
    }

    private func dismissDeleteError() {
        showDeleteErrorAlert = false
    }
}

#Preview("Settings") {
    NavigationStack {
        SettingsView()
            .environmentObject(AuthState())
            .environmentObject(SubscriptionManager.shared)
            .environmentObject(CurrentOwnerContext.shared)
            .environmentObject(AccountDataCoordinator())
            .environmentObject(AvatarStore.shared)
    }
}

#Preview("Settings Dark") {
    NavigationStack {
        SettingsView()
            .environmentObject(AuthState())
            .environmentObject(SubscriptionManager.shared)
            .environmentObject(CurrentOwnerContext.shared)
            .environmentObject(AccountDataCoordinator())
            .environmentObject(AvatarStore.shared)
    }
    .preferredColorScheme(.dark)
}

#Preview("Settings Logged In") {
    let state = AuthState()
    state.login(user: AppUser(id: "test123", provider: .apple, displayName: AppMetadata.defaultUserName))
    return NavigationStack {
        SettingsView()
            .environmentObject(state)
            .environmentObject(SubscriptionManager.shared)
            .environmentObject(CurrentOwnerContext.shared)
            .environmentObject(AccountDataCoordinator())
            .environmentObject(AvatarStore.shared)
    }
}

#if DEBUG
/// The native back label (including its spoken name) can retain the title at push time.
/// Update only the native back item while this language picker owns it.
private struct LanguageBackTitle: UIViewControllerRepresentable {
    let title: String

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.localizedTitle = title
    }

    final class Controller: UIViewController {
        private weak var item: UINavigationItem?
        private var originalBackItem: UIBarButtonItem?
        private var localizedBackItem: UIBarButtonItem?
        var localizedTitle = "" {
            didSet { if oldValue != localizedTitle { refresh() } }
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let previous = navigationController?.navigationBar.backItem else { return }
            item = previous
            originalBackItem = previous.backBarButtonItem
            refresh()
        }

        private func refresh() {
            guard let item else { return }
            item.title = localizedTitle
            if #available(iOS 26, *) {
                // The icon-only back control caches its spoken label separately.
                // Supply a native back item, leaving the system pop action intact.
                let back = UIBarButtonItem(title: "", style: .plain, target: nil, action: nil)
                back.accessibilityLabel = localizedTitle
                localizedBackItem = back
                item.backBarButtonItem = back
            }
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            if let localizedBackItem, item?.backBarButtonItem === localizedBackItem {
                item?.backBarButtonItem = originalBackItem
            }
            localizedBackItem = nil
            originalBackItem = nil
            item = nil
        }
    }
}

private struct CueLanguageSettingsView: View {
    @Environment(\.cueLanguage) private var language
    @AppStorage(CueLanguage.preferenceKey) private var selection = CueLanguage.system

    var body: some View {
        List {
            Section {
                option(CueLanguage.system, title: language.text(.automatic))
                ForEach(CueLanguage.allCases.filter(CueLanguage.available.contains), id: \.self) { choice in
                    option(choice.rawValue, title: choice.nativeName)
                }
            } footer: {
                Text(language.text(.preview))
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("language.preview.notice")
            }
        }
        .navigationTitle(language.text(.language))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.language.options")
        .background {
            LanguageBackTitle(title: language.text(.general))
                .frame(width: 0, height: 0)
        }
    }

    private func option(_ value: String, title: String) -> some View {
        let selected = selection == value || (value == CueLanguage.system && CueLanguage(rawValue: selection) == nil)
        return Button {
            selection = value
        } label: {
            HStack {
                Text(title).foregroundStyle(.btText)
                Spacer()
                if selected {
                    Image(systemName: "checkmark").foregroundStyle(.btPrimary).accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("settings.language." + value)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
#endif

/// Measure both strings without wrapping before choosing the inline layout.
struct SettingsLabelPair: View {
    let title: String
    let detail: String?
    var titleColor: Color = .btText
    var detailColor: Color = .btTextSecondary

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                heading.fixedSize()
                if let detail {
                    Spacer(minLength: 0)
                    status(detail).fixedSize()
                }
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                heading
                if let detail { status(detail) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
    }

    private var heading: some View {
        Text(verbatim: title).font(.btSettingsTitle).foregroundStyle(titleColor)
    }

    private func status(_ value: String) -> some View {
        Text(verbatim: value).font(.btSettingsDetail).foregroundStyle(detailColor)
    }
}

private extension TablePreferenceField {
    var settingKey: CueLanguage.Key {
        switch self {
        case .view3D: .settingsView
        case .grid: .settingsGrid
        case .closeup: .settingsCloseup
        case .transparency: .settingsOpacity
        case .trajectory: .settingsPaths
        case .shows3DTrajectory: .settings3DPaths
        case .separation: .settingsSeparation
        case .rehearsal: .settingsRehearsal
        }
    }
}

private extension TrajectoryDetail {
    var settingKey: CueLanguage.Key {
        switch self {
        case .full: .settingsAllPaths
        case .core: .settingsBothPaths
        case .minimal: .settingsAimLine
        }
    }
}

extension DailyClearanceGame {
    func displayName(in language: CueLanguage) -> String {
        switch self {
        case .chineseEightBall: language.text(.homeRunoutEight)
        case .nineBall: language.text(.homeRunoutNine)
        case .sixBall: language.countText(.homeRunoutDrill, 6)
        case .fiveBall: language.countText(.homeRunoutDrill, 5)
        case .fourBall: language.countText(.homeRunoutDrill, 4)
        }
    }
}
