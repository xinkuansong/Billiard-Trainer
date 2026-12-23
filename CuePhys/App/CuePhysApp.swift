import CuePhysWeChat
import SwiftUI
import SwiftData
import UserNotifications

@main
struct CuePhysApp: App {
    // Eagerly capture installation history BEFORE the properties below create guest/store data.
    private let firstRunProfile = FirstRunProfileFlow.prepareForLaunch()
    @UIApplicationDelegateAdaptor(CuePhysOrientationDelegate.self) private var orientationDelegate
    @StateObject private var authState: AuthState
    @StateObject private var ownerContext = CurrentOwnerContext.shared
    @StateObject private var dataCoordinator = AccountDataCoordinator()
    @State private var appRouter = AppRouter()
    @State private var trainingReadService: TrainingReadService
    @State private var startupServicesReady = false
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    @StateObject private var avatarStore = AvatarStore.shared
    @Environment(\.scenePhase) private var scenePhase

    /// v50 状态矩阵可显式要求一次性内存库，避免上一轮模拟器里的训练记录
    /// 把“空数据 / 免费门控”用例污染成另一种状态。生产启动没有该参数，仍使用磁盘库。
    let modelContainer = ProcessInfo.processInfo.arguments.contains("-v50.inMemoryStore")
        ? ModelContainerFactory.makeInMemoryContainer()
        : ModelContainerFactory.makeContainer()

