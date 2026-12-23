import SwiftUI
import SwiftData
import SceneKit

// Shared range training; submission freezes the user line for geometric comparison.

@MainActor
final class AimPointSceneQuizViewModel: TeachingCameraHost {

    enum Phase { case aiming, showingResult }

    struct RoundResult {
        let errorMM: Double?
    }

    // MARK: - Published

    @Published private(set) var phase: Phase = .aiming
    @Published private(set) var isRetrying = false
    @Published private(set) var question: AngleQuestion?
    @Published private(set) var targetBallNumber: Int = 8
    @Published private(set) var sessionResults: [RoundResult] = []
    @Published private(set) var lastErrorMM: Double?
    @Published var run = SceneTrainingRun()
    @Published var showSettings = false
    @Published var finished = false
    @Published var generationError: String?
    @Published private(set) var showAngleHint = false
    @Published private(set) var lastScore: SceneAimScore?
    @Published private(set) var answerCloseupSnapshot: AimCloseupSnapshot?
    /// v23：毫米口径轮增益（°/pt）；默认旧值，redraw 后刷新。
    @Published private(set) var aimWheelDegreesPerPoint: Float = AimWheelGain.defaultDegreesPerPoint
    /// v23：近区 ∧ 正在改瞄准时非 nil → 显示特写 HUD。
    @Published private(set) var closeupSnapshot: AimCloseupSnapshot?
    /// v23.4：特写粗角位（chrome 让位 / 动画键）。
    @Published private(set) var closeupCorner: AimCloseupPlacement.Corner = .topTrailing
    /// 落库失败的可见错误态（nil = 无错误）。禁止静默丢题。
    @Published private(set) var saveErrorMessage: String?
    /// 落库失败但已保留的成绩，供重试；用户答案始终留在 `sessionResults`。
    @Published private(set) var unsavedResults: [AngleTestResult] = []

    @Published var cameraMode: AngleTrainingScene.CameraMode = .topDown2D
    @Published var cameraTransitionBusy = false
    @Published var temporaryTopDownActive = false
    @Published var topDownContentRevision = 0
    var topDownSelectionChanged = false
    var targetNode: SCNNode? { scene.targetBallNodes.first }
    var selectedPocketIndex: Int { question?.pocketIndex ?? -1 }
    var currentPlayerAim: SCNVector3? { question == nil ? nil : aimDir }
    var permitsFirstPersonAddress: Bool { question != nil && scene.cueStick?.rootNode.isHidden == false }
    let scene = AngleTrainingScene(trajectoryWidths: .interactiveTable)
    let limiter: AngleUsageLimiter
    /// "aimPoint2D" / "aimPoint3D"
    var quizTypeLabel = "aimPoint2D"

