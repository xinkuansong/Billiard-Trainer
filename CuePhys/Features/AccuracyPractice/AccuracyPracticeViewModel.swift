import SwiftUI
import SceneKit
import SwiftData

struct AccuracyPreparedRound {
    let fingerprint: String
    let questions: [AccuracyPracticeQuestion]
    var reusedPool = false
    static func prepare(_ configuration: SceneTrainingConfiguration) throws -> Self {
        try prepare(configuration, excluding: [])
    }
    static func prepare(_ configuration: SceneTrainingConfiguration, excluding used: Set<String>,
                        seed: UInt64 = UInt64.random(in: 0...UInt64.max)) throws -> Self {
        let bank = try TrainingBankStore.load()
        let profile = AccuracyTipSelector.renderedProfile()
        var tips: [String: AccuracyTip] = [:]
        var random = SceneTrainingGenerator.SeededRandom(state: seed ^ 0xa0761d6478bd642f)
        func draw(excluding: Set<String>) throws -> TrainingGridBank.Draw {
            tips.removeAll()
            return try bank.draw(configuration, seed: seed, excluding: excluding, count: TrainingProject.ordinaryRoundCount, accepting: { board in
                guard let tip = AccuracyTipSelector.select(board: board, configuration: configuration,
                                                          profile: profile, random: &random) else { return false }
                tips[board.id] = tip
                return true
            })
        }
        let batch: TrainingGridBank.Draw
        var reused = false
        do { batch = try draw(excluding: used) }
        catch TrainingQuestionBank.Failure.coverage where !used.isEmpty {
            batch = try draw(excluding: [])
            reused = true
        }
        let questions = try batch.boards.map { board -> AccuracyPracticeQuestion in
            guard let tip = tips[board.id] else { throw TrainingQuestionBank.Failure.invalid("Missing feasible tip") }
            return .init(board: board, selectedTip: tip)
        }
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-accuracy.answerReviewFixture") {
            return try reviewFixture(replacing: questions, fingerprint: bank.sourceFingerprint)
        }
        #endif
        // Sampling stays within the selected conditions; no category ratios are imposed.
        return .init(fingerprint: bank.sourceFingerprint, questions: questions,
                     reusedPool: reused)
    }
}

#if DEBUG && targetEnvironment(simulator)
extension AccuracyPreparedRound {
    /// A deterministic geometric board for native UI verification. Results still
    /// come from the ordinary strike, predictor, judgement and playback pipeline.
    static func reviewFixture(replacing questions: [AccuracyPracticeQuestion], fingerprint: String) throws -> Self {
        let cue = SCNVector3(0.50, 0, -0.48), target = SCNVector3(0.98, 0, -0.48)
        let pocket = 1
        let aim = AngleSceneCalculator.effectivePocketAimPoint(targetBall: target, pocketIndex: pocket, surfaceY: 0)
        let board = TrainingBankBoard(gridID: "accuracy-review-ui-fixture", seed: 2,
            cue: cue, target: target, aim: aim, pocket: pocket,
            angle: AngleSceneCalculator.cutAngle(cueBall: cue, targetBall: target, pocket: aim), side: 1,
            cueBand: .short, pocketBand: .short, combinationID: "ui-fixture",
            qualification: "test-only-geometric-board", generationAngle: 0)
        var questions = questions
        guard !questions.isEmpty else { throw TrainingQuestionBank.Failure.invalid("Missing fixture round") }
        questions[0] = .init(board: board, selectedTip: .center)
        return .init(fingerprint: fingerprint, questions: questions)
    }
}
#endif

@MainActor
final class AccuracyPracticeViewModel: ObservableObject, TeachingTableHost {
    enum Phase { case loading, settings, aiming, computing, playing, result, saveFailed, summary }
    var is3D: Bool { cameraMode == .perspective3D }
    let scene = AngleTrainingScene(trajectoryWidths: .interactiveTable)
    let limiter: AngleUsageLimiter
    private let initialView3D: Bool
    @Published private(set) var record: AccuracyPracticeRecord?
    @Published private(set) var phase: Phase = .loading {
        didSet { checkpointTime(); updateTeachingStrokeCamera(locked: isBusy) }
    }
    @Published var message: String?
    @Published private(set) var recoveryIssue: PracticeRecoveryIssue?
    @Published private(set) var notice: TrainingPracticeNotice?
    @Published var cameraMode: AngleTrainingScene.CameraMode
    @Published var cameraTransitionBusy = false
    @Published var temporaryTopDownActive = false
    @Published var topDownContentRevision = 0
    @Published var topDownSelectionChanged = false
    private var repository: LocalAccuracyPracticeRepository?
    private var builtScene = false
    private let uptime: () -> TimeInterval
    private var activityClock = PracticeActivityClock()
    private var pageVisible = false
    private var applicationActive = true
    private var editingLayout = false
    private var acknowledgedQuestionID: UUID?
    private lazy var writes = TrainingPracticeWriteQueue { [weak self] in
        guard let self else { return }
        self.objectWillChange.send()
        self.updateTeachingStrokeCamera(locked: self.isBusy)
    }
    private var generation = UUID()
    private var calculation: Task<Void, Never>?
    private var cancellation: PredictionCancellation?
    private var draftSave: Task<Void, Never>?
    private(set) var lastPrediction: ShotPrediction?
    private var pendingShotCameraPlan: ShotCameraTransitionPlan?
    @Published private(set) var closeupSnapshot: AimCloseupSnapshot?
    private var closeupWasNear = false
    private struct RecordedShot {
        let questionID: UUID
        let attempt: AccuracyPracticeAttempt
        let prediction: ShotPrediction
        let poses: BallPoseSnapshot
        let camera: CameraRig.PerspectiveState?
    }
    private struct BallDisplay {
        let position: SCNVector3
        let orientation: simd_quatf
        let hidden: Bool
        let opacity: CGFloat
        init(_ node: SCNNode) {
            position = node.position; orientation = node.simdOrientation
            hidden = node.isHidden; opacity = node.opacity
        }
        func restore(_ node: SCNNode?) {
            node?.position = position
            if let node { BallSpinIntegrator.applyPose(node, orientation) }
            node?.isHidden = hidden; node?.opacity = opacity
        }
    }
    private var recordedShot: RecordedShot?
    private var replayReturn: (phase: Phase, cue: BallDisplay, target: BallDisplay, rails: PocketRailSnapshot)?
    private var replayCamera = ShotReplayCamera()
    @Published private(set) var isReplaying = false {
        didSet { checkpointTime() }
    }
    @Published private(set) var isRetrying = false
    private var practiceAttempt: AccuracyPracticeAttempt?
    private var aimLine: SCNNode?
    private var centerReferenceLine: SCNNode?
    var potRate: String {
        SceneTrainingMetrics.percentage(record?.successCount ?? 0, of: record?.validAttempts.count ?? 0)
    }
    private var settingsReturnPhase: Phase?

