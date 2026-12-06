import Combine
import Foundation

@MainActor
protocol DailyClearancePlayingHost: AnyObject {
    func loadDailyClearanceBoard(_ board: BoardSnapshot)
    func currentDailyClearanceBoard() -> BoardSnapshot
    func respotDailyBalls(_ keys: Set<String>)
    func restoreDailyClearanceCueBall()
    func setDailyBreakAuthorization(_ authorize: @escaping () -> Bool)
    func beginDailyClearanceBreak(game: RackGame,
                                  seed: UInt64,
                                  onOutcome: @escaping (BreakOutcome) -> Void)
}

extension DailyClearancePlayingHost {
    func setDailyBreakAuthorization(_ authorize: @escaping () -> Bool) {}
    func respotDailyBalls(_ keys: Set<String>) {}
}

extension PositionPlayViewModel: DailyClearancePlayingHost {
    func loadDailyClearanceBoard(_ board: BoardSnapshot) {
        loadBoard(board)
    }

    func currentDailyClearanceBoard() -> BoardSnapshot {
        currentSnapshot()
    }

    func restoreDailyClearanceCueBall() {
        guard !onTableKeys.contains(PositionPlayBall.cueKey) else { return }
        placeFromPalette(PositionPlayBall.cueKey, submitsCameraDecision: false)
    }

    func setDailyBreakAuthorization(_ authorize: @escaping () -> Bool) {
        breakRunner?.authorizeStrike = authorize
    }
    func beginDailyClearanceBreak(game: RackGame,
                                  seed: UInt64,
                                  onOutcome: @escaping (BreakOutcome) -> Void) {
        // Cancel callbacks and playback before replacing the controller attempt.
        cancelDailyAttempt()
        startBreakFlow(
            game: game,
            manualDeliver: false,
            seed: seed,
            onOutcome: onOutcome
        )
        // Keep the shared break default; every input remains editable before striking.
        breakRunner?.velocity = BreakFlowRunner.defaultBreakVelocity
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-dailyClearance.fixtureSettled") {
            let objectKeys: [String]
            switch game {
            case .chineseEightBall: objectKeys = ["_1", "_2", "_8"]
            case .nineBall, .zhuifen: objectKeys = ["_1", "_2", "_9"]
            }
            var onTable = [
                PositionPlayBall.cueKey: CanvasPoint(x: 0.72, y: 0.50)
            ]
            for (index, key) in objectKeys.enumerated() {
                onTable[key] = CanvasPoint(x: 0.30 + Double(index) * 0.08, y: 0.42 + Double(index % 2) * 0.14)
            }
            breakRunner?.applySettledBoardForTesting(BoardSnapshot(onTable: onTable))
            return
        }
        #endif
    }
}

enum DailyClearanceRerackDecision: Equatable {
    case started
    case confirmationRequired
    case unavailable
}

/// 每日清台编排层：只协调规则、草稿、计时与开球宿主，不持有 SwiftUI View。
@MainActor
final class DailyClearanceController: ObservableObject {

    @Published private(set) var draft: DailyClearanceDraft?
    @Published private(set) var completion: DailyClearanceCompletion?
    @Published private(set) var statusText = "准备每日清台"
    @Published var showUpgrade = false
    var premiumProvider: () -> Bool = { false }
    private var pendingGame: DailyClearanceGame?
    var newChallengeRequiresPro: Bool { !premiumProvider() && store.hasUsedChallengeToday }
    var firstBreakRequiresPro: Bool { draft?.hasStartedChallenge != true && newChallengeRequiresPro }

    func refreshAccess() { objectWillChange.send() }

    /// A cancelled purchase leaves the board/result intact. Unlocking a new game
    /// prepares its rack; it never fires the cue automatically.
    func subscriptionDismissed() {
        let game = pendingGame
        pendingGame = nil
        if premiumProvider(), let game { resetAndBeginManualRack(game: game) }
        refreshAccess()
    }

    @discardableResult
    func authorizeFirstBreak() -> Bool {
        guard var current = draft else { return false }
        if current.hasStartedChallenge { return true }
        guard !newChallengeRequiresPro else { pendingGame = nil; showUpgrade = true; return false }
        current.firstBreakAt = now()
        // A rack opened before midnight starts on the day it is actually struck.
        current.challengeDay = store.day(containing: now())
        store.recordChallengeStarted(at: now())
        draft = current; store.saveDraft(current)
        return true
    }