    private var lineNodes: [SCNNode] = []
    private var repository: AngleTestRepositoryProtocol?
    #if DEBUG
    var mergeDiagnostic: String {
        let payload: [String: Any] = ["session": run.id.uuidString, "question": run.current?.id.uuidString ?? "",
            "phase": String(describing: phase), "view": cameraMode == .perspective3D ? "3D" : "2D",
            "used": limiter.questionsUsedToday, "answers": run.firstAnswers.count,
            "input": [aimDir.x, aimDir.z]]
        return (try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
    #endif
    private var persistence: SceneTrainingPersistence?
    private var restoringCheckpoint = false
    private enum CheckpointRetry { case read, draft, submit, view(Bool), practice }
    private var checkpointRetry: CheckpointRetry?
    private var checkpointOwner: String?
    private let checkpointRoot: URL?
    @Published private(set) var presentation = TrainingPresentation(is3D: false)
    @Published private(set) var isSaving = false
    var hasSavedSession: Bool { persistence?.current?.run.current != nil }
    var canAdvance: Bool { !isSaving && unsavedResults.isEmpty && checkpointRetry == nil }

    /// 用户瞄准方向（XZ 单位向量）。
    private var aimDir = SCNVector3(1, 0, 0)
    private var proximityWasNear = false
    private lazy var closeupGate: AimCloseupGate = {
        let gate = AimCloseupGate()
        gate.onSnapshotChange = { [weak self] in self?.closeupSnapshot = $0 }
        return gate
    }()

    init(limiter: AngleUsageLimiter, initial3D: Bool? = nil, checkpointRoot: URL? = nil) {
        self.limiter = limiter
        self.checkpointRoot = checkpointRoot
        if let initial3D {
            cameraMode = TablePreferencesStore.shared.beginTraining(.aimPoint, source3D: initial3D) ? .perspective3D : .topDown2D
        }
    }

    func configure(context: ModelContext) {
        repository = LocalAngleTestRepository(context: context)
        loadCheckpoint()
    }

    /// 直接注入仓储（测试用失败仓储覆盖保存失败路径）。
    func configure(repository: AngleTestRepositoryProtocol) {
        self.repository = repository
    }

    /// Reads only this owner's checkpoint. A failed read cannot turn into a new run.
    func loadCheckpoint() {
        let owner = CurrentOwnerContext.shared.ownerKey
        checkpointOwner = owner
        do {
            persistence = try SceneTrainingPersistence(project: .aimPoint, owner: owner, root: checkpointRoot)
            checkpointRetry = nil
            if unsavedResults.isEmpty { saveErrorMessage = nil }
        } catch {
            persistence = nil
            checkpointFailed(error, retry: .read)
        }
    }

    var canStartFreshCheckpoint: Bool {
        if case .read? = checkpointRetry { return true }
        return false
    }
    /// Explicit new setup preserves every previous session file. Only a successful
    /// subsequent start writes a new session ID.
    func beginNewCheckpoint() {
        guard canStartFreshCheckpoint, let owner = checkpointOwner, owner == CurrentOwnerContext.shared.ownerKey else { return }
        do {
            persistence = try SceneTrainingPersistence(project: .aimPoint, owner: owner, root: checkpointRoot, resume: false)
            checkpointRetry = nil; saveErrorMessage = nil
        } catch { checkpointFailed(error, retry: .read) }
    }

    private func checkpointFailed(_ error: Error, retry: CheckpointRetry) {
        PracticeRecoveryDiagnostics.record(error, stage: "aimPoint.checkpoint")
        checkpointRetry = retry
        checkpointOwner = CurrentOwnerContext.shared.ownerKey
        if case .read = retry { saveErrorMessage = "暂时无法继续上次练习，请重试或重新设置。" }
        else { saveErrorMessage = "本次操作未能保存，请重试。" }
    }

    // MARK: - Setup

    func setupScene(cameraMode: AngleTrainingScene.CameraMode, autoStart: Bool = true) {
        self.cameraMode = cameraMode
        scene.configureReferenceTableRendering()
        scene.configureShotAwareCamera()
        scene.setupScene(enhancedRendering: false)
        scene.setupVisualizationNodes()
        _ = scene.addPocketMarkers()
        configureTeachingCamera(policy: .p01Replayable)
        scene.setCameraMode(cameraMode, animated: false)
        if autoStart { startTest() }
    }

    // MARK: - Question lifecycle

    @discardableResult func startTest(configuration: SceneTrainingConfiguration = .init(), questions: [SceneTrainingQuestion] = []) -> Bool {
        guard canAdvance, limiter.isPremium || !configuration.freePractice else { return false }
        let next = SceneTrainingRun(configuration: configuration, queue: questions)
        nextQuestion(starting: next)
        return run.id == next.id && run.current != nil
    }

    func nextQuestion(starting newRun: SceneTrainingRun? = nil) {
        guard canAdvance else { return }
        var next = newRun ?? run
        guard !next.canFinish, !limiter.isLimitReached, limiter.isPremium || !next.configuration.freePractice else {
            if newRun == nil { finish() }; return
        }
        do {
            let q = try next.next(), number = Int.random(in: 1...15)
            guard let id = next.current?.id, limiter.reserve(questionID: id, replacing: newRun == nil ? nil : run.current?.id) else { generationError = limiter.quotaError ?? "今日题量已用完"; return }
            var installed = false
            defer {
                if !installed {
                    limiter.release(questionID: id)
                    if newRun != nil, let oldID = run.current?.id { _ = limiter.reserve(questionID: oldID, admitted: true) }
                }
            }
            var views = newRun == nil ? presentation : TrainingPresentation(is3D: cameraMode == .perspective3D)
            let mode = views.current; views.observe(mode, questionID: id)
            let cue = AngleSceneCalculator.normalizedToScene(point: q.cueBall, surfaceY: 0)
            let target = AngleSceneCalculator.normalizedToScene(point: q.targetBall, surfaceY: 0)
            try persistence?.save(run: next, presentation: views, targetNumber: number, direction: .init(normalizedXZ(from: cue, to: target)))
            if newRun != nil { sessionResults = [] }
            installed = true
            run = next; presentation = views; finished = false; generationError = nil
            endTemporaryTopDown(); applyQuestion(q, number: number)
        } catch { PracticeRecoveryDiagnostics.record(error, stage: "aimPoint.next"); generationError = "暂时无法准备题目，请重试。" }
    }

    private func applyQuestion(_ q: AngleQuestion, number: Int) {
        clearLines()
        scene.hideCueStick()
        scene.hideAllVisualization()
        question = q
        targetBallNumber = number

        let surfaceY = scene.surfaceY
        let cuePos = AngleSceneCalculator.normalizedToScene(point: q.cueBall, surfaceY: surfaceY)
        let targetPos = AngleSceneCalculator.normalizedToScene(point: q.targetBall, surfaceY: surfaceY)
        scene.applyBallLayout(cueBallPosition: cuePos, targetBallNumber: targetBallNumber,
                              targetPosition: targetPos)

        scene.setPracticePocketRoles(current: q.pocketIndex, next: nil)
        scene.confirmRolePocketSelection(at: q.pocketIndex)

        // 条 9.4：瞄准线初始 = 母球-目标球中心连线。
        aimDir = normalizedXZ(from: cuePos, to: targetPos)
        isRetrying = false
        lastErrorMM = nil
        showAngleHint = false
        lastScore = nil
        answerCloseupSnapshot = nil
        proximityWasNear = false
        closeupGate.reset()
        phase = .aiming
        redrawLines()
        applyAimingPoseIfNeeded()
    }

    // MARK: - Aiming input

    /// 手指粗调：朝台面世界点瞄准（条 9.3 / §1.5 指哪打哪）。
    func aimToward(worldPoint: SCNVector3) {
        guard phase == .aiming, let cue = scene.cueBallNode else { return }
        let dir = normalizedXZ(from: cue.position, to: worldPoint)
        guard dir.x != 0 || dir.z != 0 else { return }
        aimDir = dir
        closeupGate.noteAimChanged()
        redrawLines(); saveDraft()
    }

    /// 刻度轮微调（度）。
    func nudgeAim(byDegrees delta: Float) {
        guard phase == .aiming else { return }
        let rad = delta * .pi / 180
        let cosD = cosf(rad), sinD = sinf(rad)
        aimDir = SCNVector3(aimDir.x * cosD - aimDir.z * sinD, 0,
                            aimDir.x * sinD + aimDir.z * cosD)
        redrawLines(); saveDraft()
    }

    var canNudgeP01DraftAim: Bool {
        phase == .aiming && canAdvance && question != nil && !finished && !showSettings
            && !temporaryTopDownActive && cameraMode == .perspective3D
            && scene.cameraRig?.p01AnchoredTransitions == true && scene.cameraRig?.overviewControlSelected == false
    }

    func nudgeP01DraftAim(byDegrees delta: Float) {
        guard phase == .aiming, canAdvance, question != nil, !finished, !showSettings,
              !temporaryTopDownActive, delta.isFinite, delta != 0 else { return }
        guard cameraMode == .perspective3D, let rig = scene.cameraRig, rig.p01AnchoredTransitions,
              let cue = scene.cueBallNode, !cue.isHidden else {
            nudgeAim(byDegrees: delta)
            return
        }
        let aim = AngleSceneCalculator.rotatedAim(aimDir, byDegrees: delta)
        rig.followP01TableAim(cue: cue.position, aim: aim, fallbackStrike: {
            CueStroke.strikePosition(cue: cue.position, aim: aim, spinX: 0)
        }) {
            nudgeAim(byDegrees: delta)
        }
    }

    func setAimWheelDragging(_ active: Bool) {
        closeupGate.setDragging(active)
    }

    func setAimTableDragging(_ active: Bool) {
        closeupGate.setDragging(active, source: .table)
    }

    // MARK: - Submit（条 9.6/9.7，G1 口径）

    func submit() {
        guard phase == .aiming, (!run.submitted || isRetrying), canAdvance, let q = question,
              let questionID = run.current?.id, (isRetrying || limiter.reserve(questionID: questionID, admitted: true)),
              let cue = scene.cueBallNode, let target = scene.targetBallNodes.first else { return }
        let surfaceY = scene.surfaceY

        // 正确瞄准方向：母球 → 假想球（有效入袋点模型）。
        let aimPoint = AngleSceneCalculator.effectivePocketAimPoint(
            targetBall: target.position, pocketIndex: q.pocketIndex, surfaceY: surfaceY
        )
        let ghost = AngleSceneCalculator.ghostBallPosition(
            targetBall: target.position, pocket: aimPoint,
            ballRadius: AngleSceneCalculator.ballRadius
        )
        let correctDir = normalizedXZ(from: cue.position, to: ghost)

        let score = SceneAimScore.measure(cue: cue.position, target: target.position, ghost: ghost, direction: aimDir)
        if isRetrying {
            do { try persistence?.save(run: run, presentation: presentation, targetNumber: targetBallNumber,
                direction: .init(aimDir), hintVisible: showAngleHint,
                aimPractice: .init(isRetrying: true, showingResult: true, score: score)) }
            catch { checkpointFailed(error, retry: .submit); return }
            lastScore = score; lastErrorMM = score.millimetres
            phase = .showingResult; endTemporaryTopDown(); redrawLines()
            answerCloseupSnapshot = makeCloseupSnapshot(cue: cue.position, target: target.position, band: .contact, standardDirection: correctDir)
            BTFeedback.quiz(errorMM: score.millimetres ?? 100)
            return
        }
        var nextRun = run, nextPresentation = presentation
        nextPresentation.current = .init(is3D: cameraMode == .perspective3D)
        nextPresentation.accept(questionID: questionID, at: Date(), premium: limiter.isPremium)
        var metadata = run.metadata(unit: "mm", direction: aimDir, score: score)
        metadata?.project = .aimPoint; metadata?.view = nextPresentation.current
        metadata?.observedViews = nextPresentation.observed[questionID]; metadata?.receipt = nextPresentation.receipts[questionID]
        nextRun.record(error: score.millimetres.map(abs), signedError: score.straight ? nil : score.millimetres, angle: q.actualAngle)
        let result = AngleTestResult(actualAngle: 0, userAngle: score.millimetres ?? 0,
            pocketType: q.pocketType.rawValue, quizType: cameraMode == .perspective3D ? "aimPoint3D" : "aimPoint2D",
            errorMM: score.millimetres ?? 0, ownerKey: CurrentOwnerContext.shared.ownerKey)
        result.trainingMetadataJSON = metadata?.json
        do { try persistence?.save(run: nextRun, presentation: nextPresentation, targetNumber: targetBallNumber,
            direction: .init(aimDir), aimPractice: .init(isRetrying: false, showingResult: true, score: score), accepting: SavedTrainingAnswer(result)) }
        catch { checkpointFailed(error, retry: .submit); return }
        run = nextRun; presentation = nextPresentation; lastScore = score; lastErrorMM = score.millimetres
        sessionResults.append(.init(errorMM: score.millimetres))
        if persistence != nil, let receipt = metadata?.receipt { _ = limiter.reconcile(receipt) }
        BTFeedback.quiz(errorMM: score.millimetres ?? 100)
        phase = .showingResult; endTemporaryTopDown(); redrawLines()
        answerCloseupSnapshot = makeCloseupSnapshot(cue: cue.position, target: target.position, band: .contact, standardDirection: correctDir)
        isSaving = true
        Task { await persist(result) }
    }

    var canRetry: Bool { run.submitted && phase == .showingResult && canAdvance && !cameraTransitionBusy && !temporaryTopDownActive && !finished }
    private var practiceCheckpoint: AimPracticeCheckpoint {
        .init(isRetrying: isRetrying, showingResult: phase == .showingResult, score: lastScore)
    }
    func retry() {
        guard canRetry else { return }
        do { try persistence?.save(run: run, presentation: presentation, targetNumber: targetBallNumber,
            direction: .init(aimDir), hintVisible: false,
            aimPractice: .init(isRetrying: true, showingResult: false, score: nil)) }
        catch { checkpointFailed(error, retry: .practice); return }
        isRetrying = true; phase = .aiming; showAngleHint = false
        lastScore = nil; lastErrorMM = nil; answerCloseupSnapshot = nil
        closeupGate.reset(); redrawLines()
    }

    func toggleAngleHint() {
        guard phase == .aiming else { return }
        showAngleHint.toggle()
        if showAngleHint && !isRetrying { run.assistance.insert("angleHint") }
        saveDraft()
    }

    func markObservation() {
        if phase == .aiming && !isRetrying && cameraMode == .perspective3D { run.assistance.insert("observation"); saveDraft() }
    }


    func finish() {
        guard canAdvance else { return }
        endTemporaryTopDown(); finished = true; saveDraft()
        if !run.submitted, let id = run.current?.id { limiter.release(questionID: id) }
    }

    /// 重试此前失败的落库；失败仍会重新置错误态。
    func retryFailedSaves() {
        if let retry = checkpointRetry {
            guard checkpointOwner == CurrentOwnerContext.shared.ownerKey else { return }
            checkpointRetry = nil; saveErrorMessage = nil
            switch retry {
            case .read: loadCheckpoint()
            case .draft: saveDraft()
            case .submit: submit()
            case .view(let is3D): _ = switchTrainingView(to: is3D)
            case .practice: self.retry()
            }
            if checkpointRetry == nil, !unsavedResults.isEmpty { retryFailedSaves() }
            return
        }
        let pending = unsavedResults
        guard !pending.isEmpty else { return }
        unsavedResults = []
        saveErrorMessage = nil; isSaving = true
        Task {
            for result in pending { await persist(result) }
        }
    }

    private func persist(_ result: AngleTestResult) async {
        defer { isSaving = false }
        guard let repository else { return }
        let owner = result.ownerKey
        do {
            try await repository.save(result)
            guard owner == CurrentOwnerContext.shared.ownerKey else { return }
            if let receipt = result.trainingMetadata?.receipt { _ = limiter.reconcile(receipt) }
            try persistence?.acknowledge(result.id)
            unsavedResults.removeAll { $0.id == result.id }
            if checkpointRetry == nil, unsavedResults.isEmpty { saveErrorMessage = nil }
        } catch {
            guard owner == CurrentOwnerContext.shared.ownerKey else { return }
            if !unsavedResults.contains(where: { $0.id == result.id }) { unsavedResults.append(result) }
            saveErrorMessage = AngleResultSaveFailure.message(error)
        }
    }
    func saveDraft() {
        guard !restoringCheckpoint, checkpointRetry == nil, run.current != nil, let persistence else { return }
        do { try persistence.save(run: run, presentation: presentation, targetNumber: targetBallNumber,
            direction: .init(aimDir), finished: finished, hintVisible: showAngleHint, aimPractice: practiceCheckpoint) }
        catch { checkpointFailed(error, retry: .draft) }
    }
    @discardableResult func switchTrainingView(to is3D: Bool) -> Bool {
        guard canAdvance, !cameraTransitionBusy, !temporaryTopDownActive else { return false }
        closeupGate.setDragging(false); closeupGate.setDragging(false, source: .table)
        var next = presentation
        next.observe(.init(is3D: cameraMode == .perspective3D), questionID: run.current?.id)
        next.current = .init(is3D: is3D); let mode = next.current; next.observe(mode, questionID: run.current?.id)
        do { try persistence?.save(run: run, presentation: next, targetNumber: targetBallNumber, direction: .init(aimDir), finished: finished, hintVisible: showAngleHint, aimPractice: practiceCheckpoint) }
        catch { checkpointFailed(error, retry: .view(is3D)); return false }
        presentation = next; quizTypeLabel = is3D ? "aimPoint3D" : "aimPoint2D"
        setCameraMode(is3D ? .perspective3D : .topDown2D); redrawLines()
        return true
    }
    func trainingObservedTopDown() {
        if phase == .aiming && !isRetrying { run.assistance.insert("observation") }
        presentation.observe(.twoD, questionID: run.current?.id); saveDraft()
    }
    func restoreSession() {
        guard let saved = persistence?.current, let question = saved.run.current?.geometry else { return }
        restoringCheckpoint = true
        defer { restoringCheckpoint = false }
        applyQuestion(question, number: saved.targetNumber)
        run = saved.run; presentation = saved.presentation; aimDir = saved.direction?.vector ?? aimDir
        sessionResults = saved.answers.map { .init(errorMM: $0.trainingMetadata?.score?.millimetres) }
        isRetrying = saved.aimPractice?.isRetrying ?? false
        lastScore = isRetrying ? saved.aimPractice?.score : saved.lastAnswer?.trainingMetadata?.score; lastErrorMM = lastScore?.millimetres
        setCameraMode(presentation.current.is3D ? .perspective3D : .topDown2D)
        quizTypeLabel = presentation.current.is3D ? "aimPoint3D" : "aimPoint2D"
        showAngleHint = saved.hintVisible ?? false
        finished = saved.finished; phase = (saved.aimPractice?.showingResult ?? run.submitted) ? .showingResult : .aiming; redrawLines()
        if phase == .showingResult, let cue = scene.cueBallNode, let target = targetNode {
            let pocket = AngleSceneCalculator.effectivePocketAimPoint(targetBall: target.position, pocketIndex: question.pocketIndex, surfaceY: scene.surfaceY)
            let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: target.position, pocket: pocket, ballRadius: AngleSceneCalculator.ballRadius)
            answerCloseupSnapshot = makeCloseupSnapshot(cue: cue.position, target: target.position, band: .contact,
                standardDirection: normalizedXZ(from: cue.position, to: ghost))
        } else if !run.submitted, let id = run.current?.id { _ = limiter.reserve(questionID: id, admitted: true) }
        for receipt in presentation.receipts.values { _ = limiter.reconcile(receipt) }
        unsavedResults = saved.pending.map(\.result); retryFailedSaves()
    }
    func ownerChanged() {
        if let id = run.current?.id { limiter.release(questionID: id) }
        checkpointRetry = nil; checkpointOwner = nil; saveErrorMessage = nil
        persistence = nil; run = .init(); question = nil; sessionResults = []; lastScore = nil
        unsavedResults = []; showSettings = true; finished = false; clearLines(); scene.hideAllVisualization()
    }

    // MARK: - Line drawing

    private func redrawLines() {
        defer { topDownContentRevision &+= 1 }
        clearLines()
        guard let q = question,
              let cue = scene.cueBallNode, let target = scene.targetBallNodes.first else { return }
        let surfaceY = scene.surfaceY
        let y = surfaceY + AngleSceneCalculator.ballRadius

        // 进球线（条 9.2）：目标球 → 有效入袋点，绿色球用白线，其余保留球色虚线。
        let aimPoint = AngleSceneCalculator.effectivePocketAimPoint(
            targetBall: target.position, pocketIndex: q.pocketIndex, surfaceY: surfaceY
        )
        lineNodes.append(scene.addDashedLine(
            from: SCNVector3(target.position.x, y, target.position.z),
            to: SCNVector3(aimPoint.x, y, aimPoint.z),
            color: TrajectoryStyle.TrainingAssist.potColor(forNumber: targetBallNumber), radius: scene.trajectoryWidths.mainRadius, placement: .table
        ))

        // 辅助线（G1）：过目标球心、垂直于**用户瞄准线**，随瞄准旋转，白色细虚线。
        // 它与瞄准线的交点即 G1 瞄准点（垂足）。
        let n = SCNVector3(-aimDir.z, 0, aimDir.x)
        let auxHalf = AngleSceneCalculator.ballRadius * 7
        lineNodes.append(scene.addDashedLine(
            from: SCNVector3(target.position.x - n.x * auxHalf, y, target.position.z - n.z * auxHalf),
            to: SCNVector3(target.position.x + n.x * auxHalf, y, target.position.z + n.z * auxHalf),
            color: TrajectoryStyle.hintColor, radius: scene.trajectoryWidths.hintRadius, dash: TrajectoryStyle.hintDash, gap: TrajectoryStyle.hintGap, placement: .table
        ))

        // 用户瞄准线（Q7.1）：白色实线。未接触目标球 → 延伸库边；接触（垂距 < R）→ 停在
        // 射线与球面第一交点（接触点）；垂足用青蓝小点、接触点用橙黄小点。
        let userRes = aimLineResolution(cue: cue.position, target: target.position, dir: aimDir)
        lineNodes.append(scene.addLine(
            from: SCNVector3(cue.position.x, y, cue.position.z),
            to: scenePoint(userRes.lineEnd, y: y),
            color: TrajectoryStyle.TrainingAssist.aimLine, radius: scene.trajectoryWidths.mainRadius, placement: .table
        ))
        if userRes.touchesBall {
            lineNodes.append(scene.addAimPointMarker(at: scenePoint(userRes.aimPoint, y: y),
                                                     color: TrajectoryStyle.TrainingAssist.aimPoint,
                                                     radius: TrajectoryStyle.TrainingAssist.aimPointRadius, isOverlay: true))
            if let contact = userRes.contactPoint {
                lineNodes.append(scene.addAimPointMarker(at: scenePoint(contact, y: y),
                                                         color: TrajectoryStyle.TrainingAssist.contactPoint,
                                                         radius: TrajectoryStyle.TrainingAssist.aimPointRadius, isOverlay: true))
            }
        }

        // C5 / D-v19-1：瞄准及结果停留阶段同现球杆；沿用户 aim，spinX:0 与出杆一致。
        if phase == .aiming || phase == .showingResult {
            scene.updateCueStick(
                cueBallPosition: CueStroke.strikePosition(cue: cue.position, aim: aimDir, spinX: 0),
                aimDirection: aimDir
            )
        }

        if phase == .aiming {
            updateAimAssistState(cue: cue.position, target: target.position)
        } else {
            proximityWasNear = false
            closeupGate.reset()
            aimWheelDegreesPerPoint = AimWheelGain.defaultDegreesPerPoint
        }
    }

    /// v23 / v23.4：毫米增益 + 近区特写（与 `redrawLines` **同源用户层**，紧取景放大）。
    private func updateAimAssistState(cue: SCNVector3, target: SCNVector3) {
        let cueP = xzPoint(cue)
        let targetP = xzPoint(target)
        let dirP = xzPoint(aimDir)
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        let sample = AimProximityMath.advance(
            cue: cueP, direction: dirP, target: targetP,
            ballRadius: r, previouslyNear: proximityWasNear)
        proximityWasNear = sample.isNear

        let d = hypotf(target.x - cue.x, target.z - cue.z)
        aimWheelDegreesPerPoint = AimWheelGain.degreesPerPoint(distanceMeters: d)

        guard sample.isNear else {
            closeupGate.update(.init(snapshot: nil, isNear: false))
            return
        }

        closeupGate.update(.init(snapshot: makeCloseupSnapshot(cue: cue, target: target, band: sample.band), isNear: true))
    }

    private func makeCloseupSnapshot(cue: SCNVector3, target: SCNVector3,
                                    band: AimProximityMath.Band, standardDirection: SCNVector3? = nil) -> AimCloseupSnapshot? {
        guard let q = question else { return nil }
        let cueP = xzPoint(cue), targetP = xzPoint(target)
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        let userRes = aimLineResolution(cue: cue, target: target, dir: aimDir)
        // AimPoint 场景瞄准态不画假想球圈（仅线 + 垂线 + 触球标记）⇒ HUD 同步不发明 ghost。
        let potEnd = AngleSceneCalculator.effectivePocketAimPoint(
            targetBall: target, pocketIndex: q.pocketIndex, surfaceY: scene.surfaceY)
        let potEndP = xzPoint(potEnd)
        let halfL = CGFloat(scene.cameraRig?.tableOuterHalfLength
                            ?? ShotTableLayout.defaultHalfLength)
        let halfW = CGFloat(scene.cameraRig?.tableOuterHalfWidth
                            ?? ShotTableLayout.defaultHalfWidth)
        let focusNorm = AimCloseupPlacement.focusNormInRotatedTopDown(
            worldXZ: targetP, halfLength: halfL, halfWidth: halfW)
        // Fresh pick when HUD was hidden — default corner + hysteresis otherwise
        // pins the loupe on the object ball (FL-028). Leading column blocked by
        // the aim wheel / thumb. Center is offset from the focus (D-v23-5‴),
        // not pinned to a screen corner.
        closeupCorner = AimCloseupPlacement.corner(
            focusNorm: focusNorm,
            previous: closeupSnapshot != nil ? closeupCorner : nil,
            blockedSide: .leading)

        let cueInFrame = hypot(cueP.x - targetP.x, cueP.y - targetP.y) < r * 3.2 * 1.35
        // Both answer rays start at the actual cue center. Extend beyond the loupe,
        // never translate a parallel copy of the submitted direction to the answer point.
        let rayLength = hypot(targetP.x - cueP.x, targetP.y - cueP.y) + 2 * r * 3.2
        func answerRay(_ direction: SCNVector3) -> AimCloseupSegment {
            let length = hypot(CGFloat(direction.x), CGFloat(direction.z))
            return AimCloseupSegment(start: cueP, end: CGPoint(
                x: cueP.x + CGFloat(direction.x) / length * rayLength,
                y: cueP.y + CGFloat(direction.z) / length * rayLength))
        }
        let snap = AimCloseupSnapshot(
            band: band,
            focus: targetP,
            ballRadius: r,
            halfWorld: r * 3.2,
            showsTargetBall: true,
            targetBallNumber: targetBallNumber,
            cue: cueInFrame ? cueP : nil,
            aimLine: standardDirection == nil ? AimCloseupSegment(start: cueP, end: userRes.lineEnd) : answerRay(aimDir),
            potLine: AimCloseupSegment(start: targetP, end: potEndP),
            ghost: nil,
            aimPointMarker: userRes.touchesBall ? userRes.aimPoint : nil,
            contactMarker: userRes.touchesBall ? userRes.contactPoint : nil,
            standardAimLine: standardDirection.map(answerRay),
            showMissCaption: standardDirection == nil && band == .skim,
            usesTrainingAssistStyle: true,
            focusNorm: focusNorm,
            // D-v23-5.1：进球线/袋口 + 瞄准线避让；方位走空象限。
            sightKeepout: .fromWorld(
                object: targetP, pocket: potEndP,
                halfLength: halfL, halfWidth: halfW,
                cue: cueP, aimEnd: userRes.lineEnd),
            shotDirection: xzPoint(aimDir)
        )
        return snap.withCenterReferences(cue: cueP)
    }

    private func clearLines() {
        for node in lineNodes { node.removeFromParentNode() }
        lineNodes.removeAll()
    }

    // MARK: - Geometry helpers

    private func normalizedXZ(from a: SCNVector3, to b: SCNVector3) -> SCNVector3 {
        let dx = b.x - a.x, dz = b.z - a.z
        let len = sqrtf(dx * dx + dz * dz)
        guard len > 1e-5 else { return SCNVector3(1, 0, 0) }
        return SCNVector3(dx / len, 0, dz / len)
    }

    /// 用户/正确瞄准线的白线终点 + 红点解析（Q7.1，纯几何真源 `AimLineGeometry`）。
    /// 未接触目标球时延伸的库边终点用 `rayToInnerRail`（V1 共享，各方向缩一颗球半径）。
    private func aimLineResolution(cue: SCNVector3, target: SCNVector3,
                                   dir: SCNVector3) -> AimLineGeometry.Resolution {
        let railEnd = AngleSceneCalculator.rayToInnerRail(from: cue, dir: dir)
        return AimLineGeometry.resolve(
            cue: xzPoint(cue), dir: xzPoint(dir), target: xzPoint(target),
            ballRadius: CGFloat(AngleSceneCalculator.ballRadius),
            railEnd: xzPoint(railEnd))
    }

    /// SceneKit 水平面 XZ → 平面点（AimPointGeometry 入参约定：x→x，z→y）。
    private func xzPoint(_ v: SCNVector3) -> CGPoint {
        CGPoint(x: CGFloat(v.x), y: CGFloat(v.z))
    }

    /// 平面点（x→X，y→Z）→ SceneKit 世界点（贴台面高度 `y`）。`xzPoint` 的逆。
    private func scenePoint(_ p: CGPoint, y: Float) -> SCNVector3 {
        SCNVector3(Float(p.x), y, Float(p.y))
    }

    // MARK: - Camera（3D 站位视角随题取景）

    func applyAimingPoseIfNeeded() {
        guard cameraMode == .perspective3D, phase == .aiming else { return }
        let view = permitsFirstPersonAddress && scene.cameraRig?.twoViewMode == .firstPerson
            ? CameraRig.PlayerView.firstPerson : .thirdPerson
        requestPlayerView(view, animated: false, resetThirdPerson: view == .thirdPerson)
    }

    func stopTraining() {
        saveDraft(); endTemporaryTopDown()
        closeupGate.reset()
    }

    // MARK: - Stats

    var sessionMeanAbsMM: Double {
        guard !sessionResults.isEmpty else { return 0 }
        let values = sessionResults.compactMap { $0.errorMM }.map(abs)
        return values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }
}

// MARK: - View

struct AimPointSceneTrainingView: View {
    @Environment(\.cueLanguage) private var layoutLanguage
    @Environment(\.scenePhase) private var scenePhase
    @State private var editingControlLayout = false
    @State private var scenePausedBeforeLayout = false
    @State private var observingCamera = false
    @State private var pocketPreviewHeld = false
    @State private var draggingAimWheel = false
    @State private var draggingAimTable = false
    @State private var protectedCloseupFrames: [CGRect] = []
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @StateObject private var vm: AimPointSceneQuizViewModel
    @StateObject private var fps = TableFPSReadoutState()
    @StateObject private var resultNotices = BTRuleNoticeCenter()
    @ObservedObject private var preferences = UserPreferences.shared
    @ObservedObject private var owner = CurrentOwnerContext.shared
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    private var preferencePage: TablePreferencePage { is3D ? .aimPointScene3D : .aimPointScene2D }
    private var pagePreferences: TablePreferenceSnapshot { tablePreferences.snapshot(for: preferencePage) }
    private func applyPagePreferences() {
        let next = pagePreferences
        if let previous = vm.scene.tablePreferences,
           previous.enabled(.view3D) != next.enabled(.view3D),
           is3D != next.enabled(.view3D) {
            guard !editingControlLayout, vm.switchTrainingView(to: next.enabled(.view3D)) else { return }
        }
        vm.scene.tablePreferencePage = preferencePage
        vm.scene.tablePreferences = next
        vm.scene.setTableGridVisible(pagePreferences.enabled(.grid))
    }
    private func togglePreference(_ field: TablePreferenceField) {
        tablePreferences.apply(field, value: pagePreferences.enabled(field) ? 0 : 1, to: preferencePage)
        applyPagePreferences()
    }
    @State private var hasStarted = false
    @State private var hasAppeared = false
    @State private var scenePrepared = false
    @State private var showSubscription = false
    @State private var pendingRestart = false
    @State private var showMenu = false
    @State private var portrait = false
    private var usesPhone2DEntry: Bool { ScreenAnchoredCarpet.applies && !is3D }
    @State private var entryRendered = false
    @State private var cameraReadableFrame: CGRect?
    @State private var windowControls = UIEdgeInsets.zero
    @State private var windowSafeArea = UIEdgeInsets.zero
    @State private var systemStatusVisible = false