    init(is3D: Bool, limiter: AngleUsageLimiter = .accuracyTraining,
         uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.uptime = uptime
        self.limiter = limiter; initialView3D = is3D
        cameraMode = is3D ? .perspective3D : .topDown2D
    }
    var route: String { is3D ? "accuracy3D" : "accuracy2D" }
    var preferencePage: TablePreferencePage { is3D ? .accuracy3D : .accuracy2D }
    var title: String { TrainingProject.accuracy.title }
    @discardableResult func switchTrainingView(to is3D: Bool) -> Bool {
        checkpointTime()
        guard !isBusy, !temporaryTopDownActive, !cameraTransitionBusy, var next = record else { return false }
        if let repository, !repository.hasTrainingWriteAccess {
            let page = preferencePage
            submitWrite { [weak self] in guard let self else { return };
                if self.switchTrainingView(to: is3D) {
                    // The synchronous UI callback returns false while queued.
                    // Publish its preference only after the durable transition.
                    TablePreferencesStore.shared.apply(.view3D, value: is3D ? 1 : 0, to: page)
                }
            }
            return false
        }
        if self.is3D { next.viewBookmark = scene.cameraRig?.trainingBookmark() }
        let questionID = next.current?.id
        if phase == .aiming { next.presentation?.observe(.init(is3D: self.is3D), questionID: questionID) }
        next.presentation?.current = .init(is3D: is3D)
        if phase == .aiming { next.presentation?.observe(.init(is3D: is3D), questionID: questionID) }
        next.updatedAt = Date()
        do { try repository?.save(next) }
        catch { PracticeRecoveryDiagnostics.record(error,stage:"accuracy.switchView"); message = "视角未能保存，请重试。"; return false }
        record = next
        setCameraMode(is3D ? .perspective3D : .topDown2D)
        return true
    }
    var targetNode: SCNNode? { scene.targetBallNodes.first }
    var permitsPocketPreview: Bool { record?.current != nil && canAim && !isReplaying }
    var selectedPocketIndex: Int { record?.current?.board.pocketIndex ?? 0 }
    var selectedTargetKey: String? { record?.current.map { "_\($0.ballNumber)" } }
    var onTableKeys: [String] {
        let removed = phase == .result && !showsStandardAnswer ? displayedResult?.pocketedBalls : nil
        return practiceTableKeys([(selectedTargetKey, ShotInput.targetBallName)], pocketed: Array(removed ?? []))
    }
    var draggableBalls: [SCNNode] { [] }
    var selectableBalls: [SCNNode] { [] }
    var isDragging: Bool { false }
    var currentPlayerAim: SCNVector3? { record?.draftDirection.vector }
    var allowsVerticalSpinEditing: Bool { record?.configuration.allowsManualVerticalSpin == true }
    var allowsSideSpinEditing: Bool { record?.configuration.allowsManualSideSpin == true }
    var tip: AccuracyTip {
        if isReplaying, let shot = recordedShot { return shot.attempt.fixedTip }
        if phase != .aiming, let attempt = practiceAttempt ?? record?.currentAttempt { return attempt.fixedTip }
        return record?.currentTip ?? .center
    }
    var tipInstruction: String {
        let base = record?.current?.fixedTip ?? .center
        if allowsVerticalSpinEditing && allowsSideSpinEditing { return "打点可调" }
        if allowsVerticalSpinEditing {
            let fixed = base.x == 0 ? "无侧塞" : SpinDisplay.readout(spinX: Double(base.x), spinY: 0) + "固定"
            return "高低杆可调 · \(fixed)"
        }
        if allowsSideSpinEditing {
            let fixed = base.y == 0 ? "中杆" : SpinDisplay.readout(spinX: 0, spinY: Double(base.y)) + "固定"
            return "左右塞可调 · \(fixed)"
        }
        return "指定\(base.label)"
    }
    func updateSpin(_ x: Double, _ y: Double) {
        guard canAim, allowsVerticalSpinEditing || allowsSideSpinEditing,
              let requested = record?.constrainedTip(x: x, y: y),
              let access = scene.cueAccessSnapshot,
              let corrected = access.constrained(spinX: Double(requested.x), spinY: Double(requested.y),
                                                 allowSideAdjustment: allowsSideSpinEditing) else { return }
        // Clearance correction cannot override a prescribed axis.
        let base = record?.current?.fixedTip ?? .center
        guard allowsSideSpinEditing || corrected.x == Double(base.x),
              allowsVerticalSpinEditing || corrected.y == Double(base.y) else { return }
        record?.draftTip = .init(x: Float(corrected.x), y: Float(corrected.y),
                                raisedForClearance: requested.raisedForClearance)
        redrawAim(); scheduleDraftSave()
    }
    var velocity: Double {
        get { record?.draftVelocity ?? ShotTuning.defaultVelocity }
        set {
            guard canAim, newValue.isFinite else { return }
            record?.draftVelocity = min(ShotTuning.velocityRange.upperBound, max(ShotTuning.velocityRange.lowerBound, newValue))
            scheduleDraftSave()
        }
    }
    var isBusy: Bool { writes.isWaiting || phase == .computing || phase == .playing || phase == .saveFailed }
    var permitsTemporaryTopDown: Bool { !isBusy }
    var canAim: Bool { !writes.isWaiting && phase == .aiming && !temporaryTopDownActive && !cameraTransitionBusy }
    var canRetry: Bool {
        !writes.isWaiting && phase == .result && record?.currentAttempt?.result?.countsAsAttempt == true
            && !temporaryTopDownActive && !cameraTransitionBusy
    }
    var canPlayback: Bool {
        !writes.isWaiting && (phase == .aiming || phase == .result) && recordedShot?.questionID == record?.current?.id
            && recordedShot != nil && !temporaryTopDownActive && !cameraTransitionBusy
    }
    var shouldFinish: Bool {
        record.map { $0.status != .active || (!$0.configuration.freePractice && $0.validAttempts.count >= TrainingProject.ordinaryRoundCount) } == true
            || limiter.isLimitReached
    }
    var primaryTitle: String { primaryKind.legacyTitle }
    var primaryKind: TeachingPrimaryAction {
        if isReplaying { return .stop }
        return switch phase {
        case .computing: .calculating; case .playing: .shooting; case .saveFailed: .retrySave
        case .result: record?.currentAttempt?.result?.countsAsAttempt == true ? (shouldFinish ? .viewSummary : .nextQuestion) : .retry
        default: .shoot
        }
    }
    var outcomeText: String {
        guard let question = record?.current,
              let result = (isRetrying ? practiceAttempt : record?.currentAttempt)?.result else { return "" }
        switch result.outcome {
        case .success: return "完成：\(Int(question.board.angle.rounded()))度"
        case .missed: return "未进指定袋"
        case .wrongPocket: return "进错袋口"
        case .scratch: return "母球落袋"
        case .indirect: return "本题需要直接进袋"
        case .technicalFailure: return "本杆计算未完成，未计入成绩"
        }
    }
    var displayedResult: AccuracyPracticeAttempt.Result? {
        (isRetrying ? practiceAttempt : record?.currentAttempt)?.result
    }
    var showsStandardAnswer: Bool {
        phase == .result && !isReplaying && displayedResult?.outcome == .success
    }