    init() {
        modelContainer.mainContext.autosaveEnabled = false
        _trainingReadService = State(initialValue: TrainingReadService(container: modelContainer, owner: .shared))
        UNUserNotificationCenter.current().delegate = TrainingReminderNavigation.shared
        #if DEBUG && targetEnvironment(simulator)
        let authState: AuthState
        if ProcessInfo.processInfo.arguments.contains("-syncRepair.loginSheet")
            || ProcessInfo.processInfo.arguments.contains("-accountData.uiFixture") {
            let backend = SyncRepairUITestBackend()
            authState = AuthState(backend: backend, profileImportBackend: backend)
            SyncQueueManager.shared.backend = backend
            SyncRestoreService.shared.backend = backend
            _dataCoordinator = StateObject(wrappedValue: AccountDataCoordinator(
                formationService: CustomFormationSyncService(backend: SyncRepairUITestFormationBackend()),
                monitorNetwork: false))
        } else {
            authState = AuthState()
        }
        #else
        let authState = AuthState()
        #endif
        _authState = StateObject(wrappedValue: authState)
        SubscriptionManager.shared.bind(to: authState)

        let brandGreen = UIColor(Color.btPrimary)

        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()
        if let descriptor = UIFont.systemFont(ofSize: 34, weight: .bold)
            .fontDescriptor.withDesign(.rounded) {
            appearance.largeTitleTextAttributes = [
                .font: UIFont(descriptor: descriptor, size: 34),
                .foregroundColor: brandGreen,
            ]
        }
        if let inlineDescriptor = UIFont.systemFont(ofSize: 17, weight: .semibold)
            .fontDescriptor.withDesign(.default) {
            appearance.titleTextAttributes = [
                .font: UIFont(descriptor: inlineDescriptor, size: 17),
                .foregroundColor: brandGreen,
            ]
        }
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().standardAppearance = appearance

        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .overlay(alignment:.topLeading) {
                    #if DEBUG
                    if SpatialRuntimeProbe.enabled {
                        TimelineView(.periodic(from:.now,by:0.5)) { _ in
                            Color.clear.frame(width:1,height:1).accessibilityElement().allowsHitTesting(false)
                                .accessibilityIdentifier("spatial.runtime").accessibilityValue(SpatialRuntimeProbe.json)
                        }
                    }
                    #endif
                }
                .environmentObject(firstRunProfile)
                .environmentObject(authState)
                .environmentObject(ownerContext)
                .environmentObject(dataCoordinator)
                .environment(appRouter)
                .environment(trainingReadService)
                .environment(\.startupServicesReady, startupServicesReady)
                .environmentObject(subscriptionManager)
                .environmentObject(avatarStore)
                .tint(.btPrimary)
            .onOpenURL { WeChatClient.shared.handle(url: $0) }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { WeChatClient.shared.handle(activity: $0) }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                    Task { await TrainingReminderScheduler.shared.reconcile() }
                }
                // @Published emits in willSet. Consume on the next main-loop turn so
                // consume's pending guard observes the committed notification state.
                .onReceive(TrainingReminderNavigation.shared.$pending.receive(on: RunLoop.main)) { pending in
                    if pending { TrainingReminderNavigation.shared.consume(router: appRouter) }
                }
                .onAppear {
                    authState.startMonitoringSessionRecovery()
                    authState.setApplicationActive(scenePhase == .active)
                    subscriptionManager.setApplicationActive(scenePhase == .active)
                    SyncQueueManager.shared.configure(context: modelContainer.mainContext)
                    SyncRestoreService.shared.configure(context: modelContainer.mainContext)
                    dataCoordinator.configure(context: modelContainer.mainContext)
                    trainingReadService.setActive(scenePhase == .active)
                    // Only local dependencies gate entry. Account restoration,
                    // entitlements and cloud sync keep their existing lifecycle.
                    startupServicesReady = true
                }
                .task(id: startupServicesReady) { [startupServicesReady] in
                    // onAppear configures all local dependencies first. Do not
                    // start profile notifications before the coordinator is ready.
                    guard startupServicesReady else { return }
                    #if DEBUG && targetEnvironment(simulator)
                    if ProcessInfo.processInfo.arguments.contains("-syncRepair.loginSheet"),
                       ProcessInfo.processInfo.arguments.contains("-syncRepair.guestData") {
                        let guestRecord = TrainingSession(ownerKey: ownerContext.guestOwnerKey)
                        guestRecord.note = "游客训练记录"
                        modelContainer.mainContext.insert(guestRecord)
                        do { try modelContainer.mainContext.saveTrainingChanges() }
                        catch { preconditionFailure("Invalid guest UI fixture: \(error)") }
                    }
                    #endif
                    // A rebuilt root view must not cancel an in-flight profile request.
                    await Task { @MainActor [authState] in await authState.bootstrap() }.value
                    #if DEBUG && targetEnvironment(simulator)
                    // Present only a post-deletion result in the isolated guest fixture.
                    // Never call the deletion service from the language review.
                    if ProcessInfo.processInfo.arguments.contains("-syncRepair.loginSheet"),
                       ProcessInfo.processInfo.arguments.contains("-v50.inMemoryStore"),
                       ProcessInfo.processInfo.arguments.contains("-syncRepair.deletionNotice") {
                        authState.accountNotice = .deletion(appleRevocation: "pending", wasAppleUser: true,
                                                            localDataPreserved: false, clearedAvatarCache: true)
                    }
                    if ProcessInfo.processInfo.arguments.contains("-accountData.uiFixture"),
                       ProcessInfo.processInfo.arguments.contains("-v50.inMemoryStore"),
                       ProcessInfo.processInfo.arguments.contains("-v53.authenticatedProfileFixture") {
                        do {
                            if let path = ProcessInfo.processInfo.environment["CUEPHYS_RESTORED_LEDGER"] {
                                try await AccountDataUIFixture.restoreLedger(path, context: modelContainer.mainContext, ownerKey: ownerContext.ownerKey)
                            } else {
                                try AccountDataUIFixture.seed(context: modelContainer.mainContext, ownerKey: ownerContext.ownerKey)
                            }
                        }
                        catch {
                            NSLog("Account data UI fixture failed: %@", String(describing: error))
                            preconditionFailure("Account data UI fixture failed")
                        }
                    }
                    #endif
                }
                .task {
                    #if DEBUG
                    // Keep premium-gate UI tests deterministic when StoreKit
                    // transactions persist across simulator launches.
                    if ProcessInfo.processInfo.arguments.contains("-forceNonPremium") {
                        return
                    }
                    #endif
                    await subscriptionManager.checkEntitlements(coalescing: true)
                }
                .task {
                    // 预热击球音频引擎：AVAudioEngine 首次冷启动会同步阻塞主线程，
                    // 若发生在首杆触球瞬间会让跟杆动画先于球体推进（视觉上球杆穿过母球）。
                    // 启动后延迟一拍预热，把这次冷启动挪出「首次击球」的动画临界区。
                    do { try await Task.sleep(nanoseconds: 500_000_000) } catch { return }
                    guard UserPreferences.shared.soundEffectsEnabled else { return }
                    ShotSoundBank.shared.warmUp()
                }
                .onReceive(UserPreferences.shared.$soundEffectsEnabled) { enabled in
                    if !enabled { ShotAudioScheduler.shared.cancel() }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    authState.setApplicationActive(newPhase == .active)
                    subscriptionManager.setApplicationActive(newPhase == .active)
                    appRouter.minimizedTrainingVM?.restAppActivityChanged(active: newPhase == .active)
                    trainingReadService.setActive(newPhase == .active)
                    if newPhase == .background { ThreeBallBank.purge() }
                    if newPhase != .active { ShotAudioScheduler.shared.cancel() }
                    if newPhase == .active {
                        AngleUsageLimiter.shared.refreshDay()
                        Task { await subscriptionManager.checkEntitlements(coalescing: true) }
                        if UserPreferences.shared.soundEffectsEnabled { ShotSoundBank.shared.warmUp() }
                        Task {
                            await TrainingReminderScheduler.shared.reconcile()
                            await dataCoordinator.syncActiveAccount(mode: .incremental,
                                                                    authState: authState)
                        }
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                    trainingReadService.handleMemoryPressure()
                    ThreeBallBank.purge()
                }
                .onReceive(NotificationCenter.default.publisher(for: .formationNeedsSync)) { note in
                    if let owner = note.object as? String, owner != CurrentOwnerContext.shared.ownerKey { return }
                    dataCoordinator.requestSync(authState: authState)
                }
                .onReceive(NotificationCenter.default.publisher(for: .didCompleteLogin)) { note in
                    guard let userId = note.object as? String else { return }
                    Task {
                        await dataCoordinator.handleCompletedLogin(userId: userId,
                                                                   authState: authState,
                                                                   offerGuestMigration: false)
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .didChangeCloudSync)) { note in
                    guard let userId = note.object as? String else { return }
                    Task {
                        await dataCoordinator.handleCompletedLogin(userId: userId, authState: authState)
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .authSessionInvalidated)) { _ in
                    authState.invalidateSession()
                }
                .onReceive(NotificationCenter.default.publisher(for: .didRequestDataMigration)) { note in
                    guard let userId = note.object as? String else { return }
                    Task {
                        await dataCoordinator.confirmGuestMigration(userId: userId,
                                                                    authState: authState)
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .didDeclineDataMigration)) { note in
                    guard let userId = note.object as? String else { return }
                    Task {
                        await dataCoordinator.declineGuestMigration(userId: userId,
                                                                    authState: authState)
                    }
                }
        }
        .modelContainer(modelContainer)
    }

}