    init(initialCameraMode: AngleTrainingScene.CameraMode) {
        _vm = StateObject(wrappedValue: AimPointSceneQuizViewModel(limiter: .aimPointTraining, initial3D: initialCameraMode == .perspective3D))
    }
    private var is3D: Bool { vm.cameraMode == .perspective3D }
    private var cameraMode: AngleTrainingScene.CameraMode {
        is3D ? .perspective3D : (portrait ? .topDown2DRotated : .topDown2D)
    }
    private var title: String { TrainingProject.aimPoint.displayTitle(language: layoutLanguage) }
    private var canAim: Bool { vm.phase == .aiming && vm.canAdvance && !showMenu && !editingControlLayout && !vm.finished && !vm.showSettings }

    private var controlLayoutBusy: Bool {
        observingCamera || draggingAimWheel || draggingAimTable || vm.cameraTransitionBusy || vm.temporaryTopDownActive
            || vm.showSettings || vm.finished || vm.generationError != nil || vm.question == nil || vm.isSaving
    }
    private func endLayoutTouches() {
        observingCamera = false; draggingAimWheel = false; draggingAimTable = false
        vm.setAimWheelDragging(false); vm.setAimTableDragging(false)
    }

    private var showingTable: Bool { hasStarted && !vm.showSettings }