    func applyReviewPreferences(_ preferences: TablePreferenceSnapshot) {
        scene.tablePreferences = preferences
        if let style = preferences.ghostBallStyle { scene.ghostBallStyle = style }
        if showsStandardAnswer {
            redrawStandardAnswer()
            topDownContentRevision += 1
        }
    }

    private func redrawStandardAnswer() {
        guard showsStandardAnswer, let question = record?.current else { return }
        let y = scene.surfaceY + BallPhysics.radius
        let board = question.board
        let lines = scene.tablePreferences?.accuracyReviewLines ?? .init()
        scene.updateVisualization(
            cueBall: SCNVector3(board.cue.x, y, board.cue.z),
            targetBall: SCNVector3(board.target.x, y, board.target.z),
            pocket: SCNVector3(board.effectiveAim.x, y, board.effectiveAim.z),
            showAngleAnnotations: false, showOverlapMarkers: false, showLineLabels: false,
            showStrikeLine: lines.aim, showPocketLine: lines.pocket,
            pocketLineExtent: .targetBall)
    }

    /// Review restores only the presentation. The player's frozen/draft input
    /// and the scored final positions remain untouched for retry and history.
    private func presentResult() {
        scene.hideAllVisualization(); scene.hideCueStick()
        aimLine?.removeFromParentNode(); centerReferenceLine?.removeFromParentNode()
        closeupSnapshot = nil; closeupWasNear = false
        if showsStandardAnswer, let question = record?.current {
            scene.railInventory.clear()
            let y = scene.surfaceY + BallPhysics.radius
            scene.applyBallLayout(cueBallPosition: SCNVector3(question.board.cue.x, y, question.board.cue.z),
                targetBallNumber: question.ballNumber,
                targetPosition: SCNVector3(question.board.target.x, y, question.board.target.z))
            if let shot = recordedShot, shot.questionID == question.id {
                scene.restoreBallPoses(shot.poses)
            }
            redrawStandardAnswer()
        } else {
            showSavedFinalPositions()
        }
        topDownContentRevision += 1
        refreshObservationCameraContext()
    }
    func attach(context: ModelContext) {
        attach(repository: LocalAccuracyPracticeRepository(context: context))
    }
    func attach(repository: LocalAccuracyPracticeRepository) {
        guard self.repository == nil else { return }
        self.repository = repository
        restorePractice()
    }
    func retryRecovery() {
        guard recoveryIssue == .readFailed else { return }
        restorePractice()
    }
    private func restorePractice() {
        guard let repository else { return }
        do {
            let fingerprint = try TrainingBankStore.load().sourceFingerprint
            let result = try repository.recovery(is3D: is3D, compatible: {
                ($0.bankFingerprint == fingerprint || $0.currentAttempt?.result?.countsAsAttempt == true)
                    && ($0.current?.exactTip != nil || $0.currentAttempt != nil)
            })
            recoveryIssue = nil; message = nil
            record = result.candidate
            if record == nil, let rejected = result.rejectedCandidate {
                record = rejected; recoveryIssue = .cannotContinue; phase = .settings
                cameraMode = (rejected.presentation?.current.is3D ?? rejected.is3D) ? .perspective3D : .topDown2D
                return
            }
            let preferred = TablePreferencesStore.shared.beginTraining(.accuracy, source3D: record?.is3D ?? initialView3D)
            cameraMode = preferred ? .perspective3D : .topDown2D
            if var restored = record {
                if restored.presentation == nil {
                    restored.presentation = .init(is3D: restored.is3D, legacyConsumed: Set(restored.validAttempts.map(\.questionID)))
                }
                record = restored
                cameraMode = restored.presentation?.current.is3D == true ? .perspective3D : .topDown2D
                if let id = restored.current?.id, restored.currentAttempt?.result?.countsAsAttempt != true {
                    guard limiter.reserve(questionID: id, admitted: true) else { phase = .settings; message = limiter.quotaError; return }
                }
            }
            phase = record == nil ? .settings : (record?.currentAttempt == nil ? .aiming : .result)
            accountForSavedAttempts()
        } catch {
            PracticeRecoveryDiagnostics.record(error, stage: "accuracy.restore")
            recoveryIssue = .readFailed; phase = .settings
        }
    }
    func start(_ configuration: SceneTrainingConfiguration, prepared: AccuracyPreparedRound) {
        checkpointTime()
        if let repository, !repository.hasTrainingWriteAccess {
            submitWrite { [weak self] in guard let self else { return }; self.start(configuration, prepared: prepared) }; return
        }
        guard recoveryIssue != .readFailed else { return }
        guard let repository, let first = prepared.questions.first,
              limiter.isPremium || !configuration.freePractice,
              limiter.reserve(questionID: first.id, replacing: record?.current?.id) else { message = limiter.quotaError ?? "今日题量已用完，可查看已完成的练习。"; return }
        do {
            let next = try AccuracyPracticeRecord(ownerKey: repository.ownerKey, is3D: is3D,
                configuration: configuration, bankFingerprint: prepared.fingerprint, questions: prepared.questions)
            var records = [next]
            if var previous = record, previous.status == .active, previous.version == AccuracyPracticeRecord.payloadVersion {
                previous.status = .ended; previous.endedAt = Date(); previous.updatedAt = Date()
                records.insert(previous, at: 0)
            }
            do { try repository.saveAtomically(records) }
            catch {
                limiter.release(questionID: first.id)
                if let id = record?.current?.id { _ = limiter.reserve(questionID: id, admitted: true) }
                throw error
            }
            if let id = record?.current?.id { limiter.release(questionID: id) }
            invalidate()
            activityClock = PracticeActivityClock()
            record = next; lastPrediction = nil; recordedShot = nil; isRetrying = false; practiceAttempt = nil; phase = .aiming; message = nil; recoveryIssue = nil; settingsReturnPhase = nil
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("-accuracy.answerReviewFixture"),
               first.board.id == "accuracy-review-ui-fixture" {
                let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: first.board.target.vector,
                    pocket: first.board.effectiveAim.vector, ballRadius: BallPhysics.radius)
                let dx = ghost.x - first.board.cue.x, dz = ghost.z - first.board.cue.z
                record?.draftDirection = .init(SCNVector3(dx / hypot(dx, dz), 0, dz / hypot(dx, dz)))
                record?.draftVelocity = 1.8
            }
            #endif
            if builtScene { installQuestion() }
        } catch {
            PracticeRecoveryDiagnostics.record(error, stage: "accuracy.start")
            message = "未能开始练习，请重试。"
        }
    }
    func setupScene() {
        // A new SwiftUI host (for example after cancelling settings) must not
        // reinstall the question or replace the restored business phase.
        guard !builtScene else { resumeTeachingActivity(); return }
        builtScene = true
        scene.configureReferenceTableRendering()
        scene.configureShotAwareCamera()
        scene.setupScene(enhancedRendering: false)
        scene.setupVisualizationNodes()
        _ = scene.addPocketMarkers()
        configureTeachingCamera(policy: .p01Replayable)
        installQuestion()
        resumeTeachingActivity()
    }
    private func installQuestion() {
        guard let question = record?.current else { return }
        if question.exactTip == nil, record?.currentAttempt == nil {
            phase = .settings
            recoveryIssue = .cannotContinue; message = nil
            return
        }
        scene.hideAllVisualization(); scene.setIdealObjectLine(nil)
        scene.setFreeAimPreviewLine(nil); scene.railInventory.clear()
        let y = scene.surfaceY + BallPhysics.radius
        scene.applyBallLayout(cueBallPosition: SCNVector3(question.board.cue.x, y, question.board.cue.z),
            targetBallNumber: question.ballNumber, targetPosition: SCNVector3(question.board.target.x, y, question.board.target.z))
        scene.setPracticePocketRoles(current: selectedPocketIndex, next: nil)
        if acknowledgedQuestionID != question.id {
            acknowledgedQuestionID = question.id
            scene.confirmRolePocketSelection(at: selectedPocketIndex)
        }
        topDownContentRevision += 1
        if isRetrying { phase = .aiming; redrawAim() }
        else if record?.currentAttempt?.result?.countsAsAttempt == true {
            phase = .result; presentResult()
        } else if record?.currentAttempt != nil {
            phase = .result
            if record?.currentAttempt?.result == nil {
                let questionID = question.id
                Task { @MainActor in
                    guard self.record?.current?.id == questionID, self.phase == .result else { return }
                    self.strike()
                }
            }
        } else { phase = .aiming; redrawAim() }
        refreshObservationCameraContext()
        scene.discardSavedPerspectiveView()
        if isRetrying, let shot = recordedShot, shot.questionID == question.id,
           ShotReplayCamera.restoreClothOnUndo(shot.camera, in: scene) { return }
        if is3D {
            requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true)
        }
    }
    var canPanToAim: Bool { canAim && currentPlayerAim != nil }
    func nudgeAim(_ degrees: Float) {
        guard canPanToAim, degrees.isFinite, let current = record?.draftDirection else { return }
        let moved = current.vector.rotatedY(degrees * .pi / 180)
        let norm = hypot(moved.x, moved.z)
        record?.draftDirection = .init(SCNVector3(moved.x / norm, 0, moved.z / norm))
        followTeachingAim(spinX: Double(tip.x), spinY: Double(tip.y), updateCue: redrawAim)
        scheduleDraftSave()
    }
    private func redrawAim() {
        guard phase == .aiming, let cue = scene.cueBallNode, let aim = currentPlayerAim else { return }
        scene.hideAllVisualization(); scene.setIdealObjectLine(nil)
        aimLine?.removeFromParentNode()
        centerReferenceLine?.removeFromParentNode()
        scene.setFreeAimPreviewLine(nil)
        guard let target = targetNode else { return }
        let rail = AngleSceneCalculator.rayToInnerRail(from: cue.position, dir: aim)
        func point(_ v: SCNVector3) -> CGPoint { CGPoint(x: CGFloat(v.x), y: CGFloat(v.z)) }
        let resolution = AimLineGeometry.resolve(cue: point(cue.position), dir: point(aim),
            target: point(target.position), ballRadius: CGFloat(AngleSceneCalculator.ballRadius), railEnd: point(rail))
        let closeup = AimCloseupBuilder.currentAim(cue: point(cue.position), direction: point(aim),
            target: point(target.position), number: record?.current?.ballNumber,
            ballRadius: CGFloat(BallPhysics.radius), railEnd: point(rail), previouslyNear: closeupWasNear)
        closeupWasNear = closeup.isNear
        closeupSnapshot = closeup.snapshot
        let y = scene.surfaceY + BallPhysics.radius
        centerReferenceLine = scene.addLine(from: SCNVector3(cue.position.x, y, cue.position.z),
            to: SCNVector3(target.position.x, y, target.position.z),
            color: TrajectoryStyle.TrainingAssist.centerReference, radius: 0.001, placement: .table, layer: .reference)
        centerReferenceLine?.name = "accuracy.centerReferenceLine"
        aimLine = scene.addLine(from: SCNVector3(cue.position.x, y, cue.position.z),
            to: SCNVector3(Float(resolution.lineEnd.x), y, Float(resolution.lineEnd.y)),
            color: TrajectoryStyle.TrainingAssist.aimLine, radius: scene.trajectoryWidths.mainRadius, placement: .table)
        aimLine?.name = "accuracy.aimLine"
        scene.updateCueStick(cueBallPosition: CueStroke.strikePosition(cue: cue.position, aim: aim,
            spinX: Double(tip.x), spinY: Double(tip.y)), aimDirection: aim)
    }
    func trainingObservedTopDown() { markObservation("topDown") }
    func markObservation(_ name: String) {
        guard phase == .aiming, record?.observations.contains(name) == false else { return }
        record?.observations.insert(name)
        if name == "topDown" { let id = record?.current?.id; record?.presentation?.observe(.twoD, questionID: id) }
        scheduleDraftSave()
    }
    func strike() {
        checkpointTime()
        if let repository, !repository.hasTrainingWriteAccess {
            submitWrite { [weak self] in guard let self else { return }; self.strike() }; return
        }
        guard !temporaryTopDownActive, !cameraTransitionBusy,
              phase == .aiming || (phase == .result && record?.currentAttempt?.result?.countsAsAttempt != true),
              let question = record?.current, let repository else { return }
        guard usesCurrentBank() else { return }
        if isRetrying || record?.currentAttempt == nil {
            guard isRetrying || limiter.reserve(questionID: question.id, admitted: true) else { message = limiter.quotaError; return }
            guard let aim = currentPlayerAim, scene.permitsCueStrike(aim: aim, spinX: Double(tip.x), spinY: Double(tip.y)) else {
                notice = .init(text: "当前方向受库边或球遮挡，请调整瞄准方向。"); return
            }
        }
        do {
            guard var next = record else { return }
            if isRetrying {
                let attempt = try next.practiceAttempt()
                practiceAttempt = attempt
                calculate(question: question, attempt: attempt, isPractice: true)
                return
            }
            var attempt = try next.freezeAttempt()
            if attempt.wasPremium == nil {
                attempt.wasPremium = limiter.isPremium
                attempt.presentation = .init(view: .init(is3D: is3D), observed: next.presentation?.observed[question.id] ?? [], premium: limiter.isPremium)
                if let index = next.attempts.firstIndex(where: { $0.id == attempt.id }) { next.attempts[index] = attempt }
                next.presentation?.observe(.init(is3D: is3D), questionID: question.id)
                next.presentation?.submitted[question.id] = .init(is3D: is3D)
            }
            try repository.save(next) // Input is durable before calculation starts.
            record = next
            calculate(question: question, attempt: attempt, isPractice: false)
        } catch { PracticeRecoveryDiagnostics.record(error,stage:"accuracy.freeze"); message = "本次击球未能保存，请重试。" }
    }
    private func calculate(question: AccuracyPracticeQuestion, attempt: AccuracyPracticeAttempt, isPractice: Bool) {
        invalidate()
        let poses = scene.captureBallPoses(), camera = ShotReplayCamera.capture(in: scene)
        // Both planar motion and pocket descent use the displayed table's world height.
        let surfaceY = scene.surfaceY
        let token = generation, cancel = PredictionCancellation()
        cancellation = cancel; phase = .computing; message = nil
        calculation = Task {
            let (result, cameraPlan) = await Task.detached(priority: .userInitiated) {
                let prediction = ShotPredictor.simulateFree(cueBall: question.board.cue.vector, aimDir: attempt.direction.vector,
                    velocity: attempt.velocity, spinX: attempt.fixedTip.x, spinY: attempt.fixedTip.y, surfaceY: surfaceY,
                    balls: [.init(name: ShotInput.targetBallName, position: question.board.target.vector)],
                    cancellation: cancel, recordedStrikeDirection: attempt.direction.vector)
                return (prediction, ShotCameraTransitionPlan.make(prediction: prediction, target: .nominated(ShotInput.targetBallName)))
            }.value
            guard let repository else { return }
            do {
                try await repository.withTrainingWriteAccess {
                    guard !Task.isCancelled, generation == token, record?.current?.id == question.id else { return }
                    calculation = nil; cancellation = nil
                    lastPrediction = result
                    pendingShotCameraPlan = cameraPlan
                    let judged = AccuracyPracticeAttempt.Result(prediction: result, pocketIndex: question.board.pocketIndex)
                    if result.hasFinalTableState, result.recorder != nil {
                        recordedShot = .init(questionID: question.id, attempt: attempt, prediction: result, poses: poses, camera: camera)
                    }
                    if isPractice { practiceAttempt?.result = judged }
                    else {
                        _ = record?.accept(judged, attemptID: attempt.id)
                        if judged.countsAsAttempt {
                            record?.presentation?.accept(questionID: question.id, at: Date(), premium: attempt.wasPremium ?? true)
                        }
                        guard save() else { phase = .saveFailed; return }
                        accountForSavedAttempts()
                    }
                    guard result.hasFinalTableState else { phase = .result; message = "本杆计算未完成，可重试同一杆。"; return }
                    pendingShotCameraPlan = nil
                    play(result, automaticPlan: cameraPlan)
                }
            } catch is CancellationError { }
            catch { PracticeRecoveryDiagnostics.record(error, stage: "accuracy.resultAdmission") }
        }
    }
    private func play(_ prediction: ShotPrediction, replaying shot: RecordedShot? = nil,
                      automaticPlan: ShotCameraTransitionPlan? = nil) {
        guard let question = record?.current, let attempt = shot?.attempt ?? practiceAttempt ?? record?.currentAttempt,
              let recorder = prediction.recorder else { phase = .result; return }
        if shot == nil { installQuestion() }
        phase = .playing
        aimLine?.removeFromParentNode()
        centerReferenceLine?.removeFromParentNode()
        let token = generation
        scene.setFreeAimPreviewLine(nil); scene.hideAllVisualization()
        let y = scene.surfaceY + BallPhysics.radius
        scene.applyBallLayout(cueBallPosition: SCNVector3(question.board.cue.x, y, question.board.cue.z),
            targetBallNumber: question.ballNumber, targetPosition: SCNVector3(question.board.target.x, y, question.board.target.z))
        scene.railInventory.clear()
        if let context = shot ?? recordedShot { scene.restoreBallPoses(context.poses) }
        if let shot { replayCamera.showShot(shot.camera, in: scene, aim: attempt.direction.vector) }
        else if let camera = recordedShot?.camera { scene.restorePerspectiveView(camera) }
        guard let cue = scene.cueBallNode else { phase = .result; return }
        let playback = scene.shotPlayback(recorder: recorder, surfaceY: y, prediction: prediction)
        let strike = CueStroke.strikePosition(cue: cue.position, aim: attempt.direction.vector,
            spinX: Double(attempt.fixedTip.x), spinY: Double(attempt.fixedTip.y))
        scene.updateCueStick(cueBallPosition: strike, aimDirection: attempt.direction.vector)
        scene.runCueStroke(strikePosition: strike, aim: attempt.direction.vector, velocity: attempt.velocity,
            rehearsalEnabled: false, clearanceProbe: { playback.allBallCentersByName(at: Float($0)) }) { [weak self] in
            guard let self, self.generation == token, self.phase == .playing else { return }
            self.beginTeachingRollingCamera(aim: attempt.direction.vector, replaying: self.isReplaying,
                                             automaticPlan: automaticPlan)
            var actions: [(SCNNode, SCNAction)] = []
            for (node, name) in [(self.scene.cueBallNode, ShotInput.cueBallName), (self.targetNode, ShotInput.targetBallName)] {
                guard let node, let action = playback.action(for: node, ballName: name, removeOnPocket: false,
                    maxSimTime: playback.duration,
                    onSimulationTimeApplied: self.scene.cameraRig?.ordinaryShotCameraTimeObserver(ballName: name)) else { continue }
                actions.append((node, action))
            }
            guard !actions.isEmpty else { self.completedPlayback(token); return }
            var remaining = actions.count
            for (node, action) in actions {
                node.runAction(action, forKey: "accuracy.play") { [weak self] in
                    Task { @MainActor in
                        guard let self, self.generation == token else { return }
                        remaining -= 1
                        if remaining == 0 { self.completedPlayback(token) }
                    }
                }
            }
            ShotAudioScheduler.shared.play(prediction: prediction)
        }
    }
    private func completedPlayback(_ token: UUID) {
        guard generation == token else { return }
        if isReplaying { stopPlayback(); return }
        scene.cameraRig?.finishOrdinaryShotCamera()
        scene.railInventory.finishPlayback()
        phase = .result; scene.hideCueStick()
        presentResult()
    }
    /// Restore the original layout with the most recent strike's aim, power and tip.
    /// The persisted first attempt remains the scoring source.
    func retry() {
        guard canRetry else { return }
        let previousAttempt = practiceAttempt ?? record?.currentAttempt
        invalidate(); isRetrying = true; practiceAttempt = nil; lastPrediction = nil
        if let attempt = previousAttempt {
            record?.draftDirection = attempt.direction
            record?.draftVelocity = Double(attempt.velocity)
            record?.draftTip = attempt.fixedTip
        }
        installQuestion()
    }
    /// Replay the recorded trajectory without submitting, judging or saving another attempt.
    func replayLastShot() {
        guard canPlayback, let shot = recordedShot,
              let cue = scene.cueBallNode, let target = targetNode else { return }
        let state = (phase: phase, cue: BallDisplay(cue), target: BallDisplay(target), rails: scene.railInventory.snapshot())
        invalidate()
        replayReturn = state
        replayCamera.begin(in: scene)
        isReplaying = true
        play(shot.prediction, replaying: shot)
    }
    func stopPlayback() {
        guard isReplaying else { return }
        invalidate()
        if phase == .aiming { redrawAim() }
        else if phase == .result { redrawStandardAnswer() }
    }
    private func restoreReplay() {
        guard let state = replayReturn else { return }
        state.cue.restore(scene.cueBallNode); state.target.restore(targetNode)
        scene.railInventory.restore(state.rails)
        replayCamera.finish(in: scene)
        replayReturn = nil; isReplaying = false; phase = state.phase
    }
    func retrySave() {
        if let repository, !repository.hasTrainingWriteAccess {
            submitWrite { [weak self] in guard let self else { return }; self.retrySave() }; return
        }
        guard phase == .saveFailed, save() else { return }
        accountForSavedAttempts()
        if let lastPrediction, lastPrediction.hasFinalTableState {
            let cameraPlan = pendingShotCameraPlan; pendingShotCameraPlan = nil
            play(lastPrediction, automaticPlan: cameraPlan)
        }
        else { phase = .result }
    }
    func next() {
        checkpointTime()
        if let repository, !repository.hasTrainingWriteAccess {
            submitWrite { [weak self] in guard let self else { return }; self.next() }; return
        }
        guard phase == .result, record?.currentAttempt?.result?.countsAsAttempt == true else { return }
        guard usesCurrentBank() else { return }
        if shouldFinish { finish(); return }
        do {
            guard var next = record else { return }
            if next.cursor + 1 == next.questions.count {
                let prepared = try AccuracyPreparedRound.prepare(next.configuration, excluding: Set(next.questions.map { $0.board.id }))
                next.questions += prepared.questions
            }
            try next.advance()
            guard let questionID = next.current?.id, limiter.isPremium || !next.configuration.freePractice,
                  limiter.reserve(questionID: questionID) else { message = limiter.quotaError ?? "今日题量已用完，请查看本轮总结。"; return }
            do { try repository?.save(next) }
            catch { limiter.release(questionID: questionID); throw error }
            invalidate(); record = next; lastPrediction = nil; recordedShot = nil; isRetrying = false; practiceAttempt = nil
            notice = nil
            installQuestion()
        } catch {
            PracticeRecoveryDiagnostics.record(error, stage: "accuracy.next")
            message = "暂时无法进入下一题，请重试。"
        }
    }
    func finish() {
        checkpointTime()
        if let repository, !repository.hasTrainingWriteAccess {
            submitWrite { [weak self] in guard let self else { return }; self.finish() }; return
        }
        guard !isBusy, var next = record else { return }
        next.status = !next.configuration.freePractice && next.validAttempts.count >= TrainingProject.ordinaryRoundCount ? .completed : .ended
        next.endedAt = Date(); next.updatedAt = Date()
        do {
            try repository?.save(next)
            if next.currentAttempt?.result?.countsAsAttempt != true, let id = next.current?.id { limiter.release(questionID: id) }
            activityClock = PracticeActivityClock()
            invalidate(); record = next; phase = .summary
        } catch { PracticeRecoveryDiagnostics.record(error,stage:"accuracy.finish"); message = "练习未能保存，请重试结束。" }
    }
    func reviewLastQuestion() {
        guard phase == .summary, record?.currentAttempt?.result?.countsAsAttempt == true else { return }
        phase = .result
        redrawStandardAnswer()
    }
    func openSettings() {
        guard !isBusy else { return }
        settingsReturnPhase = record == nil ? nil : phase
        phase = .settings
    }
    @discardableResult func cancelSettings() -> Bool {
        guard let previous = settingsReturnPhase else { return false }
        phase = previous; settingsReturnPhase = nil
        if phase == .result { redrawStandardAnswer() }
        return true
    }
    private func showSavedFinalPositions() {
        scene.setFreeAimPreviewLine(nil); scene.hideCueStick()
        guard let result = displayedResult else { return }
        for (node, name) in [(scene.cueBallNode, ShotInput.cueBallName), (targetNode, ShotInput.targetBallName)] {
            if let point = result.finalPositions[name] { node?.position = SCNVector3(point.x, scene.surfaceY + BallPhysics.radius, point.z) }
            node?.isHidden = result.pocketedBalls.contains(name)
        }
    }
    @discardableResult private func save(blocksInteraction: Bool = true) -> Bool {
        // Rejected restoration is read-only until the user explicitly starts anew.
        guard !(phase == .settings && recoveryIssue != nil && settingsReturnPhase == nil) else { return false }
        checkpointTime()
        draftSave?.cancel()
        if is3D, !temporaryTopDownActive { record?.viewBookmark = scene.cameraRig?.trainingBookmark() }
        guard let record, let repository else { return false }
        if !repository.hasTrainingWriteAccess {
            let token = generation
            // Keep only the immutable checkpoint and repository alive after a
            // page closes. Queued navigation/actions must not retain its scene.
            writes.submit(using: repository, blocksInteraction: blocksInteraction,
                isCurrent: { [weak self] in self == nil || self?.generation == token }) { [weak self] in
                if let self { _ = self.save(blocksInteraction: blocksInteraction) }
                else {
                    do { try repository.save(record) }
                    catch { PracticeRecoveryDiagnostics.record(error, stage: "practice.finalCheckpoint") }
                }
            }
            return false
        }
        do { try repository.save(record); return true }
        catch {
            PracticeRecoveryDiagnostics.record(error, stage: "accuracy.save")
            message = "练习尚未保存，请重试。"; return false
        }
    }
    private func scheduleDraftSave() {
        draftSave?.cancel()
        draftSave = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            self?.save(blocksInteraction: false)
        }
    }
    private func submitWrite(_ body: @escaping () -> Void) {
        guard let repository else { return }
        let token = generation
        writes.submit(using: repository, isCurrent: { [weak self] in self?.generation == token }, body)
    }

    private func accountForSavedAttempts() {
        for receipt in record?.presentation?.receipts.values ?? Dictionary<UUID, TrainingConsumptionReceipt>().values {
            if !limiter.reconcile(receipt) { message = limiter.quotaError }
        }
    }
    private func usesCurrentBank() -> Bool {
        do {
            guard record?.bankFingerprint == (try TrainingBankStore.load()).sourceFingerprint else {
                recoveryIssue = .cannotContinue
                settingsReturnPhase = phase; phase = .settings
                return false
            }
            return true
        } catch {
            PracticeRecoveryDiagnostics.record(error, stage: "accuracy.bank")
            message = "练习暂时无法读取，请重试。"; return false
        }
    }
    private func invalidate() {
        pendingShotCameraPlan = nil
        scene.cameraRig?.endP01RollingShot()
        if writes.isWaiting { writes.cancel() }
        else { writes.cancelCheckpoints() }
        notice = nil
        generation = UUID(); cancellation?.cancel(); calculation?.cancel(); calculation = nil
        closeupSnapshot = nil; closeupWasNear = false
        aimLine?.removeFromParentNode()
        centerReferenceLine?.removeFromParentNode()
        scene.hideAllVisualization()
        scene.rootNode.removeAction(forKey: "accuracy.clock")
        scene.cueBallNode?.removeAction(forKey: "accuracy.play")
        targetNode?.removeAction(forKey: "accuracy.play")
        scene.hideCueStick(); ShotAudioScheduler.shared.cancel()
        restoreReplay()
    }
    func suspendTeachingActivity() {
        pageVisible = false
        checkpointTime()
        scene.cancelPocketSelectionFeedback()
        invalidate(); _ = save()
        if phase == .playing || phase == .computing { phase = .result; presentResult() }
    }
    func resumeTeachingActivity() {
        pageVisible = true
        checkpointTime()
        guard builtScene else { return }
        scene.isPaused = false
        // Suspension removes transient aim visuals, not the question/draft.
        // Results and summaries retain their displayed table and business phase.
        if phase == .aiming { redrawAim() }
        else if phase == .result { redrawStandardAnswer() }
    }
    func ownerChanged() {
        // Old-owner callbacks cannot add elapsed time to a new record.
        activityClock = PracticeActivityClock()
        writes.cancel()
        recoveryIssue = nil; settingsReturnPhase = nil
        if let id = record?.current?.id { limiter.release(questionID: id) }
        invalidate(); draftSave?.cancel(); record = nil; lastPrediction = nil; recordedShot = nil; isRetrying = false; practiceAttempt = nil; phase = .settings
        message = "账号已切换，请重新开始练习。"
    }

    func applicationActivityChanged(_ active: Bool) {
        applicationActive = active
        checkpointTime()
        if !active { _ = save(blocksInteraction: false) }
    }

    func layoutEditingChanged(_ editing: Bool) {
        editingLayout = editing
        checkpointTime()
        if editing { _ = save(blocksInteraction: false) }
    }

    private func checkpointTime() {
        guard let current = record, current.ownerKey == repository?.ownerKey else {
            activityClock = PracticeActivityClock()
            return
        }
        let counts: Bool
        switch phase {
        case .aiming, .computing, .playing, .result: counts = true
        case .loading, .settings, .saveFailed, .summary: counts = false
        }
        let delta = activityClock.checkpoint(at: uptime(), running:
            pageVisible && applicationActive && !editingLayout && !isReplaying && counts && current.status == .active)
        // Repository recovery initializes legacy baselines before practice resumes.
        if let seconds = current.activeSeconds, delta > 0 { record?.activeSeconds = seconds + delta }
    }
    // Question ownership excludes all editor operations.
    func selectPocket(at index: Int) {}
    func selectTarget(key: String) {}
    func placeFromPalette(_ key: String) {}
    func palettePlacement(_ key: String, atWorld world: SCNVector3) -> SCNVector3? { nil }
    func removeFromTable(_ key: String) {}
    func dragBegan(node: SCNNode) {}
    func dragMoved(node: SCNNode, worldPosition: SCNVector3) {}
    func dragEnded(node: SCNNode) {}
}