    private func requestNewChallenge(game: DailyClearanceGame) {
        guard !newChallengeRequiresPro else { pendingGame = game; showUpgrade = true; return }
        resetAndBeginManualRack(game: game)
    }

    private let store: DailyClearanceStore
    private let now: () -> Date
    private let seedGenerator: () -> UInt64
    private weak var host: (any DailyClearancePlayingHost)?
    private var rulesEngine: DailyClearanceRulesEngine?
    private var activeSince: Date?
    private var hasStarted = false
    private var breakGeneration = UUID()
    private var awaitingShot = false
    private var frozenPlan: DailyShotPlan?
    private var noticeTask: Task<Void, Never>?
    @Published private(set) var scoreNotice: String?
    var scoringEnabled: Bool { draft?.scoring?.enabled == true }
    var isPlanning: Bool { scoringEnabled && phase == .playing && breakChoices.isEmpty }
    var shotPlan: DailyShotPlan? { isPlanning ? draft?.scoring?.plan : nil }
    var scoreSummary: DailyScoreSummary? {
        if let draft { return draft.scoring?.summary }
        return completion?.scoringSummary
    }
    var missingStep: PlanThreeRole? {
        guard let draft, let shotPlan else { return nil }
        return shotPlan.missingStep(in: draft)
    }
    var canGoBack: Bool {
        guard let draft, let shotPlan else { return false }
        return shotPlan.editableSteps(in: draft).first != shotPlan.step
    }
    var breakChoices: [DailyBreakChoice] { draft?.ruleState.breakChoices ?? [] }
    var cuePlacement: DailyCuePlacement { draft?.ruleState.cuePlacement ?? .none }
    var visitCount: Int { draft?.ruleState.visitCount ?? completion?.visitCount ?? 1 }

    var turnLabel: String {
        guard let current = draft else { return "" }
        let old = current.ruleState.ruleVersion < 2 ? "旧规则 · " : ""
        let targets = legalTargetKeys(tableKeys: Set(current.board?.onTable.keys.map { $0 } ?? []))
        let turn: String
        if current.game == .chineseEightBall {
            turn = current.ruleState.assignedGroup.map { $0.displayName + (targets == ["_8"] ? " · 黑八" : "") } ?? "开放局，进球后定组"
        } else {
            let number = targets.compactMap(PositionPlayBall.number(for:)).min()
            turn = "第\(current.ruleState.visitCount)次上手" + (number.map { " · 先碰\($0)号" } ?? "")
        }
        let placement = current.ruleState.cuePlacement
        return old + turn + (placement == .none ? "" : (placement == .anywhere ? " · 自由球" : " · 线后自由球"))
    }

    func toggleScoring() {
        guard !awaitingShot, var current = draft, current.phase != .failed else { return }
        var scoring = current.scoring ?? DailyPositionScoring()
        scoring.enabled = !scoringEnabled
        scoring.plan = DailyShotPlan()
        scoring.plan.advance(in: current)
        current.scoring = scoring
        draft = current
        store.saveDraft(current)
        clearScoreNotice()
        if let vm = host as? PositionPlayViewModel, !scoring.enabled {
            vm.clearPracticeAimSelection()
            vm.practiceRequiresExplicitAim = false
            vm.practiceUsesPlanningRoles = false
            vm.continuationPocketIndex = nil
            vm.refreshLegalAimSelection()
        } else { syncPlanAim() }
    }

    @discardableResult func editPlan(_ change: (inout DailyShotPlan, DailyClearanceDraft) -> Bool) -> Bool {
        guard isPlanning, !awaitingShot, var current = draft, var plan = shotPlan,
              change(&plan, current) else { return false }
        let decisionBefore = (host as? PositionPlayViewModel)?.cameraDecisionInput
        current.scoring?.plan = plan
        draft = current
        store.saveDraft(current)
        clearScoreNotice()
        syncPlanAim()
        if let decisionBefore { (host as? PositionPlayViewModel)?.commitCameraDecision(from: decisionBefore) }
        return true
    }

