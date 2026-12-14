import SwiftUI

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
    @State private var bindingError: String?
    @EnvironmentObject private var authState: AuthState
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @EnvironmentObject private var ownerContext: CurrentOwnerContext
    @EnvironmentObject private var dataCoordinator: AccountDataCoordinator
    @EnvironmentObject private var avatarStore: AvatarStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showDeleteConfirmation = false
    @State private var isDeletingAccount = false
    @State private var showDeleteErrorAlert = false
    @State private var deleteErrorMessage: String?
    @State private var showClearCacheConfirmation = false
    @State private var cacheSize: String = "计算中…"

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
            .accessibilityValue(colorScheme == .dark ? "dark" : "light")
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
                        Section("统一应用到相关页面") {
                            ForEach(TablePreferenceField.allCases, id: \.self) { field in
                                Button(field.title + " · " + preferenceLabel(field)) {
                                    applyPreference(field, tablePreferences.general[field])
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("统一应用设置")
                    .accessibilityIdentifier("settings.reapply")
                }
            }
        }
        // F-OV-02: destructive clear/delete → confirmationDialog (cancel first).
        .onDisappear { bindingTask?.cancel() }
        .confirmationDialog(
            "清除缓存",
            isPresented: $showClearCacheConfirmation,
            titleVisibility: .visible
        ) {
            Button("取消", role: .cancel) {}
            Button("确认清除", role: .destructive) { clearCache() }
        } message: {
            Text("将清除所有缓存数据（\(cacheSize)），不会影响训练记录。")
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
            Text(deleteErrorMessage ?? language.text(.accountDeleteRetry))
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

    private var pageTitle: String {
        switch page {
        case .general: language.text(.general)
        case .account: language.text(.accountSecurity)
        case .data: page.rawValue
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
                                      selected: $prefs.renderFrameRate) { language.frameRate($0.rawValue) }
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
            .font(.btSubheadlineMedium)
            .foregroundStyle(.btTextSecondary)
            .padding(.leading, Spacing.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private var equipmentSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            sectionHeading("球房与装备")
            VStack(spacing: 0) {
                equipmentLink("球房风格", value: prefs.roomStyle.displayName,
                              identifier: "settings.roomStyle") { RoomStyleSelectionView() }
                equipmentDivider
                equipmentLink("球桌风格", value: prefs.tableStyle.displayName,
                              identifier: "settings.tableStyle") { TableStyleSelectionView() }
                equipmentDivider
                equipmentLink("台呢颜色", value: prefs.clothColor.displayName,
                              identifier: "settings.clothColor") { ClothColorSelectionView() }
                equipmentDivider
                equipmentLink("球贴纸", value: prefs.ballStickerStyle.displayName,
                              identifier: "settings.ballSticker.open") { BallStickerSettingsView() }
                equipmentDivider
                equipmentLink("球杆外观", value: prefs.cueStyle.displayName,
                              identifier: "settings.cueStyle.open") { CueStyleSettingsView() }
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
                        Text(title).font(.btBody).foregroundStyle(.btText).fixedSize()
                        Spacer(minLength: Spacing.sm)
                        Text(value).font(.btSubheadline).foregroundStyle(.btTextSecondary).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(title).font(.btBody).foregroundStyle(.btText)
                        Text(value).font(.btSubheadline).foregroundStyle(.btTextSecondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.right").font(.btFootnote).foregroundStyle(.btTextSecondary)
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
            Text("声音")
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(spacing: 0) {
                Toggle(isOn: $prefs.backgroundMusicEnabled) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("背景音乐")
                            .font(.btBody)
                            .foregroundStyle(.btText)
                        Text("在练习页播放")
                            .font(.btFootnote)
                            .foregroundStyle(.btTextSecondary)
                    }
                }
                .tint(.btPrimary)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .accessibilityIdentifier("settings.backgroundMusic")

                Divider().padding(.leading, Spacing.lg)

                Toggle(isOn: $prefs.soundEffectsEnabled) {
                    Text("击球音效")
                        .font(.btBody)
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
            Text("每日清台")
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(spacing: Spacing.md) {
                    Label("默认玩法", systemImage: "circle.grid.3x3.fill")
                        .font(.btBody)
                        .foregroundStyle(.btText)

                    Spacer(minLength: Spacing.sm)

                    Picker("默认玩法", selection: Binding(
                        get: { prefs.dailyClearanceGame },
                        set: { prefs.selectDailyClearanceGame($0) }
                    )) {
                        ForEach(DailyClearanceGame.allCases) { game in
                            Text(game.displayName).tag(game)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.btPrimary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("settings.dailyClearanceGame")
                }

                Text("只影响下一个新局；正在进行的清台会保留原玩法。")
                    .font(.btCaption)
                    .foregroundStyle(.btTextTertiary)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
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
        case .trajectory: return values.trajectoryDetail.label
        default: return values.enabled(field) ? "开启" : "关闭"
        }
    }

    private var practiceDisplaySection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            sectionHeading("练习显示")
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack {
                    Text("默认视图").font(.btBody)
                    Spacer()
                    BTTogglePillGroup(options: [false, true], selected: generalToggle(.view3D)) { $0 ? "3D" : "2D" }
                }
                .accessibilityIdentifier("settings.defaultView")
                Divider()
                Toggle("台面网格 4×8", isOn: generalToggle(.grid)).accessibilityIdentifier("settings.grid")
                Divider()
                Toggle("瞄准特写", isOn: generalToggle(.closeup)).accessibilityIdentifier("settings.closeup")
                Divider()
                HStack {
                    Text("打点盘透明度")
                    Spacer()
                    Text("\(Int((transparencyDraft * 100).rounded()))%").monospacedDigit()
                }
                Slider(value: $transparencyDraft, in: 0...1, onEditingChanged: { editing in
                    editingTransparency = editing
                    if !editing { applyPreference(.transparency, transparencyDraft) }
                }).accessibilityLabel("打点盘透明度").accessibilityIdentifier("settings.transparency")
                Divider()
                Menu {
                    ForEach(TrajectoryDetail.allCases, id: \.rawValue) { detail in
                        Button { applyPreference(.trajectory, Double(detail.rawValue)) } label: {
                            Label(detail.label, systemImage: detail == tablePreferences.general.trajectoryDetail
                                ? BTIcon.checkmarkSquare : BTIcon.square)
                        }
                    }
                } label: {
                    HStack {
                        Text("轨迹档位").foregroundStyle(.btText)
                        Spacer()
                        Text(tablePreferences.general.trajectoryDetail.label)
                        Image(systemName: "chevron.up.chevron.down")
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("settings.trajectory")
                Divider()
                Toggle("3D 显示轨迹", isOn: generalToggle(.shows3DTrajectory)).accessibilityIdentifier("settings.trajectory3D")
                Divider()
                Toggle("显示颗星参考点", isOn: $prefs.showsTableSights)
                    .accessibilityIdentifier("settings.tableSights")
            }
            .font(.btBody).foregroundStyle(.btText).tint(.btPrimary)
            .padding(Spacing.lg).background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    private var trainingAidSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            sectionHeading("击球辅助")
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Toggle("显示 90° 分离角辅助线", isOn: generalToggle(.separation))
                    Text("在支持的练习页显示分离角参考线，不改变教学图谱本身的轨迹。")
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Spacing.lg)
                equipmentDivider
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Toggle("运杆演示", isOn: generalToggle(.rehearsal))
                        .accessibilityIdentifier("settings.cueRehearsal")
                    Text("击球前试运一次，展示完整准备节奏。")
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Spacing.lg)
            }
            .font(.btBody).foregroundStyle(.btText).tint(.btPrimary)
            .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    private var simulatorDebugSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("开发者（模拟器）")
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Toggle(isOn: debugPremiumBinding) {
                    Text("解锁 Pro")
                        .font(.btBody)
                        .foregroundStyle(.btText)
                }
                .tint(.btPrimary)
                .accessibilityIdentifier("simulatorUnlockProToggle")
                Text("make run / 点图标不会注入商店。打开后本机保持 Pro，UI 测试启动会重置。")
                    .font(.btCaption)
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
            Text("数据管理")
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(spacing: 0) {
                if authState.isLoggedIn {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Toggle("训练数据云同步", isOn: Binding(
                            get: { authState.cloudSyncEnabled },
                            set: { authState.setCloudSyncEnabled($0) }
                        ))
                        .font(.btBody)
                        .tint(.btPrimary)
                        .accessibilityIdentifier("settings.cloudSync")
                        Text("关闭后不再上传或下载训练数据，已保存在本机和云端的记录会保留。")
                            .font(.btCaption)
                            .foregroundStyle(.btTextSecondary)
                        Text("同步训练记录、角度与瞄准成绩，以及自定义球形。收藏、计划和训练安排目前仅保存在本机。")
                            .font(.btCaption)
                            .foregroundStyle(.btTextSecondary)
                        if authState.cloudSyncEnabled {
                            Button {
                                guard let userId = authState.currentUser?.id else { return }
                                Task {
                                    await dataCoordinator.handleCompletedLogin(userId: userId, authState: authState)
                                }
                            } label: {
                                Text(dataCoordinator.syncingOwnerKey == ownerContext.ownerKey ? "正在同步…" : "立即同步")
                                    .font(.btCallout)
                                    .foregroundStyle(.btPrimary)
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(dataCoordinator.syncingOwnerKey == ownerContext.ownerKey)
                            .accessibilityIdentifier("settings.syncNow")
                            if dataCoordinator.statusOwnerKey == ownerContext.ownerKey,
                               let message = dataCoordinator.statusMessage {
                                Text(message)
                                    .font(.btCaption)
                                    .foregroundStyle(.btTextSecondary)
                                    .accessibilityIdentifier("settings.syncStatus")
                            }
                        }
                    }
                    .padding(Spacing.lg)
                    Divider().padding(.leading, Spacing.lg)
                }
                Button { showClearCacheConfirmation = true } label: {
                    settingsRow(title: "清除缓存", detail: cacheSize)
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, Spacing.lg)

                settingsRow(title: "数据导出", detail: "即将推出", detailColor: .btTextTertiary)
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
                .font(.btSubheadlineMedium)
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
                    Button(language.text(.loginCancelAuthorization)) { bindingTask?.cancel() }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                }
                if let bindingError {
                    Text(bindingError)
                        .font(.btFootnote)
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
            catch { bindingError = error.localizedDescription }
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
            Text(title)
                .font(.btBody)
                .foregroundStyle(titleColor)

            Spacer()

            if let detail {
                Text(detail)
                    .font(.btCaption)
                    .foregroundStyle(detailColor)
            }

            Image(systemName: "chevron.right")
                .font(.btCaption).fontWeight(.medium)
                .foregroundStyle(.btTextTertiary)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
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
        deleteErrorMessage = nil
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
                var notices: [String] = []
                if result.appleRevocation == "pending" {
                    notices.append("云端训练数据已删除。服务器会自动重试撤销 Apple 登录授权。")
                } else if result.appleRevocation == "manual" ||
                            (wasAppleUser && (result.appleRevocation == nil || result.appleRevocation == "alreadyDeleted")) {
                    notices.append("CuePhys 账号已删除。请在 iPhone 设置中点你的姓名，打开「通过 Apple 登录」，若仍列有此 App，点进去停止使用。")
                }
                if !localDataPreserved {
                    notices.append("本机训练数据将在下次启动时自动恢复为游客数据。")
                } else if !clearedAvatarCache {
                    notices.append("部分本机头像缓存清理失败，请重新打开 App 后清除缓存。")
                }
                if !notices.isEmpty { authState.errorMessage = notices.joined(separator: "\n") }
            } catch {
                deleteErrorMessage = language.text(.accountDeleteRetry)
                isDeletingAccount = false
                showDeleteErrorAlert = true
            }
        }
    }

    private func dismissDeleteError() {
        showDeleteErrorAlert = false
        deleteErrorMessage = nil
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