/// Ordinary pages stay portrait; landscape tools own a scene-local override.
@MainActor
final class CuePhysOrientationDelegate: NSObject, UIApplicationDelegate {
    static var masks: [ObjectIdentifier: UIInterfaceOrientationMask] = [:]
    static var owners: [ObjectIdentifier: UUID] = [:]

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        guard let scene = window?.windowScene else { return .portrait }
        return Self.masks[ObjectIdentifier(scene)] ?? .portrait
    }
}

struct DailyTableOrientation: UIViewControllerRepresentable {
    var landscape: Bool
    var allowsTabletRotation = false
    var tableFrameReady: Bool?
    var restoresPreviousOwner = false

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.landscape = landscape
        controller.tableFrameReady = tableFrameReady
        controller.allowsTabletRotation = allowsTabletRotation
        controller.restoresPreviousOwner = restoresPreviousOwner
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.landscape = landscape
        controller.tableFrameReady = tableFrameReady
        controller.allowsTabletRotation = allowsTabletRotation
        controller.restoresPreviousOwner = restoresPreviousOwner
        controller.applyOrientation()
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.restorePortrait()
    }

    final class Controller: UIViewController {
        var landscape = false
        var tableFrameReady: Bool?
        var allowsTabletRotation = false
        var restoresPreviousOwner = false
        private var previousMask: UIInterfaceOrientationMask?
        private var previousOwner: UUID?
        private let owner = UUID()
        private weak var ownedScene: UIWindowScene?
        private var appliedLandscape: Bool?
        private var visible = false
        private var waitingForTransition = false
        private var requestInFlight = false
        private var requestAttempts = 0
        private var requestGeneration = 0

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            visible = true
            requestAttempts = 0
            applyOrientation()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            visible = false
        }

        override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
            super.viewWillTransition(to: size, with: coordinator)
            coordinator.animate(alongsideTransition: nil) { [weak self] _ in
                guard let self else { return }
                self.requestInFlight = false
                self.view.window?.rootViewController?.view.setNeedsLayout()
                self.view.window?.rootViewController?.view.layoutIfNeeded()
                self.applyOrientation()
            }
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            applyOrientation()
            guard DailyLayoutProbe.enabled else { return }
            var fields = DailyLayoutProbe.windowFields(view)
            fields["owner"] = owner.uuidString
            fields["requestedLandscape"] = landscape
            DailyLayoutProbe.record("orientation.layout", fields)
            view.isAccessibilityElement = true
            view.accessibilityIdentifier = "dailyLayout.entryProbe"
            view.accessibilityLabel = "每日方向诊断"
            view.accessibilityValue = DailyLayoutProbe.snapshotJSON()
        }

        func applyOrientation() {
            // SwiftUI updates this representable during the navigation push. A
            // geometry request at that point races the portrait navigation snapshot.
            guard visible, let scene = view.window?.windowScene else { return }
            if landscape, tableFrameReady == false, view.traitCollection.userInterfaceIdiom == .phone,
               !scene.interfaceOrientation.isLandscape { return }
            if let transition = transitionCoordinator ?? navigationController?.transitionCoordinator {
                guard !waitingForTransition else { return }
                waitingForTransition = true
                let registered = transition.animate(alongsideTransition: nil) { [weak self] _ in
                    guard let self else { return }
                    self.waitingForTransition = false
                    DispatchQueue.main.async { [weak self] in self?.applyOrientation() }
                }
                if registered { return }
                waitingForTransition = false
            }
            let changed = appliedLandscape != landscape || ownedScene !== scene
            if changed {
                if ownedScene !== scene, restoresPreviousOwner {
                    previousMask = CuePhysOrientationDelegate.masks[ObjectIdentifier(scene)]
                    previousOwner = CuePhysOrientationDelegate.owners[ObjectIdentifier(scene)]
                }
                requestAttempts = 0
                requestInFlight = false
                ownedScene = scene
                appliedLandscape = landscape
            }
            let tablet = allowsTabletRotation && view.traitCollection.userInterfaceIdiom == .pad
            let mask: UIInterfaceOrientationMask = tablet ? .all : (landscape ? .landscapeRight : .portrait)
            let matches = tablet || (landscape ? scene.interfaceOrientation == .landscapeRight
                                              : scene.interfaceOrientation == .portrait)
            if !changed && matches { return }
            guard !requestInFlight, requestAttempts < 2 else { return }
            CuePhysOrientationDelegate.owners[ObjectIdentifier(scene)] = owner
            requestAttempts += 1
            requestInFlight = !matches
            request(mask, in: scene)
        }

        func restorePortrait() {
            visible = false
            requestGeneration += 1
            requestInFlight = false
            guard let scene = ownedScene else { return }
            if CuePhysOrientationDelegate.owners[ObjectIdentifier(scene)] == owner {
                request(restoresPreviousOwner ? (previousMask ?? .portrait) : .portrait, in: scene)
                CuePhysOrientationDelegate.masks[ObjectIdentifier(scene)] = restoresPreviousOwner ? previousMask : nil
                CuePhysOrientationDelegate.owners[ObjectIdentifier(scene)] = restoresPreviousOwner ? previousOwner : nil
            }
            previousMask = nil
            previousOwner = nil
            ownedScene = nil
            appliedLandscape = nil
        }

        private func request(_ mask: UIInterfaceOrientationMask, in scene: UIWindowScene) {
            if tableFrameReady == true, mask == .landscapeRight, let window = view.window,
               let floor = ScreenAnchoredCarpet.Controller.owner(in: window),
               floor.prepareTurn(in: window, onPortraitPresented: { [weak self, weak floor] in
                   guard let self, self.visible, self.ownedScene === scene, self.landscape else {
                       floor?.endTurn()
                       return
                   }
                   UIView.performWithoutAnimation { self.applyMask(mask, in: scene) }
               }) { return }
            applyMask(mask, in: scene)
        }

        private func applyMask(_ mask: UIInterfaceOrientationMask, in scene: UIWindowScene) {
            if DailyLayoutProbe.enabled {
                var fields = DailyLayoutProbe.windowFields(view)
                fields["owner"] = owner.uuidString
                fields["mask"] = mask.rawValue
                DailyLayoutProbe.record("orientation.request", fields)
            }
            CuePhysOrientationDelegate.masks[ObjectIdentifier(scene)] = mask
            let root = scene.windows.first(where: \.isKeyWindow)?.rootViewController
            root?.setNeedsUpdateOfSupportedInterfaceOrientations()
            root?.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            requestGeneration += 1
            let generation = requestGeneration
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { @Sendable [weak self] error in
                // UIKit can report a rejected geometry request on a background queue.
                DispatchQueue.main.async { [weak self] in
                    DailyLayoutProbe.record("orientation.failure", ["owner": self?.owner.uuidString ?? "nil", "error": String(describing: error)])
                    NSLog("[DailyTableOrientation] %@", error.localizedDescription)
                    guard let self, self.requestGeneration == generation else { return }
                    self.requestInFlight = false
                    guard self.visible, let scene = self.ownedScene,
                          CuePhysOrientationDelegate.owners[ObjectIdentifier(scene)] == self.owner,
                          self.view.window?.windowScene === scene else { return }
                    ScreenAnchoredCarpet.Controller.owner(in: self.view.window)?.endTurn()
                    // Retry on the next real layout/appearance, never by a delay loop.
                    self.view.setNeedsLayout()
                }
            }
        }
    }
}