    var body: some View {
        ZStack {
            if showingTable {
                tableContent
                    .modifier(TableEntryRenderObserver(rendered: $entryRendered, enabled: usesPhone2DEntry))
                    .background(Color.black.ignoresSafeArea())
            }
            else { settingsContent }
        }
        .pocketPreviewShield(pocketPreviewHeld)
        .angleSaveErrorBanner(message: vm.canStartFreshCheckpoint ? nil : vm.saveErrorMessage) {
            vm.retryFailedSaves()
            if !hasStarted, vm.hasSavedSession {
                if !scenePrepared { vm.setupScene(cameraMode: cameraMode, autoStart: false); scenePrepared = true }
                vm.restoreSession(); hasStarted = true
            }
        }
        #if DEBUG
        .overlay(alignment: .topLeading) {
            if ProcessInfo.processInfo.arguments.contains("-trainingMerge.probe") {
                Color.clear.frame(width: 1, height: 1).accessibilityElement()
                    .accessibilityLabel("视图合并测试状态").accessibilityValue(vm.mergeDiagnostic)
                    .accessibilityIdentifier("aimPoint.mergeState").allowsHitTesting(false)
            }
        }
        #endif
        .trainingBackgroundMusic()
        .preference(key: TrainingActivityPausedKey.self, value: editingControlLayout)
        .onChange(of: editingControlLayout) { _, editing in
            if editing { scenePausedBeforeLayout = vm.scene.isPaused; vm.scene.isPaused = true }
            else { vm.scene.isPaused = scenePausedBeforeLayout }
        }
        .navigationTitle(showingTable ? title : layoutLanguage.text(.templateSettings))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar(showingTable ? .hidden : .visible, for: .navigationBar)
        .background { if hasStarted { DailyTableOrientation(landscape: !vm.showSettings, allowsTabletRotation: true, tableFrameReady: usesPhone2DEntry ? entryRendered : nil) } }
        .statusBarHidden(showingTable && UIDevice.current.userInterfaceIdiom != .pad)
        .onChange(of: vm.phase) { _, phase in
            if phase == .showingResult, let score = vm.lastScore {
                resultNotices.show(score.resultMessage(in: .simplified), tone: .info, priority: .ruling,
                                   localize: { _ in score.resultMessage(in: layoutLanguage) })
            } else { resultNotices.clear() }
        }
        .onChange(of: vm.showSettings) { _, showing in if showing { resultNotices.clear() } }
        .onDisappear { resultNotices.clear() }
        .onChange(of: tablePreferences.revision) { _, _ in applyPagePreferences() }
        .onChange(of: vm.cameraTransitionBusy) { _, busy in if !busy { applyPagePreferences() } }
        .onChange(of: vm.isSaving) { _, busy in if !busy { applyPagePreferences() } }
        .onAppear {
            applyPagePreferences()
            guard !hasAppeared else { return }
            hasAppeared = true
            vm.quizTypeLabel = is3D ? "aimPoint3D" : "aimPoint2D"
            vm.configure(context: modelContext)
            if vm.hasSavedSession {
                vm.setupScene(cameraMode: cameraMode, autoStart: false); scenePrepared = true
                vm.restoreSession(); hasStarted = true
            } else { vm.run.configuration = .load(for: vm.quizTypeLabel) }
        }
        .onDisappear {
            if editingControlLayout { vm.scene.isPaused = scenePausedBeforeLayout }
            endLayoutTouches(); vm.stopTraining()
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { endLayoutTouches(); vm.endTemporaryTopDown(); vm.saveDraft() } }
        .onChange(of: owner.ownerKey) { _, _ in
            vm.ownerChanged(); vm.configure(context: modelContext); hasStarted = false
        }
        .onReceive(subscriptionManager.$isPremium) { vm.limiter.isPremium = $0 }
        .sheet(isPresented: $showSubscription, onDismiss: {
            if pendingRestart && subscriptionManager.isPremium { vm.showSettings = true }
            pendingRestart = false
        }) { SubscriptionView().environmentObject(subscriptionManager) }
        .alert(layoutLanguage.text(.sceneQuizGeneration), isPresented: Binding(get: { vm.generationError != nil }, set: { if !$0 { vm.generationError = nil } })) {
            Button(layoutLanguage.text(.practiceRegenerate)) { vm.nextQuestion() }
            Button(layoutLanguage.text(.sceneQuizAdjust)) { vm.showSettings = true }
        } message: { Text(layoutLanguage.sceneQuizGenerationMessage(vm.generationError ?? "")) }
    }