    func previousStep() {
        guard canGoBack else { return }
        editPlan { plan, draft in plan.goBack(in: draft); return true }
    }

    func syncPlanAim() {
        guard let vm = host as? PositionPlayViewModel else { return }
        vm.practiceCameraDecisionChoices = { [weak self] in
            guard let p = self?.shotPlan else { return [] }
            return [p.first ?? "", String(p.firstPocket ?? -1), p.second ?? "", String(p.secondPocket ?? -1), p.third ?? ""]
        }
        vm.practiceCameraDecisionReady = { [weak self] in self?.missingStep == nil }
        vm.practiceRequiresExplicitAim = isPlanning
        vm.practiceUsesPlanningRoles = isPlanning
        vm.continuationPocketIndex = shotPlan?.secondPocket
        guard let plan = shotPlan else { return }
        if vm.selectedTargetKey != plan.first || (plan.firstPocket == nil && vm.selectedPocketIndex >= 0) {
            vm.clearPracticeAimSelection()
            if let first = plan.first { _ = vm.selectTarget(key: first) }
        }
        if let pocket = plan.firstPocket, vm.selectedPocketIndex != pocket {
            if vm.preferredAimMode == .free {
                vm.selectedPocketIndex = pocket
                vm.scene.confirmRolePocketSelection(at: pocket)
            } else { vm.selectPocket(at: pocket) }
        }
        vm.refreshPracticePresentation()
    }

    func canStartShot() -> Bool {
        if let missingStep {
            showScoreNotice(missingStep.selectionPrompt)
            return false
        }
        return true
    }

    private func clearScoreNotice() {
        noticeTask?.cancel()
        scoreNotice = nil
    }