/// Opt-in, nonvisual entry/layout evidence. No readiness or camera decisions live here.
enum DailyLayoutProbe {
    static let enabled: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-dailyLayout.probe")
        #else
        return false
        #endif
    }()
    private static let lock = NSLock()
    private static var latest: [String: Any] = [:]
    private static var signatures: [String: String] = [:]
    static var fileURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("daily-layout-probe.jsonl")
    }
    static func snapshot() -> [String: Any] {
        guard enabled else { return [:] }
        lock.lock(); defer { lock.unlock() }
        return latest
    }
    static func snapshotJSON() -> String {
        guard enabled else { return "" }
        do {
            return String(decoding: try JSONSerialization.data(withJSONObject: snapshot(), options: .sortedKeys), as: UTF8.self)
        } catch {
            NSLog("[DailyLayoutProbe] snapshot encoding failed: %@", String(describing: error))
            return "encodingFailed"
        }
    }
    static func record(_ event: String, _ makeFields: @autoclosure () -> [String: Any] = [:]) {
        guard enabled else { return }
        let fields = makeFields()
        lock.lock(); defer { lock.unlock() }
        do {
            let signature = String(decoding: try JSONSerialization.data(withJSONObject: fields, options: .sortedKeys), as: UTF8.self)
            guard signatures[event] != signature else { return }
            signatures[event] = signature
            var row = fields
            row["event"] = event
            row["time"] = CACurrentMediaTime()
            row["pid"] = ProcessInfo.processInfo.processIdentifier
            latest[event] = row
            var bytes = try JSONSerialization.data(withJSONObject: row, options: .sortedKeys)
            bytes.append(10)
            if !FileManager.default.fileExists(atPath: fileURL.path) {
                try Data().write(to: fileURL)
            }
            let handle = try FileHandle(forWritingTo: fileURL)
            defer {
                do { try handle.close() }
                catch { NSLog("[DailyLayoutProbe] close failed: %@", String(describing: error)) }
            }
            try handle.seekToEnd()
            try handle.write(contentsOf: bytes)
            print("[DailyLayoutProbe] " + String(decoding: bytes, as: UTF8.self))
        } catch {
            NSLog("[DailyLayoutProbe] evidence write failed: %@", String(describing: error))
        }
    }
    static func rect(_ value: CGRect) -> [String: CGFloat] {
        ["x": value.origin.x, "y": value.origin.y, "width": value.width, "height": value.height]
    }
    static func size(_ value: CGSize) -> [String: CGFloat] {
        ["width": value.width, "height": value.height]
    }
    static func insets(_ value: UIEdgeInsets) -> [String: CGFloat] {
        ["top": value.top, "left": value.left, "bottom": value.bottom, "right": value.right]
    }
    static func windowFields(_ view: UIView) -> [String: Any] {
        guard enabled else { return [:] }
        let window = view.window
        let scene = window?.windowScene
        let traits = window?.traitCollection ?? view.traitCollection
        return ["viewID": String(describing: ObjectIdentifier(view)),
                "viewBounds": rect(view.bounds),
                "windowID": window.map { String(describing: ObjectIdentifier($0)) } ?? "nil",
                "sceneID": scene.map { String(describing: ObjectIdentifier($0)) } ?? "nil",
                "windowBounds": window.map { rect($0.bounds) } ?? [:],
                "safeArea": insets(view.safeAreaInsets),
                "orientation": scene?.interfaceOrientation.rawValue ?? 0,
                "horizontalSizeClass": traits.horizontalSizeClass.rawValue,
                "verticalSizeClass": traits.verticalSizeClass.rawValue,
                "idiom": traits.userInterfaceIdiom.rawValue,
                "displayScale": traits.displayScale,
                "contentSizeCategory": traits.preferredContentSizeCategory.rawValue]
    }
}