    private var settingsContent: some View {
        SceneTrainingSettings(route: is3D ? "aimPoint3D" : "aimPoint2D", configuration: vm.run.configuration,
            restarting: hasStarted, recoveryIssue: vm.canStartFreshCheckpoint ? .readFailed : nil,
            onRetryRecovery: {
                vm.retryFailedSaves()
                if !hasStarted, vm.hasSavedSession {
                    if !scenePrepared { vm.setupScene(cameraMode: cameraMode, autoStart: false); scenePrepared = true }
                    vm.restoreSession(); hasStarted = true
                }
            }, onNewRecovery: vm.canStartFreshCheckpoint ? { vm.beginNewCheckpoint() } : nil,
            onStart: { configuration, questions in
                if !scenePrepared { vm.setupScene(cameraMode: cameraMode, autoStart: false); scenePrepared = true }
                guard vm.startTest(configuration: configuration, questions: questions) else { return }
                hasStarted = true; vm.showSettings = false
            }, onCancel: {
                if hasStarted { vm.showSettings = false } else { dismiss() }
            })
    }

    private var tableContent: some View {
        GeometryReader { geo in
            let extraTop = UIDevice.current.userInterfaceIdiom == .pad ? max(0, windowSafeArea.top - geo.safeAreaInsets.top) : 0
            let extraBottom = UIDevice.current.userInterfaceIdiom == .pad ? max(0, windowSafeArea.bottom - geo.safeAreaInsets.bottom) : 0
            let size = CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
                              height: max(0, geo.size.height - extraTop - extraBottom))
            tableTemplate(size: size, safe: max(geo.safeAreaInsets.leading, geo.safeAreaInsets.trailing))
                .frame(width: geo.size.width + geo.safeAreaInsets.trailing, alignment: .leading)
                .padding(.top, extraTop).padding(.bottom, extraBottom)
                .offset(x: -geo.safeAreaInsets.leading)
                .ignoresSafeArea(.container, edges: .trailing)
        }
    }