    private func showScoreNotice(_ text: String?) {
        clearScoreNotice()
        guard let text else { return }
        scoreNotice = text
        noticeTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            self?.scoreNotice = nil
        }
    }

    func prepareShot() {
        guard !awaitingShot, draft?.phase == .playing, breakChoices.isEmpty, canStartShot() else { return }
        clearScoreNotice()
        frozenPlan = shotPlan
        awaitingShot = true
    }

    private func prepareBehindStringPlacement(engine: DailyClearanceRulesEngine) -> String? {
        guard engine.state.cuePlacement == .behindHeadString,
              let board = host?.currentDailyClearanceBoard() else { return nil }
        let legal = engine.legalTargetKeys(tableKeys: Set(board.onTable.keys))
        let balls = legal.compactMap { key -> (String, CanvasPoint)? in board.onTable[key].map { (key, $0) } }
        guard !balls.isEmpty, balls.allSatisfy({ $0.1.x > 0.75 }),
              let nearest = balls.sorted(by: { $0.1.x == $1.1.x ? $0.0 < $1.0 : $0.1.x < $1.1.x }).first else { return nil }
        host?.respotDailyBalls([nearest.0])
        return "线后目标球已重置：\(PositionPlayBall.shortLabel(for: nearest.0))号"
    }

    func savePlacedBoard() {
        guard var current = draft, current.phase == .playing else { return }
        current.board = host?.currentDailyClearanceBoard()
        current.updatedAt = now()
        draft = current; store.saveDraft(current)
    }

    func selectionMessage(for key: String, tableKeys: Set<String>) -> String? {
        if !breakChoices.isEmpty { return "请先处理开球犯规" }
        return rulesEngine?.selectionMessage(for: key, tableKeys: tableKeys)
    }

    func resolveBreakChoice(_ choice: DailyBreakChoice) {
        guard var engine = rulesEngine, var current = draft, breakChoices.contains(choice) else { return }
        let rerack = engine.resolveBreakChoice(choice)
        current.ruleState = engine.state
        current.updatedAt = now()
        if rerack { current.phase = .manualRacked; current.board = nil; current.seed &+= 1 }
        resetBreakPlan(in: &current)
        rulesEngine = engine; draft = current
        syncPlanAim()
        store.saveDraft(current)
        statusText = choice.label
        if let notice = prepareBehindStringPlacement(engine: engine) { statusText += "；" + notice; savePlacedBoard() }
        if rerack { beginBreak() }
    }


    init(store: DailyClearanceStore = DailyClearanceStore(),
         now: @escaping () -> Date = Date.init,
         seedGenerator: @escaping () -> UInt64 = {
             UInt64.random(in: 1...UInt64.max)
         }) {
        self.store = store
        self.now = now
        self.seedGenerator = seedGenerator
    }

    var game: DailyClearanceGame? { draft?.game ?? completion?.game }
    var isCompleted: Bool { draft == nil && completion != nil }
    var playedVisitCount: Int? {
        if let draft { return draft.ruleState.playedVisitCount }
        return completion?.playedVisitCount
    }
    var visitSummary: String {
        playedVisitCount.map { "\($0)杆" } ?? "击球\(shotCount)次"
    }

    var shotCount: Int { draft?.shotCount ?? completion?.shotCount ?? 0 }
    var foulCount: Int { draft?.foulCount ?? completion?.foulCount ?? 0 }
    var phase: DailyClearancePhase? { draft?.phase }
    var assignedGroup: DailyClearanceBallGroup? { draft?.ruleState.assignedGroup }
    var isAutomaticallyBreaking: Bool { draft?.phase == .autoBreaking }
    var remainingBallCount: Int {
        guard let board = draft?.board else { return 0 }
        return board.onTableKeys.filter { !PositionPlayBall.isCue($0) }.count
    }

    var elapsedSeconds: TimeInterval {
        let persisted = draft?.activeDurationSeconds ?? completion?.activeDurationSeconds ?? 0
        guard let activeSince else { return persisted }
        return persisted + max(0, now().timeIntervalSince(activeSince))
    }

    func start(host: any DailyClearancePlayingHost,
               defaultGame: DailyClearanceGame) {
        self.host = host
        guard !hasStarted else {
            resumeActivity()
            return
        }
        hasStarted = true
        installUITestFixtureIfNeeded(defaultGame: defaultGame)
        completion = store.loadTodayCompletion()

        if let restored = store.loadTodayDraft() {
            if restored.hasStartedChallenge { store.recordChallengeStarted(at: restored.firstBreakAt ?? restored.startedAt) }
            draft = restored
            rulesEngine = DailyClearanceRulesEngine(game: restored.game, state: restored.ruleState)
            restore(restored)
        } else if completion != nil {
            statusText = "今日已清台"
        } else {
            resetAndBeginManualRack(game: defaultGame)
        }
        resumeActivity()
    }

    func stop() {
        flushActivity()
    }

    func resumeActivity(at timestamp: Date? = nil) {
        guard activeSince == nil, draft != nil else { return }
        activeSince = timestamp ?? now()
    }

    /// 把前台用时一次性结算进草稿；activeSince 清空保证重复调用幂等。
    func flushActivity(at timestamp: Date? = nil) {
        guard let started = activeSince, var current = draft else { return }
        let end = timestamp ?? now()
        current.activeDurationSeconds += max(0, end.timeIntervalSince(started))
        current.updatedAt = end
        activeSince = nil
        draft = current
        store.saveDraft(current)
    }

    @discardableResult
    func handleShotSettled(_ facts: ShotFacts) -> DailyClearanceRuling? {
        guard awaitingShot, var current = draft,
              current.phase == .playing,
              var engine = rulesEngine else { return nil }

        awaitingShot = false
        let timestamp = now()
        if let started = activeSince {
            current.activeDurationSeconds += max(0, timestamp.timeIntervalSince(started))
            activeSince = timestamp
        }
        current.shotCount += 1
        let ruling = engine.judge(facts)
        if ruling.foul { current.foulCount += 1 }
        current.ruleState = engine.state
        host?.respotDailyBalls(ruling.respotKeys)
        if facts.cuePocketed, ruling.ballInHand, !ruling.failed, !ruling.completed {
            host?.restoreDailyClearanceCueBall()
        }
        current.board = host?.currentDailyClearanceBoard()
        current.updatedAt = timestamp
        rulesEngine = engine
        if let frozenPlan, var scoring = current.scoring {
            let notice = scoring.settle(facts, ruling: ruling, frozen: frozenPlan, draft: current)
            current.scoring = scoring
            showScoreNotice(notice)
        }
        frozenPlan = nil
        if ruling.failed { current.scoring?.failureMessage = ruling.message }

        if ruling.completed {
            draft = current
            finishCompletion()
        } else {
            if ruling.failed { current.phase = .failed }
            draft = current
            store.saveDraft(current)
            statusText = ruling.message
        }
        return ruling
    }

    func requestRerack() -> DailyClearanceRerackDecision {
        guard draft != nil else { return .unavailable }
        return .confirmationRequired
    }

    func confirmRerack() {
        guard let current = draft else { return }
        requestNewChallenge(game: current.game)
    }

    func changeGame(_ game: DailyClearanceGame) {
        requestNewChallenge(game: game)
    }

    func replay() {
        let replayGame = game ?? .chineseEightBall
        requestNewChallenge(game: replayGame)
        resumeActivity()
    }

    func legalTargetKeys(tableKeys: Set<String>) -> Set<String> {
        rulesEngine?.legalTargetKeys(tableKeys: tableKeys) ?? []
    }

    private func restore(_ restored: DailyClearanceDraft) {
        switch restored.phase {
        case .playing:
            (host as? PositionPlayViewModel)?.practiceRequiresExplicitAim = isPlanning
            if let board = restored.board { host?.loadDailyClearanceBoard(board) }
            statusText = ""
            if !restored.ruleState.breakChoices.isEmpty {
                statusText = restored.ruleState.breakChoices.contains(.rerackByBreaker)
                    ? "开球未满足碰库要求" : "开球犯规"
            }
        case .autoBreaking:
            // Migrate interrupted system breaks without discarding the rack or history.
            var manual = restored
            manual.phase = .manualRacked
            manual.updatedAt = now()
            draft = manual
            store.saveDraft(manual)
            beginBreak()
        case .manualRacked:
            beginBreak()
        case .failed:
            if let board = restored.board {
                host?.loadDailyClearanceBoard(board)
            } else {
                beginBreak()
            }
            statusText = restored.scoring?.failureMessage ?? "本局已结束"
        }
    }

    private func resetBreakPlan(in current: inout DailyClearanceDraft) {
        guard current.scoring?.enabled == true else { return }
        var plan = DailyShotPlan()
        plan.advance(in: current)
        current.scoring?.plan = plan
    }

    private func beginBreak() {
        guard let current = draft else { return }
        let generation = UUID()
        breakGeneration = generation
        awaitingShot = false; frozenPlan = nil
        clearScoreNotice()
        syncPlanAim()
        host?.beginDailyClearanceBreak(
            game: current.game.rackGame,
            seed: current.seed,
            onOutcome: { [weak self] outcome in
                guard let self, self.breakGeneration == generation else { return }
                self.breakGeneration = UUID()
                self.handleBreakOutcome(outcome)
            }
        )
        host?.setDailyBreakAuthorization { [weak self] in self?.authorizeFirstBreak() ?? false }
    }

    private func handleBreakOutcome(_ outcome: BreakOutcome) {
        guard var current = draft, current.seed == outcome.seed else { return }

        if current.firstBreakAt == nil {
            current.firstBreakAt = now()
            store.recordChallengeStarted(at: now())
        }
        if !outcome.settled {
            current.phase = .failed
            current.board = nil
            current.updatedAt = now()
            draft = current
            store.saveDraft(current)
            statusText = "开球未完全停稳，请重新开球"
            return
        }

        if current.ruleState.ruleVersion >= 2, let facts = outcome.facts {
            var engine = rulesEngine ?? DailyClearanceRulesEngine(game: current.game)
            let ruling = current.game == .chineseEightBall
                ? engine.judgeChineseBreak(facts, automatic: false)
                : engine.judgeNineBreak(facts, automatic: false)
            host?.respotDailyBalls(ruling.respotKeys)
            if ruling.ballInHand { host?.restoreDailyClearanceCueBall() }
            let placementNotice = prepareBehindStringPlacement(engine: engine)
            current.board = host?.currentDailyClearanceBoard() ?? outcome.board
            current.ruleState = engine.state
            current.foulCount = engine.state.foulCount
            current.phase = ruling.failed ? .failed : .playing
            current.updatedAt = now()
            resetBreakPlan(in: &current)
            rulesEngine = engine; draft = current
            syncPlanAim()
            statusText = ruling.message + (placementNotice.map { "；" + $0 } ?? "")
            if ruling.completed { finishCompletion() } else { store.saveDraft(current) }
            return
        }

        if current.ruleState.ruleVersion >= 2 {
            current.phase = .failed
            current.board = outcome.board
            current.updatedAt = now()
            draft = current; store.saveDraft(current)
            statusText = "开球事实不完整，请重新开球"
            return
        }

        if outcome.terminalBallPocketed {
            current.seed &+= 1
            current.phase = .failed
            current.board = nil
            current.updatedAt = now()
            draft = current
            store.saveDraft(current)
            statusText = "终局球开球落袋，请手动重新开球"
            beginBreak()
            return
        }

        current.phase = .playing
        current.board = outcome.board
        current.ruleState = DailyClearanceRuleState(ruleVersion: current.ruleState.ruleVersion)
        resetBreakPlan(in: &current)
        current.updatedAt = now()
        draft = current
        rulesEngine = DailyClearanceRulesEngine(game: current.game, state: current.ruleState)
        store.saveDraft(current)
        syncPlanAim()
        statusText = outcome.cueScratched ? "母球已补回开球区，开始清台" : "开球完成，开始清台"
    }

    private func resetAndBeginManualRack(game: DailyClearanceGame) {
        flushActivity()
        let timestamp = now()
        var current = store.makeDraft(game: game, seed: seedGenerator())
        current.phase = .manualRacked
        current.startedAt = timestamp
        current.updatedAt = timestamp
        draft = current
        rulesEngine = DailyClearanceRulesEngine(game: game)
        store.saveDraft(current)
        statusText = "已重新摆架，请调整后开球"
        beginBreak()
        resumeActivity(at: timestamp)
    }

    private func finishCompletion() {
        flushActivity()
        guard let current = draft else { return }
        if store.loadTodayCompletion() != nil {
            completion = store.makeCompletion(current)
            store.clearDraft()
        } else {
            completion = store.complete(current)
        }
        draft = nil
        activeSince = nil
        statusText = "今日已清台"
    }

    private func installUITestFixtureIfNeeded(defaultGame: DailyClearanceGame) {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-dailyClearance.resetState") {
            store.clearDraft()
            store.clearCompletion()
            UserDefaults.standard.removeObject(forKey: DailyClearanceStoreKey.usedChallengeDay)
        }
        guard let fixture = args.first(where: { $0.hasPrefix("-dailyClearance.fixture=") })?
            .replacingOccurrences(of: "-dailyClearance.fixture=", with: "") else { return }

        store.clearDraft()
        store.clearCompletion()
        let timestamp = now()
        let board = BoardSnapshot(onTable: [
            PositionPlayBall.cueKey: CanvasPoint(x: 0.72, y: 0.50),
            "_1": CanvasPoint(x: 0.30, y: 0.42),
            defaultGame.terminalBallKey: CanvasPoint(x: 0.43, y: 0.56)
        ])

        if fixture == "completed" {
            store.saveCompletion(DailyClearanceCompletion(
                challengeDay: store.day(containing: timestamp),
                game: defaultGame,
                shotCount: 7,
                foulCount: 1,
                activeDurationSeconds: 128,
                completedAt: timestamp
            ))
            return
        }

        var fixtureDraft = store.makeDraft(game: defaultGame, seed: 52)
        fixtureDraft.board = board
        fixtureDraft.activeDurationSeconds = 65
        switch fixture {
        case "scratch":
            fixtureDraft.phase = .playing
            fixtureDraft.board = BoardSnapshot(onTable: [
                PositionPlayBall.cueKey: CanvasPoint(x: 0.5, y: 0.08),
                defaultGame.terminalBallKey: CanvasPoint(x: 0.8, y: 0.25)
            ])
        case "scoringPair":
            // Input layout only. Both pots and both displayed scores come from normal gameplay.
            fixtureDraft.phase = .playing
            fixtureDraft.board = BoardSnapshot(onTable: [
                PositionPlayBall.cueKey: CanvasPoint(x: 0.5, y: 0.23),
                "_1": CanvasPoint(x: 0.5, y: 0.08),
                "_9": CanvasPoint(x: 0.84, y: 0.07)
            ])
        case "lastBall":
            if defaultGame == .chineseEightBall { fixtureDraft.ruleState.assignedGroup = .solid }
            // Input only: a legal final-ball layout aimed toward the middle pocket.
            // The normal solver, playback and rules must produce the completion.
            fixtureDraft.phase = .playing
            fixtureDraft.board = BoardSnapshot(onTable: [
                PositionPlayBall.cueKey: CanvasPoint(x: 0.5, y: 0.23),
                defaultGame.terminalBallKey: CanvasPoint(x: 0.5, y: 0.08)
            ])
        case "cameraLift":
            fixtureDraft.phase = .playing
            fixtureDraft.ruleState.assignedGroup = .solid
            // Legal close-to-rail cue position; production clearance must raise the shaft.
            fixtureDraft.board = BoardSnapshot(onTable: [
                PositionPlayBall.cueKey: CanvasPoint(x: 0.014, y: 0.07),
                "_1": CanvasPoint(x: 0.34, y: 0.20),
                "_2": CanvasPoint(x: 0.68, y: 0.30),
                "_9": CanvasPoint(x: 0.72, y: 0.12),
                "_8": CanvasPoint(x: 0.48, y: 0.38)
            ])
        case "closeup0", "closeup1", "closeup2", "closeup3", "closeup4", "closeup5":
            // Test input preferences, equivalent to enabling the existing menu toggles.
            TablePreferencesStore.shared.apply(.closeup, value: 1, to: .dailyClearance)
            TablePreferencesStore.shared.apply(.trajectory, value: Double(TrajectoryDetail.full.rawValue), to: .dailyClearance)
            fixtureDraft.phase = .playing
            fixtureDraft.ruleState.assignedGroup = .solid
            let index = Int(fixture.suffix(1)) ?? 0
            let targets = [CanvasPoint(x:0.87,y:0.12),CanvasPoint(x:0.13,y:0.12),
                           CanvasPoint(x:0.87,y:0.38),CanvasPoint(x:0.13,y:0.38),
                           CanvasPoint(x:0.5,y:0.12),CanvasPoint(x:0.5,y:0.38)]
            let target = targets[index]
            fixtureDraft.board = BoardSnapshot(onTable:[
                PositionPlayBall.cueKey:CanvasPoint(x:target.x+(index.isMultiple(of:2) ? -0.035 : 0.035),
                                                   y:target.y < 0.25 ? target.y+0.05 : target.y-0.05),
                "_1":target,"_2":CanvasPoint(x:0.3,y:0.3),"_8":CanvasPoint(x:0.65,y:0.25),
                "_9":CanvasPoint(x:0.7,y:0.15),"_10":CanvasPoint(x:0.2,y:0.38)])
        case "layoutPaletteEdges":
            // Separate valid fixture for real first/last target selection in a
            // scrolling header. Existing baseline fixtures remain unchanged.
            fixtureDraft.phase = .playing
            fixtureDraft.ruleState.assignedGroup = nil
            fixtureDraft.board = BoardSnapshot(onTable: [
                PositionPlayBall.cueKey: CanvasPoint(x: 0.3, y: 0.2),
                "_1": CanvasPoint(x: 0.5, y: 0.22),
                "_15": CanvasPoint(x: 0.7, y: 0.12),
                "_8": CanvasPoint(x: 0.4, y: 0.38)
            ])
        case "recommendationFullTable":
            // DEBUG-only UI fixture: fifteen separated targets; ordinary recommendations
            // and the real shot/settlement pipeline remain unchanged.
            fixtureDraft.phase = .playing
            fixtureDraft.ruleState.assignedGroup = .solid
            var positions = [PositionPlayBall.cueKey: CanvasPoint(x: 0.90, y: 0.30)]
            for index in 0..<15 {
                positions["_\(index + 1)"] = CanvasPoint(
                    x: 0.15 + 0.15 * Double(index % 5), y: 0.10 + 0.15 * Double(index / 5))
            }
            fixtureDraft.board = BoardSnapshot(onTable: positions)
        case "selection", "selectionStripe", "selectionOpen", "selectionBlack", "selectionNine":
            fixtureDraft.phase = .playing
            fixtureDraft.ruleState.assignedGroup = .solid
            fixtureDraft.board = BoardSnapshot(onTable: [
                PositionPlayBall.cueKey: CanvasPoint(x: 0.3, y: 0.2),
                "_1": CanvasPoint(x: 0.5, y: 0.22),
                "_2": CanvasPoint(x: 0.7, y: 0.3),
                "_9": CanvasPoint(x: 0.7, y: 0.12),
                "_8": CanvasPoint(x: 0.4, y: 0.38)
            ])
            if fixture == "selectionStripe" { fixtureDraft.ruleState.assignedGroup = .stripe }
            if fixture == "selectionOpen" { fixtureDraft.ruleState.assignedGroup = nil }
            if fixture == "selectionBlack" {
                fixtureDraft.board?.onTable.removeValue(forKey: "_1")
                fixtureDraft.board?.onTable.removeValue(forKey: "_2")
            }
            if fixture == "selectionNine" {
                fixtureDraft.ruleState.assignedGroup = nil
                fixtureDraft.board?.onTable.removeValue(forKey: "_8")
            }
        case "weakBreak":
            fixtureDraft.phase = .playing
            fixtureDraft.ruleState.breakChoices = [.rerackByIncoming, .rerackByBreaker, .acceptBallInHand]
        case "ballInHand", "behindHeadString":
            fixtureDraft.phase = .playing
            fixtureDraft.ruleState.assignedGroup = .solid
            fixtureDraft.ruleState.cuePlacement = fixture == "ballInHand" ? .anywhere : .behindHeadString
            fixtureDraft.board = BoardSnapshot(onTable: [
                PositionPlayBall.cueKey: CanvasPoint(x: 0.82, y: 0.25),
                "_1": CanvasPoint(x: 0.30, y: 0.22), "_8": CanvasPoint(x: 0.4, y: 0.38)])
        case "cueAccess", "cueAccessRoom", "cueAccessHigh", "cueAccessRear", "cueAccessMove":
            fixtureDraft.phase = .playing
            fixtureDraft.ruleState.assignedGroup = .solid
            fixtureDraft.board = BoardSnapshot(onTable: [
                PositionPlayBall.cueKey: CanvasPoint(x: (["cueAccessRoom", "cueAccessMove"].contains(fixture) ? 0.1 : fixture == "cueAccessHigh" ? Double(AngleSceneCalculator.ballRadius) : 0.045) / 2.54, y: 0.25),
                "_1": CanvasPoint(x: 0.60, y: 0.25), "_8": CanvasPoint(x: 0.75, y: 0.35)])
            if fixture == "cueAccessMove" { fixtureDraft.ruleState.cuePlacement = .anywhere }
            if fixture == "cueAccessRear" {
                fixtureDraft.board=BoardSnapshot(onTable:[
                    PositionPlayBall.cueKey:CanvasPoint(x:0.4,y:0.25),
                    "_2":CanvasPoint(x:0.4-Double(2*AngleSceneCalculator.ballRadius)/2.54,y:0.25),
                    "_1":CanvasPoint(x:0.6,y:0.25),"_8":CanvasPoint(x:0.75,y:0.35)])
            }
        case "progress", "progressLegalRail":
            fixtureDraft.phase = .playing
            fixtureDraft.shotCount = 2
            fixtureDraft.foulCount = 1
            if fixture == "progressLegalRail" {
                let longRailCenter = AngleSceneCalculator.innerWidth / 2 - AngleSceneCalculator.ballRadius
                let cue = AngleSceneCalculator.sceneToNormalized(position: .init(x: 0, y: 0, z: longRailCenter))
                let eight = AngleSceneCalculator.sceneToNormalized(position: .init(x: 0, y: 0, z: 0.4))
                fixtureDraft.board?.onTable[PositionPlayBall.cueKey] = board.onTable[PositionPlayBall.cueKey].map {
                    CanvasPoint(x: $0.x, y: Double(cue.y))
                }
                fixtureDraft.board?.onTable[defaultGame.terminalBallKey] = board.onTable[defaultGame.terminalBallKey].map {
                    CanvasPoint(x: $0.x, y: Double(eight.y))
                }
            }
        case "failed":
            fixtureDraft.phase = .failed
            fixtureDraft.shotCount = 3
            fixtureDraft.foulCount = 1
        case "manual":
            fixtureDraft.phase = .manualRacked
            fixtureDraft.board = nil
        default:
            return
        }
        store.saveDraft(fixtureDraft)
        #endif
    }
}