    private func tableTemplate(size: CGSize, safe: CGFloat) -> some View {
        let side = max(4, safe)
        let informationWidth = Self.informationWidth
        let keys = vm.question == nil ? [] : ["_\(vm.targetBallNumber)"]
        let halfL = vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength
        let halfW = vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth
        let reservation = DailyLayoutMetrics.FoundationReservation(width: size.width - 2 * side,
            targetCount: 1, chineseEightBall: false, titleWidth: 112, actionWidth: 138,
            prefersSeparateRow: size.height > size.width || size.height >= 600,
            separateWidth: size.width > size.height && size.height < 600 ? size.width - 2 * (side + 68) : nil)
        let f = DailyLayoutMetrics.Foundation(size: size, leadingSafeArea: safe, trailingSafeArea: safe,
            halfLength: halfL, halfWidth: halfW,
            instrumentHeight: DailyLayoutMetrics.Controls.initialInstrumentHeight, palette: reservation,
            trailingContentWidth: informationWidth)
        let informationFrame = CGRect(x: f.right.maxX - informationWidth, y: f.right.minY,
            width: informationWidth, height: f.right.height)
        let plan = DailyLayoutMetrics.Palette(size: size, sideInset: side, table: f.table,
            targetCount: keys.count, chineseEightBall: false, obstacles: [
                CGRect(x: side + windowControls.left, y: 0, width: 44, height: 44),
                CGRect(x: side + windowControls.left + 32, y: 5, width: 80, height: 34),
                CGRect(x: size.width - side - windowControls.right - 44, y: 0, width: 44, height: 44), f.left, informationFrame], capacityCount: 1,
            padPerspective: UIDevice.current.userInterfaceIdiom == .pad && is3D && !vm.temporaryTopDownActive)
        let titleWidth = BTTablePageTitleLayout.capacityWidth(title,
            maximumBallCount: 1, legacyWidth: 80,
            availableWidth: DailyLayoutMetrics.titleAvailableWidth(size: size, side: side,
                windowInsets: windowControls, table: f.table, palette: plan))
        let ppm = f.table.height / CGFloat(2 * (f.rotated ? halfL : halfW))
        let instruments = BTTeachingInstrumentLayout(foundation: f)
        let teachingLayout = BTTeachingPageLayout(stageSize: f.stage.size, rotated: f.rotated,
            pointsPerMetre: ppm, instruments: instruments, spinPadPresented: false)
        return ZStack(alignment: .topLeading) {
            DailyTemplateHeader(size: size, safe: safe, foundation: f, plan: plan,
                targets: keys, chineseEightBall: false, titleWidth: titleWidth, titleHeight: 34,
                windowControlInsets: windowControls, fps: fps, showsDeviceStatus: !systemStatusVisible,
                title: {
                    HStack(spacing: -12) {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left").font(.btTitle2)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }.accessibilityLabel(layoutLanguage.text(.back)).accessibilityIdentifier("aimPointTraining.back")
                        BTTablePageTitle(title, width: titleWidth, fitsLongText: true, maximumSingleLineUnits: 6)
                            .accessibilityIdentifier("training.pageTitle")
                    }.fixedSize(horizontal: true, vertical: false)
                }, actions: {
                    Button { showMenu = true } label: {
                        Image(systemName: BTIcon.menuCircle).font(.btTitle2).frame(width: 44, height: 44)
                            .background { BTHUDControlBackground(shape: Circle()) }
                    }.accessibilityLabel(layoutLanguage.text(.layoutMore)).accessibilityIdentifier("aimPointTraining.settings")
                }, ball: { key, diameter, height in
                    let selected = PositionPlayBall.number(for: key) == vm.targetBallNumber
                    PoolBallFace(key: key, diameter: diameter).opacity(BTBallPaletteState(.remaining, onTable: selected).opacity)
                        .overlay(Circle().stroke(selected ? BallRoleStyle.current.color : .clear, lineWidth: 2))
                        .frame(width: diameter + 2, height: height)
                        .accessibilityLabel(layoutLanguage.text(.tableNumberedBall).replacingOccurrences(of: "{number}", with: PositionPlayBall.shortLabel(for: key)))
                        .accessibilityValue(layoutLanguage.text(selected ? .sceneQuizTarget : .sceneQuizReference))
                        .accessibilityIdentifier("aimPointTraining.ball." + key)
                }, paletteMarker: { Color.clear.accessibilityElement().accessibilityLabel(layoutLanguage.text(.sceneQuizPalette)).accessibilityIdentifier("aimPointTraining.palette") })
                .background(DailyWindowControlInsets { controls, window, visible in
                    windowControls = controls; windowSafeArea = window; systemStatusVisible = visible
                }.allowsHitTesting(false))
            Color.clear.accessibilityElement().accessibilityLabel(layoutLanguage.text(.sceneQuizStage).replacingOccurrences(of: "{title}", with: title)).accessibilityIdentifier("aimPointTraining.stage")
                .frame(width: f.stage.width, height: f.stage.height)
                .background(GeometryReader { g in
                    Color.clear.preference(key: AimPointReadableFrame.self, value: g.frame(in: .global))
                })
                .position(x: f.stage.midX, y: f.stage.midY).allowsHitTesting(false)
            VStack(spacing: instruments.groupSpacing) {
                // Match the shared instrument entry. Statistics must not move the ruler.
                Color.clear.frame(height: instruments.topDiameter + 14)
                    .overlay { questionInformation }
                BTTeachingAimRuler(layout: instruments,
                    enabled: canAim && !vm.temporaryTopDownActive,
                    onNudge: { vm.nudgeP01DraftAim(byDegrees: $0) }, degreesPerPoint: vm.aimWheelDegreesPerPoint,
                    onDragActiveChanged: { draggingAimWheel = $0; vm.setAimWheelDragging($0) })
                    .accessibilityIdentifier("aimPointTraining.aimWheel")
                BTHUDCompactAction(title: layoutLanguage.text(.tableRetryShort), symbol: "arrow.uturn.backward", size: instruments.auxiliarySize) { vm.retry() }
                    .disabled(!vm.canRetry).opacity(vm.canRetry ? 1 : 0.3)
                    .accessibilityIdentifier("aimPointTraining.retry")
                    .freeControlItem("aimPoint.retry", key: .layoutRetryShot)
            }.fixedSize(horizontal: false, vertical: true)
                .frame(width: f.left.width)
                .controlLayoutGroup(.direction)
                .frame(width: f.left.width, height: f.left.height, alignment: .top)
                .position(x: f.left.midX, y: f.left.midY)
            BTTeachingInformationLayer(items: trainingInformation)
                .environment(\.teachingTableLayout, teachingLayout)
                .frame(width: f.stage.width, height: f.stage.height)
                .position(x: f.stage.midX, y: f.stage.midY)
            if is3D {
                observationColumn.controlLayoutGroup(.camera).position(x: informationFrame.minX - 26, y: f.table.midY)
            }
            VStack(spacing: Spacing.xs) {
                Text(layoutLanguage.text(.historyMeanShort)).foregroundStyle(HUDStyle.labelColor)
                    .multilineTextAlignment(.center)
                Text(SceneTrainingMetrics(samples: vm.run.firstAnswers, unit: "mm").mean)
                    .monospacedDigit()
                if vm.phase == .showingResult {
                    answerLegendRow(layoutLanguage.text(.sceneTarget), color: Color(uiColor: TrajectoryStyle.TrainingAssist.standardAimLine))
                    answerLegendRow(layoutLanguage.text(.positionActual), color: Color(uiColor: TrajectoryStyle.TrainingAssist.aimLine))
                }
                answerInformation(width: informationWidth)
            }.font(.btCaption2).foregroundStyle(.white)
                .frame(width: informationWidth)
                .controlLayoutGroup(.information)
                .frame(width: informationWidth, height: f.right.height, alignment: .top)
                .position(x: informationFrame.midX, y: informationFrame.midY)
            BTTeachingPrimaryActionColumn(layout: instruments) {
                VStack(spacing: Spacing.sm) {
                if vm.phase == .aiming {
                    Button { vm.toggleAngleHint() } label: {
                        Text(layoutLanguage.text(.sceneQuizAid)).font(.btSubheadlineSemibold)
                            .frame(width: instruments.strikeDiameter, height: instruments.strikeDiameter)
                    }.buttonStyle(DailyStrikeButtonStyle()).disabled(!canAim)
                        .accessibilityIdentifier("aimPointTraining.angleHint")
                        .accessibilityLabel(layoutLanguage.text(.layoutHint))
                        .accessibilityValue(layoutLanguage.text(vm.showAngleHint ? .sceneQuizOn : .sceneQuizOff))
                    .freeControlItem("aimPoint.hint", key: .layoutHint)
                    Button { vm.submit() } label: {
                        Text(layoutLanguage.text(.layoutSubmit)).font(.btSubheadlineSemibold).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                            .frame(width: instruments.strikeDiameter, height: instruments.strikeDiameter)
                    }.buttonStyle(DailyStrikeButtonStyle()).disabled(!canAim)
                        .accessibilityIdentifier("aimPointTraining.submit")
                        .freeControlItem("aimPoint.submit", key: .layoutSubmit)
                } else {
                    Button { vm.nextQuestion() } label: {
                        Text(layoutLanguage.text(vm.run.canFinish || vm.limiter.isLimitReached ? .sceneQuizSummary : .sceneQuizNext))
                            .font(.btSubheadlineSemibold).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                            .frame(width: instruments.strikeDiameter, height: instruments.strikeDiameter)
                    }.buttonStyle(DailyStrikeButtonStyle()).accessibilityIdentifier("aimPointTraining.next").disabled(!vm.canAdvance)
                        .freeControlItem("aimPoint.next", key: .layoutNextQuestion)
                }
                }
            }.controlLayoutGroup(.primary)
                .frame(width: f.right.width, height: f.right.height, alignment: .top)
                .position(x: f.right.midX, y: f.right.midY)
            GeometryReader { stage in
                BTAimCloseupOverlay(snapshot: vm.temporaryTopDownActive || showMenu || editingControlLayout || vm.finished || scenePhase != .active
                    ? nil : (vm.answerCloseupSnapshot ?? vm.closeupSnapshot),
                    sceneSize: stage.size, scene: vm.scene, blockedSide: nil,
                    protectsDailySight: true, frameInWindow: stage.frame(in: .global),
                    placementBounds: playingRect(size: stage.size, halfL: halfL, halfW: halfW, rotated: f.rotated),
                    protectedFramesInWindow: protectedCloseupFrames,
                    ignoresPreference: vm.answerCloseupSnapshot != nil)
            }.frame(width: f.stage.width, height: f.stage.height)
                .position(x: f.stage.midX, y: f.stage.midY).allowsHitTesting(false)
            if vm.limiter.isLimitReached && vm.question == nil && !vm.finished {
                BTDailyLimitGate(dailyLimit: vm.limiter.limit, onUnlock: { showSubscription = true }, compact: vm.phase != .aiming)
                    .frame(width: min(400, f.stage.width)).position(x: f.stage.midX, y: f.stage.midY)
            }
            if vm.finished {
                // Dim the cue and grid beneath the unboxed summary metrics.
                Color.black.opacity(0.76)
                SceneTrainingSummary(samples: vm.run.firstAnswers, unit: "mm", onClose: { dismiss() }, onRestart: {
                    vm.limiter.refreshDay()
                    if !subscriptionManager.isPremium && vm.limiter.isLimitReached { pendingRestart = true; showSubscription = true }
                    else { vm.showSettings = true }
                }).frame(width: min(520, size.width - 16))
                    .position(x: size.width / 2, y: size.height / 2)
            }
            if showMenu {
                Button { showMenu = false } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel(layoutLanguage.text(.tableCloseMenu)).accessibilityIdentifier("aimPointTraining.dismissMenu")
                DailyHUDMenuPanel(title: nil, items: settingsItems,
                    availableSize: CGSize(width: size.width - 2 * side, height: size.height - DailyLayoutMetrics.Panels.top - 8),
                    onBack: { showMenu = false }, onClose: { showMenu = false }, grouping: .tableRoot)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, DailyLayoutMetrics.Panels.top).padding(.trailing, side + windowControls.right)
            }
        }
        .frame(width: size.width, height: size.height)
        .background {
            GeometryReader { viewport in
                let fullFrame = viewport.frame(in: .global)
                let renderFrame = is3D ? fullFrame : (cameraReadableFrame ?? fullFrame)
                sceneFullscreen.frame(width: renderFrame.width, height: renderFrame.height)
                    .position(x: renderFrame.midX - fullFrame.minX, y: renderFrame.midY - fullFrame.minY)
                    .opacity(is3D || cameraReadableFrame != nil ? 1 : 0).allowsHitTesting(!showMenu)
            }
            .ignoresSafeArea()
        }
        .background {
            if usesPhone2DEntry { ScreenAnchoredCarpet(style: preferences.roomStyle, pointsPerMetre: ppm, scene: vm.scene).ignoresSafeArea() }
            else if !is3D { DailyCarpetBackground(style: preferences.roomStyle, pointsPerMetre: ppm).ignoresSafeArea() }
        }
        .environment(\.colorScheme, .dark).environment(\.dailyHUDControls, true)
        .controlLayoutHost(page: preferencePage, mode: is3D ? .threeD : .twoD, size: size,
            leading: f.left, trailing: f.right, defaultFits: f.fits && plan.fits,
            obstacles: plan.controlLayoutProtectionFrames(table: f.table), busy: controlLayoutBusy,
            editing: $editingControlLayout, rulerHeight: instruments.rulerLength,
            primaryTitle: layoutLanguage.text(vm.phase == .aiming ? .layoutSubmit : .layoutNextQuestion), editorToolbarTop: plan.bottomY)
        .onPreferenceChange(BTCloseupProtectedFramesKey.self) { protectedCloseupFrames = $0 }
        #if DEBUG
        .background {
            if DailyLayoutProbe.enabled {
                Color.clear.accessibilityElement().accessibilityLabel(layoutLanguage.text(.freeStatus).replacingOccurrences(of: "{title}", with: title)).accessibilityIdentifier("aimPointTraining.layoutState")
                    .accessibilityValue(Text(verbatim: "run=\(vm.run.id);question=\(String(describing: vm.question));phase=\(vm.phase);aim=\(String(describing: vm.currentPlayerAim));submitted=\(vm.run.submitted);answers=\(vm.run.firstAnswers.count);quiz=\(vm.quizTypeLabel);finished=\(vm.finished);error=\(String(describing: vm.lastErrorMM));assistance=\(vm.run.assistance)"))
            }
        }
        #endif
        .onChange(of: size.height > size.width, initial: true) { _, rotated in
            portrait = rotated
            if !is3D, scenePrepared { vm.setCameraMode(rotated ? .topDown2DRotated : .topDown2D) }
            showMenu = false
        }
        .onPreferenceChange(AimPointReadableFrame.self) { cameraReadableFrame = $0 }
    }

    private func answerLegendRow(_ title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Rectangle().fill(color).frame(width: 18, height: 2)
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
        }
    }

    @ViewBuilder private var sceneFullscreen: some View {
        if scenePrepared {
            AngleSceneView(scene: vm.scene, cameraMode: .constant(cameraMode),
                pocketDisplayOrientation: .init(portrait: portrait),
                interactionMode: canAim ? (is3D ? .cameraControl : .tapsOnly)
                    : (is3D && vm.phase == .showingResult && !showMenu && !editingControlLayout
                       && !vm.showSettings && !vm.finished ? .cameraControl : .none),
                autoFitsLandscapeTable: !is3D, backgroundColor: is3D ? .black : .clear,
                onPocketTapped: nil,
                onTableTapped: is3D && canAim ? { vm.aimToward(worldPoint: $0) } : nil,
                onAimNudged: !is3D && canAim ? { vm.nudgeAim(byDegrees: $0) } : nil,
                onAimDragActiveChanged: { draggingAimTable = $0; vm.setAimTableDragging($0) },
                contentIsAnimating: vm.cameraTransitionBusy,
                fpsReadoutState: fps, twoViewReadableFrameInWindow: cameraReadableFrame,
                onCameraObservationBegan: {
                    observingCamera = true
                    if vm.scene.cameraRig?.twoViewMode == .thirdPerson { vm.markObservation() }
                    vm.beginCameraObservation()
                },
                onCameraObservationEnded: { observingCamera = false; vm.endCameraObservation() },
                resolveP01AimPan: { canAim && vm.canNudgeP01DraftAim ? { vm.nudgeP01DraftAim(byDegrees: $0) } : nil },
                onClothObservation: vm.phase == .showingResult ? { vm.markObservation() } : nil,
                onTemporaryTopDownDismiss: { vm.endTemporaryTopDown() },
                topDownContentRevision: vm.topDownContentRevision, usesStandardTemporaryTable: is3D)
                .clipped().accessibilityIdentifier("aimPointTraining.scene")
        }
    }

    @ViewBuilder private var observationColumn: some View {
        if let rig = vm.scene.cameraRig {
            ShotPlayerCameraButtons(controlSpacing: 4, rig: rig,
                isEnabled: !showMenu && !editingControlLayout && !vm.finished && !vm.showSettings,
                temporaryTopDownActive: vm.temporaryTopDownActive,
                onTemporaryTopDownBegan: { vm.beginTemporaryTopDown() },
                onTemporaryTopDownEnded: { vm.endTemporaryTopDown() },
                pocketPreview: vm.pocketPreviewControl(held: $pocketPreviewHeld,
                    enabled: !showMenu && !editingControlLayout && !observingCamera && vm.canAdvance
                        && !vm.showSettings && !vm.finished && !draggingAimWheel && !draggingAimTable,
                    publicPocketOnly: true, didBegin: vm.markObservation),
                firstPersonAvailable: vm.permitsFirstPersonAddress,
                onSelect: { view in
                    if view == .thirdPerson { vm.markObservation() }
                    vm.requestPlayerView(view, resetThirdPerson: view == .thirdPerson)
                })
        }
    }

    private var settingsItems: [DailyHUDMenuItem] {
        let items: [DailyHUDMenuItem] = [.init(id: "aimPointTraining.display", title: layoutLanguage.text(.tableDisplay)),
         .init(id: "aimPointTraining.cameraMode", group: .table, title: layoutLanguage.text(.tableView), detail: is3D ? "3D" : "2D", segments: ["2D", "3D"],
            disabled: vm.isSaving || vm.cameraTransitionBusy || vm.temporaryTopDownActive || editingControlLayout || draggingAimTable || draggingAimWheel,
            action: {
                endLayoutTouches()
                let mode = !is3D
                if vm.switchTrainingView(to: mode) {
                    tablePreferences.apply(.view3D, value: mode ? 1 : 0, to: preferencePage)
                    if !mode { vm.setCameraMode(portrait ? .topDown2DRotated : .topDown2D) }
                }
            }),
         .init(id: "menu.tableGrid", group: .table, title: layoutLanguage.text(.settingsGrid), selected: pagePreferences.enabled(.grid), action: {
             togglePreference(.grid)
         }),
         .init(id: "menu.aimCloseup", group: .shot, title: layoutLanguage.text(.settingsCloseup), selected: pagePreferences.enabled(.closeup), action: {
             togglePreference(.closeup)
         }),
         .init(id: "controlLayout.open", group: .controls, title: layoutLanguage.text(.layoutOpen), detail: controlLayoutBusy ? layoutLanguage.text(.layoutBusy) : nil, disclosure: true,
            disabled: controlLayoutBusy, action: {
                guard !controlLayoutBusy else { return }
                showMenu = false; editingControlLayout = true
            }),
         .init(id: "aimPointTraining.trainingSettings", group: .practice, title: layoutLanguage.text(.templateSettings), disclosure: true, action: { showMenu = false; vm.showSettings = true }),
         .init(id: "aimPointTraining.finish", group: .practice, title: layoutLanguage.text(.positionFinish), action: { showMenu = false; vm.finish() }),
         .init(id: "aimPointTraining.coverage", group: .practice, title: vm.run.coverage(in: layoutLanguage))]
        return items.filter { $0.id != "controlLayout.open" || preferencePage.usesFreeControlLayout }
    }

    private var trainingInformation: [BTTeachingInformation] {
        if resultNotices.message != nil, vm.phase == .showingResult, let score = vm.lastScore {
            return [.init(text: score.resultMessage(in: layoutLanguage), identifier: "aimPointTraining.resultNotice", showsSymbol: false)]
        }
        if vm.phase == .aiming, vm.showAngleHint, let question = vm.question {
            return [.init(text: layoutLanguage.text(.sceneAimHint).replacingOccurrences(of: "{value}", with: String(Int(question.actualAngle.rounded()))), identifier: "aimPointTraining.angleHintText")]
        }
        return []
    }

    private var questionInformation: some View {
        let metrics = SceneTrainingMetrics(samples: vm.run.firstAnswers, unit: "mm")
        let number = vm.run.firstAnswers.count + (vm.run.submitted ? 0 : 1)
        return VStack(spacing: 0) {
            Text(layoutLanguage.text(.positionQuestion)).foregroundStyle(HUDStyle.labelColor)
            Text("\(max(1, number))" + (vm.run.configuration.freePractice || !vm.limiter.isPremium ? "" : "/\(TrainingProject.ordinaryRoundCount)"))
            Text(layoutLanguage.text(.sceneQuizRate)).foregroundStyle(HUDStyle.labelColor)
            Text(metrics.rate)
        }.font(.btCaption2).monospacedDigit().foregroundStyle(.white)
            .accessibilityElement(children: .combine).accessibilityIdentifier("aimPointTraining.questionInfo")
    }

    // Reserve the same columns before and after submission, so a result does
    // not resize the table. Three integer digits + one decimal is the readout
    // capacity template, not a fabricated score or a change to its formatter.
    private static let informationWidth: CGFloat = {
        let labelFont = UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        let numberFont = UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .medium)
        let label = ["作答：", "复练：", "评级：", "误差："].map {
            ($0 as NSString).size(withAttributes: [.font: labelFont]).width
        }.max() ?? 0
        let number = ("000.0mm" as NSString).size(withAttributes: [.font: numberFont]).width
        return max(DailyLayoutMetrics.controlColumnWidth, ceil(label + number))
    }()

    private func answerInformation(width: CGFloat) -> some View {
        let title = layoutLanguage.text(vm.isRetrying ? .sceneAimRepeat : .sceneQuizAnswer)
        let mode = layoutLanguage.sceneQuizAssistance(vm.isRetrying ? vm.showAngleHint : !vm.run.assistance.isEmpty)
        return Grid(alignment: .leading, horizontalSpacing: layoutLanguage == .english ? 3 : 0, verticalSpacing: Spacing.xs) {
            if layoutLanguage == .english {
                // The mode must not compete with the widest deviation value in the other rows.
                GridRow {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(title).foregroundStyle(HUDStyle.labelColor)
                            Text(mode)
                        }.fixedSize()
                        VStack(spacing: 0) {
                            Text(title).foregroundStyle(HUDStyle.labelColor)
                            Text(mode)
                        }
                    }
                    .gridCellColumns(2)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(title), \(mode)")
                    .accessibilityIdentifier("aimPointTraining.answerInfo")
                }
            } else {
                answerInformationRow(title, value: mode)
                    .accessibilityIdentifier("aimPointTraining.answerInfo")
            }
            if vm.phase == .showingResult, let score = vm.lastScore {
                answerInformationRow(layoutLanguage.text(.sceneAimGrade), value: score.displayGrade(in: layoutLanguage))
                    .accessibilityLabel(score.resultMessage(in: layoutLanguage))
                    .accessibilityIdentifier("aimPointTraining.result")
                if let deviation = score.displayDeviation(in: layoutLanguage) {
                    answerInformationRow(deviation.label, value: deviation.value, valueFont: .btMicro)
                        .accessibilityIdentifier("aimPointTraining.deviation")
                } else {
                    Text(score.invalidDirection(in: layoutLanguage)).font(.btMicro)
                        .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.center)
                        .gridCellColumns(2)
                        .accessibilityIdentifier("aimPointTraining.deviation")
                }
            }
        }
        .font(.btCaption2).monospacedDigit().foregroundStyle(.white)
        .minimumScaleFactor(0.85)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .center)
    }

    private func answerInformationRow(_ title: String, value: String,
                                      valueFont: Font = .btCaption2) -> some View {
        GridRow(alignment: .firstTextBaseline) {
            Text(layoutLanguage == .english ? title : "\(title)：").foregroundStyle(HUDStyle.labelColor).gridColumnAlignment(.trailing)
            Text(value).font(valueFont).lineLimit(2).gridColumnAlignment(.leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(layoutLanguage == .english ? "\(title), \(value)" : "\(title)：\(value)")
    }

    private func playingRect(size: CGSize, halfL: Double, halfW: Double, rotated: Bool) -> CGRect {
        guard let scale = CameraRig.landscapeOrthographicScale(viewSize: size,
            halfLength: rotated ? halfW : halfL, halfWidth: rotated ? halfL : halfW) else { return .zero }
        let points = size.height / CGFloat(2 * scale)
        let width = CGFloat(rotated ? AngleSceneCalculator.innerWidth : AngleSceneCalculator.innerLength) * points
        let height = CGFloat(rotated ? AngleSceneCalculator.innerLength : AngleSceneCalculator.innerWidth) * points
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }
}

private struct AimPointReadableFrame: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}

#Preview("2D · Light") {
    NavigationStack { AimPointSceneTrainingView(initialCameraMode: .topDown2D)
        .modelContainer(ModelContainerFactory.makeInMemoryContainer()).environmentObject(SubscriptionManager.shared) }
        .preferredColorScheme(.light)
}
#Preview("3D · Dark") {
    NavigationStack { AimPointSceneTrainingView(initialCameraMode: .perspective3D)
        .modelContainer(ModelContainerFactory.makeInMemoryContainer()).environmentObject(SubscriptionManager.shared) }
        .preferredColorScheme(.dark)
}

extension SceneAimScore {
    // Translate only the current calculated result. Never derive a grade from the rounded readout.
    func displayGrade(in language: CueLanguage) -> String {
        switch grade {
        case "完美": language.text(.practicePerfect)
        case "很好": language.text(.practiceVeryGood)
        case "好": language.text(.practiceGood)
        case "一般": language.text(.practiceFair)
        case "差": language.text(.practicePoor)
        default: grade
        }
    }

    func displayDeviation(in language: CueLanguage) -> (label: String, value: String)? {
        guard status == .valid, let mm = millimetres, mm.isFinite else { return nil }
        let key: CueLanguage.Key
        switch label {
        case "一致": return (language.text(.sceneAimError), "0.0mm")
        case "偏左": key = .sceneAimLeft
        case "偏右": key = .sceneAimRight
        case "偏薄": key = .sceneAimThin
        case "偏厚": key = .sceneAimThick
        default: return nil
        }
        return (language.text(key), String(format: "%.1fmm", abs(mm)))
    }

    func invalidDirection(in language: CueLanguage) -> String {
        switch status {
        case .backwards: language.text(.sceneAimBack)
        case .wrongSide: language.text(.sceneAimWrongSide)
        case .missesTarget, .valid: language.text(.sceneAimOff)
        }
    }

    func resultMessage(in language: CueLanguage) -> String {
        let detail: String
        if let deviation = displayDeviation(in: language) {
            detail = deviation.label + (language == .english ? " " : "：") + deviation.value
        } else {
            switch status {
            case .backwards: detail = language.text(.historyAimBackwards)
            case .wrongSide: detail = language.text(.historyAimWrongSide)
            case .missesTarget, .valid: detail = language.text(.historyAimMiss)
            }
        }
        return language.text(.sceneAimRating)
            .replacingOccurrences(of: "{grade}", with: displayGrade(in: language))
            .replacingOccurrences(of: "{deviation}", with: detail)
    }
}
