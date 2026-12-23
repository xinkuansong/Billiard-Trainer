import SwiftUI
import SceneKit
import SwiftData

/// Shared by the scene routes and the sidebar legend.
enum SeparationRouteStyle {
    static let target = UIColor.systemOrange
    static let actual = UIColor.white
    static let reference = TrajectoryStyle.TrainingAssist.routeReference
    static let legendDash = [CGFloat(TrajectoryStyle.mainDash * 200), CGFloat(TrajectoryStyle.mainGap * 200)]
}

@MainActor
final class SeparationPracticeViewModel: ObservableObject, TeachingTableHost {
    enum Phase { case loading, settings, aiming, preparing, playing, result, saveFailed, summary }
    var is3D: Bool { cameraMode == .perspective3D }
    private let questionCameraEntry = TeachingQuestionCameraEntry()
    var teachingQuestionCameraEntry: TeachingQuestionCameraEntry? { questionCameraEntry }
    var teachingQuestionCameraID: UUID? { record?.current?.id }
    var teachingQuestionCameraReady: Bool { teachingActive && builtScene && !isBusy && (phase == .aiming || phase == .result) }
    func refreshTeachingQuestionCameraAim() { if phase == .aiming { redrawCue() } }
    private let initialView3D: Bool
    let scene = AngleTrainingScene(trajectoryWidths: .interactiveTable)
    let limiter: AngleUsageLimiter
    @Published private(set) var record: SeparationPracticeRecord?
    @Published private(set) var phase: Phase = .loading {
        didSet {
            updateTeachingStrokeCamera(locked: isBusy)
            if phase == .result || phase == .summary || phase == .settings { geometryReference.complete() }
            else if phase == .aiming { geometryReference.cancelFreeze() }
        }
    }
    lazy var geometryReference = GeometricReferenceTool(scene: scene) { [weak self] in self?.objectWillChange.send(); self?.scheduleSave() }
    @Published private(set) var actualRoutePresentation: TrajectoryStyle.Presentation = .current
    @Published var message: String?
    @Published private(set) var recoveryIssue: PracticeRecoveryIssue?
    @Published private(set) var notice: TrainingPracticeNotice?
    @Published var cameraMode: AngleTrainingScene.CameraMode
    @Published var cameraTransitionBusy = false
    @Published var temporaryTopDownActive = false
    @Published var topDownContentRevision = 0
    @Published var topDownSelectionChanged = false
    @Published private(set) var isReplaying = false
    @Published var needsSubscription = false
    @Published private(set) var playsStroke: Bool
    @Published private(set) var showsReference: Bool
    private let defaults: UserDefaults
    private var strokePreferenceKey: String { "separationPractice.project.playsStroke" }
    func setPlaysStroke(_ enabled: Bool) {
        guard !isBusy else { return }
        playsStroke = enabled
        defaults.set(enabled, forKey: strokePreferenceKey)
    }
    // Retained for decoding old preferences only; visibility follows the first accepted shot.
    private var referencePreferenceKey: String { "separationPractice.project.keepsReferenceAfterSubmission" }
    var shouldShowReference: Bool { record?.current != nil && record?.currentAttempt == nil }
    func setShowsReference(_ enabled: Bool) {
        guard !isBusy else { return }
        showsReference = enabled
        defaults.set(enabled, forKey: referencePreferenceKey)
        if phase != .settings { prepareReference() }
    }
    typealias QuestionPreparer = @Sendable (SceneTrainingConfiguration, Set<String>) throws -> SeparationQuestionGenerator.Prepared
    private let prepareQuestion: QuestionPreparer
    private struct NextQuestionKey: Equatable {
        let sessionID: UUID, questionID: UUID
        let ownerKey: String
    }
    private final class NextQuestionRequest {
        let key: NextQuestionKey
        let task: Task<SeparationQuestionGenerator.Prepared, Error>
        var prepared: SeparationQuestionGenerator.Prepared?
        init(key: NextQuestionKey, task: Task<SeparationQuestionGenerator.Prepared, Error>) {
            self.key = key; self.task = task
        }
    }
    private var nextQuestionRequest: NextQuestionRequest?
    private var nextQuestionObserver: Task<Void, Never>?
    @Published private(set) var nextQuestionReady = false
    private var teachingActive = false
    private var repository: (any SeparationPracticeRepository)?
    private lazy var writes = TrainingPracticeWriteQueue { [weak self] in
        guard let self else { return }
        self.objectWillChange.send()
        self.updateTeachingStrokeCamera(locked: self.isBusy)
    }
    private var generation = UUID()
    private var work: Task<Void, Never>?
    private var draftSave: Task<Void, Never>?
    private var builtScene = false
    private var targetNodes: [SCNNode] = []
    private var actualNodes: [SCNNode] = []
    private var referenceNodes: [SCNNode] = []
    private var referenceWork: Task<Void, Never>?
    private var referenceQuestionID: UUID?
    private var referenceFailed = false
    private(set) var referenceTrajectory: [SeparationTrajectory.Point]?
    private var objectNodes: [SCNNode] = []
    private var markers: [SCNNode] = []
    private var highlightedQuestionID: UUID?
    private var solvedAim: SCNVector3?
    private var shotPoses: BallPoseSnapshot?
    private var shotCamera: CameraRig.PerspectiveState?
    private var pendingPremium = false
    private var pendingShot: SeparationShot?
    private var pendingShotCameraPlan: ShotCameraTransitionPlan?
    private var settingsReturnPhase: Phase?
    private var activeSince: Date?
    private enum UpgradeIntent { case strike, next, restart }
    private var upgradeIntent: UpgradeIntent?
    #if DEBUG
    @Published private(set) var revealedAt: TimeInterval?
    @Published private(set) var strokeStartedAt: TimeInterval?
    private var cueVisibleAtReveal = false
    private var cueVisibleAtStroke = false
    var diagnostic: String {
        let payload: [String: Any] = ["instrument": instrumentInput.diagnosticValues,
            "referenceInput": record?.current?.demonstrationInput.diagnosticValues ?? [],
            "playerInput": input.diagnosticValues,
            "demoShowing": demonstrationInput != nil,
            "view": is3D ? "3D" : "2D", "session": record?.id.uuidString ?? "", "phase": String(describing: phase), "question": record?.current?.id.uuidString ?? "",
            "input": [input.spinX, input.spinY, input.velocity], "attempts": record?.attempts.count ?? 0,
            "inputAccessible": scene.cueAccessSnapshot?.isAvailable(spinX: Double(input.spinX), spinY: Double(input.spinY)) ?? false,
            "playsStroke": playsStroke, "isReplaying": isReplaying, "geometry": geometryReference.diagnostic,
            "nextQuestionReady": nextQuestionReady, "nextQuestionPending": nextQuestionRequest != nil,
            "cuePosition": scene.cueBallNode.map { [$0.position.x, $0.position.y, $0.position.z] } ?? [],
            "targetPosition": targetNode.map { [$0.position.x, $0.position.y, $0.position.z] } ?? [],
            "objectRouteVisible": !objectNodes.isEmpty,
            "idealPocketLineVisible": scene.pocketLineNode?.isHidden == false,
            "cutAngle": cutAngleDegrees ?? -1,
            "showsReference": showsReference, "referenceReady": referenceTrajectory != nil, "referenceVisible": !referenceNodes.isEmpty,
            "referencePointCount": referenceTrajectory?.count ?? 0,
            "actualVisible": !actualNodes.isEmpty, "targetVisible": !targetNodes.isEmpty,
            "guidesVisible": ["strikeLine", "ghostBall", "pocketLine"].allSatisfy {
                scene.rootNode.childNode(withName: $0, recursively: false)?.isHidden == false
            },
            "revealedAt": revealedAt ?? 0, "strokeStartedAt": strokeStartedAt ?? 0,
            "cueVisible": scene.cueStick?.rootNode.isHidden == false,
            "cueVisibleAtReveal": cueVisibleAtReveal, "cueVisibleAtStroke": cueVisibleAtStroke,
            "averageScore": record?.averageScore ?? -1,
            "questionAverageScore": record?.currentQuestionAverage() ?? -1,
            "latestScore": record?.latestShot?.score?.value ?? -1,
            "scoreVersion": record?.latestShot?.score?.version ?? "",
            "rmsDistanceCM": record?.latestShot?.score?.rmsDistanceCM ?? -1,
            "scoreZeroReason": record?.latestShot?.score?.zeroReason?.rawValue ?? "",
            "spin": [record?.latestShot?.input.spinX ?? 0, record?.latestShot?.input.spinY ?? 0],
            "quota": limiter.questionsUsedToday, "audio": ShotSoundBank.shared.diagnostic]
        return (try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
    #endif
    private var replayCamera = ShotReplayCamera()
    private struct BallDisplay {
        let position: SCNVector3, scale: SCNVector3
        let orientation: simd_quatf
        let hidden: Bool
        let opacity: CGFloat
        init(_ node: SCNNode) {
            position = node.position; scale = node.scale; orientation = node.simdOrientation
            hidden = node.isHidden; opacity = node.opacity
        }
        func restore(_ node: SCNNode?) {
            guard let node else { return }
            node.position = position; node.scale = scale; node.isHidden = hidden; node.opacity = opacity
            BallSpinIntegrator.applyPose(node, orientation)
        }
    }
    private var replayReturn: (Phase, BallDisplay, BallDisplay, PocketRailSnapshot)?
    init(is3D: Bool, limiter: AngleUsageLimiter = .separationTraining, defaults: UserDefaults = .standard,
         prepareQuestion: @escaping QuestionPreparer = { configuration, excluding in
             try SeparationQuestionGenerator.prepare(configuration, excluding: excluding)
         }) {
        self.initialView3D = is3D; self.limiter = limiter; self.defaults = defaults
        self.prepareQuestion = prepareQuestion
        playsStroke = defaults.object(forKey: "separationPractice.project.playsStroke") as? Bool ?? defaults.object(forKey: "separationPractice.\(is3D ? "3D" : "2D").playsStroke") as? Bool ?? SceneTrainingSettingsDefaults.playsStroke
        showsReference = defaults.object(forKey: "separationPractice.project.keepsReferenceAfterSubmission") as? Bool ?? defaults.object(forKey: "separationPractice.\(is3D ? "3D" : "2D").keepsReferenceAfterSubmission") as? Bool ?? SceneTrainingSettingsDefaults.showsReference
        cameraMode = is3D ? .perspective3D : .topDown2D
    }
    deinit {
        nextQuestionRequest?.task.cancel()
        nextQuestionObserver?.cancel()
        draftSave?.cancel()
    }
    var route: String { is3D ? "separationPractice3D" : "separationPractice2D" }
    var title: String { TrainingProject.separation.title }
    var preferencePage: TablePreferencePage { is3D ? .separationPractice3D : .separationPractice2D }
    var targetNode: SCNNode? { scene.targetBallNodes.first }
    var permitsPocketPreview: Bool { record?.current != nil && canAdjust && !isReplaying }
    var selectedPocketIndex: Int { record?.current?.board.pocketIndex ?? 0 }
    var selectedTargetKey: String? { record?.current.map { "_\($0.ballNumber)" } }
    var onTableKeys: [String] {
        let shot = phase == .result || phase == .summary ? record?.latestShot : nil
        let removed = shot?.isTrajectoryOnly == false ? shot?.pocketedBalls : nil
        return practiceTableKeys([(selectedTargetKey, ShotInput.targetBallName)], pocketed: Array(removed ?? []))
    }
    var draggableBalls: [SCNNode] { canAdjust ? geometryReference.draggableNodes : [] }
    var selectableBalls: [SCNNode] { [] }
    var isDragging: Bool { geometryReference.dragging }
    var currentPlayerAim: SCNVector3? { solvedAim ?? record?.current.map { AccuracyTipSelector.referenceDirection($0.board) } }
    @Published private(set) var demonstrationInput: SeparationInput?
    var instrumentInput: SeparationInput { demonstrationInput ?? input }
    var input: SeparationInput { record?.draftInput ?? .init() }
    var velocity: Double {
        get { Double(input.velocity) }
        set {
            guard canAdjust, newValue.isFinite else { return }
            record?.draftInput.velocity = Float(min(ShotTuning.velocityRange.upperBound,
                max(ShotTuning.velocityRange.lowerBound, newValue)))
            scheduleSave()
        }
    }
    func setSpin(_ x: Double, _ y: Double) {
        guard canAdjust else { return }
        var next = input; next.spinX = Float(x); next.spinY = Float(y)
        guard next.isValid else { return }
        record?.draftInput = next; redrawCue(); scheduleSave()
    }
    var isBusy: Bool { writes.isWaiting || [.preparing, .playing, .saveFailed].contains(phase) }
    var permitsTemporaryTopDown: Bool { !isBusy }
    var canAdjust: Bool { !writes.isWaiting && phase == .aiming && !temporaryTopDownActive && !cameraTransitionBusy }
    var canRetry: Bool { !writes.isWaiting && phase == .result && record?.latestShot != nil && !temporaryTopDownActive && !cameraTransitionBusy }
    var canPlayback: Bool { !writes.isWaiting && (phase == .result || phase == .aiming) && record?.latestShot != nil && !temporaryTopDownActive && !cameraTransitionBusy }
    var shouldFinish: Bool {
        record.map { $0.status != .active || (!$0.configuration.freePractice && $0.attempts.count >= 15) } == true
            || limiter.isLimitReached
    }
    var primaryTitle: String { primaryKind.legacyTitle }
    var primaryKind: TeachingPrimaryAction {
        if isReplaying { return .stop }
        switch phase {
        case .saveFailed: return .retrySave
        case .result: return shouldFinish ? .viewSummary : .nextQuestion
        case .playing: return .shooting
        default: return playsStroke ? .shoot : .submit
        }
    }
    var outcomeText: String { record?.latestShot?.resultText ?? "" }
    private func permitted(newQuestion: Bool = false) -> Bool {
        limiter.refreshDay()
        if !limiter.isPremium && (record?.configuration.freePractice == true || (newQuestion && limiter.isLimitReached)) {
            upgradeIntent = newQuestion ? .next : .strike
            needsSubscription = true; return false
        }
        if !newQuestion, let id = record?.current?.id,
           record?.presentation?.receipts[id] == nil, record?.presentation?.legacyConsumed.contains(id) != true,
           !limiter.reserve(questionID: id, admitted: true) {
            message = limiter.quotaError; return false
        }
        return true
    }
    func attach(context: ModelContext) {
        attach(repository: LocalSeparationPracticeRepository(context: context))
    }
    func attach(repository: any SeparationPracticeRepository) {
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
            let result = try repository.recovery(is3D: initialView3D, compatible: {
                $0.bankFingerprint == fingerprint && $0.current != nil
            })
            recoveryIssue = nil; message = nil
            record = result.candidate
            if record == nil, let rejected = result.rejectedCandidate {
                record = rejected; recoveryIssue = .cannotContinue; phase = .settings
                cameraMode = (rejected.presentation?.current.is3D ?? rejected.is3D) ? .perspective3D : .topDown2D
                return
            }
            let preferred = (defaults === UserDefaults.standard ? TablePreferencesStore.shared : TablePreferencesStore(defaults: defaults)).beginTraining(.separation, source3D: record?.is3D ?? initialView3D)
            if record?.presentation == nil, record != nil {
                record?.presentation = .init(is3D: record?.is3D ?? preferred, legacyConsumed: Set(record?.attempts.map(\.questionID) ?? []))
            }
            cameraMode = (record?.presentation?.current.is3D ?? preferred) ? .perspective3D : .topDown2D
            if let id = record?.current?.id, record?.presentation?.receipts[id] == nil,
               record?.presentation?.legacyConsumed.contains(id) != true { _ = limiter.reserve(questionID: id, admitted: true) }
            shotPoses = record.map { decodePoses($0.initialPoses) }
            if let record, !record.isCompatible || record.bankFingerprint != fingerprint {
                throw SeparationQuestionGenerator.Failure.incompatible
            }
            phase = record == nil ? .settings : (record?.showingResult == true ? .result : .aiming)
            accountForSavedAttempts(); activeSince = Date()
        } catch {
            PracticeRecoveryDiagnostics.record(error, stage: "separation.restore")
            recoveryIssue = .readFailed; phase = .settings
        }
    }
    func start(_ configuration: SceneTrainingConfiguration, prepared: SeparationQuestionGenerator.Prepared) {
        if let repository, !repository.hasTrainingWriteAccess {
            submitWrite { [weak self] in guard let self else { return }; self.start(configuration, prepared: prepared) }; return
        }
        guard recoveryIssue != .readFailed, let repository else { return }
        guard limiter.isPremium || (!configuration.freePractice && !limiter.isLimitReached) else {
            needsSubscription = true; return
        }
        discardNextQuestion()
        do {
            checkpointTime()

            let next = SeparationPracticeRecord(ownerKey: repository.ownerKey, is3D: is3D,
                configuration: configuration, prepared: prepared)
            guard let id = next.current?.id, limiter.reserve(questionID: id, replacing: record?.current?.id) else {
                message = limiter.quotaError; needsSubscription = limiter.isLimitReached; return
            }
            var records = [next]
            if var old = record, old.status == .active, old.isCompatible { old.status = .ended; records.insert(old, at: 0) }
            do { try repository.saveAtomically(records) }
            catch {
                limiter.release(questionID: id)
                if let oldID = record?.current?.id { _ = limiter.reserve(questionID: oldID, admitted: true) }
                throw error
            }
            if let oldID = record?.current?.id { limiter.release(questionID: oldID) }
            invalidate(); record = next; phase = .aiming; solvedAim = nil; recoveryIssue = nil; message = nil
            shotPoses = nil; shotCamera = nil; activeSince = Date(); settingsReturnPhase = nil
            if builtScene { installQuestion() }
        } catch {
            PracticeRecoveryDiagnostics.record(error, stage: "separation.start")
            message = "未能开始练习，请重试。"
        }
    }
    func setupScene() {
        guard !builtScene else { resumeTeachingActivity(); return }
        teachingActive = true
        builtScene = true; scene.configureReferenceTableRendering()
        scene.configureShotAwareCamera()
        scene.setupScene(enhancedRendering: false); scene.setupVisualizationNodes()
        markers = scene.addPocketMarkers(); configureTeachingCamera(policy: .p01Replayable); installQuestion()
    }
    private func seatBalls() {
        guard let question = record?.current else { return }
        let y = scene.surfaceY + BallPhysics.radius
        scene.applyBallLayout(cueBallPosition: .init(question.board.cue.x, y, question.board.cue.z),
            targetBallNumber: question.ballNumber, targetPosition: .init(question.board.target.x, y, question.board.target.z))
        scene.railInventory.clear()
        if let shotPoses { scene.restoreBallPoses(shotPoses) }
    }
    private func installQuestion() {
        guard let question = record?.current else { return }
        let referenceDraft = record?.geometricReference
        defer { if let referenceDraft { geometryReference.restore(referenceDraft); if phase == .result { geometryReference.complete() } } }
        scene.hideAllVisualization(); scene.setIdealObjectLine(nil); scene.setFreeAimPreviewLine(nil)
        seatBalls(); drawAimingGuides()
        if shotPoses == nil { shotPoses = scene.captureBallPoses() }
        record?.initialPoses = encodePoses(shotPoses ?? [:])
        _ = save()
        for (index, node) in markers.enumerated() {
            scene.setPocketHighlight(node, style: index == question.board.pocketIndex ? .selected : .viable, confirmsSelection: false)
        }
        if highlightedQuestionID != question.id {
            highlightedQuestionID = question.id
            scene.confirmPocketSelection(at: question.board.pocketIndex)
        }
        topDownContentRevision += 1
        drawTarget(); clearActual(); prepareReference()
        if record?.showingResult == true { showFinal(); drawActual(); phase = .result }
        else { phase = .aiming; drawActual(showsObjectRoute: false, presentation: .historical); redrawCue() }
        refreshObservationCameraContext()
        scene.discardSavedPerspectiveView()
        scheduleTeachingQuestionCameraEntry()
        refreshNextQuestion()
    }
    /// Fixed geometric references belong to the question, like its target route.
    /// They do not predict a new shot or reveal the answer's tip / speed.
    var cutAngleDegrees: Double? {
        guard let board = record?.current?.board else { return nil }
        let y = scene.surfaceY + BallPhysics.radius
        let cue = SCNVector3(board.cue.x, y, board.cue.z)
        let target = SCNVector3(board.target.x, y, board.target.z)
        let pocket = AngleSceneCalculator.effectivePocketAimPoint(
            targetBall: target, pocketIndex: board.pocketIndex, surfaceY: scene.surfaceY)
        return AngleSceneCalculator.cutAngle(cueBall: cue, targetBall: target, pocket: pocket)
    }
    var latestScoreTitle: String {
        record?.latestShot != nil && record?.showingResult == false && !isBusy ? "上杆得分" : "本杆得分"
    }
    private func drawAimingGuides() {
        guard let question = record?.current else { scene.hideAllVisualization(); return }
        let y = scene.surfaceY + BallPhysics.radius
        let cue = SCNVector3(question.board.cue.x, y, question.board.cue.z)
        let target = SCNVector3(question.board.target.x, y, question.board.target.z)
        let pocket = AngleSceneCalculator.effectivePocketAimPoint(
            targetBall: target, pocketIndex: question.board.pocketIndex, surfaceY: scene.surfaceY)
        scene.updateVisualization(cueBall: cue, targetBall: target, pocket: pocket,
            showAngleAnnotations: false, showOverlapMarkers: false, showLineLabels: false,
            showStrikeLine: true, showPocketLine: true, showDiagramAngle: false, showGhostBall: true,
            pocketLineExtent: .targetBall)
    }
    private func points(_ line: [SeparationTrajectory.Point]) -> [SCNVector3] {
        line.map { .init($0.position.x, scene.surfaceY + BallPhysics.radius, $0.position.z) }
    }
    private func drawTarget() {
        targetNodes.forEach { $0.removeFromParentNode() }; targetNodes = []
        scene.addDashedPolyline(points(record?.current?.target ?? []), color: SeparationRouteStyle.target,
            placement: .table, into: &targetNodes)
        targetNodes.forEach { $0.name = "separation.target" }
    }
    /// A question-scoped baseline; never consumes player input, a submission, or an attempt.
    private func prepareReference() {
        guard shouldShowReference else {
            clearReference(); topDownContentRevision += 1; return
        }
        guard builtScene, teachingActive, let question = record?.current else { return }
        if referenceQuestionID != question.id {
            clearReference()
            referenceQuestionID = question.id
        }
        guard referenceTrajectory == nil, referenceWork == nil, !referenceFailed else { return }
        let surface = scene.surfaceY, profile = AccuracyTipSelector.renderedProfile()
        referenceWork = Task { [weak self] in
            let worker = Task.detached(priority: .userInitiated) {
                let prediction = try SeparationQuestionGenerator.solve(board: question.board,
                    input: SeparationInput(), surfaceY: surface, profile: profile)
                // Keep the real route even when this fixed speed cannot pot the object ball.
                return try SeparationTrajectory.extract(prediction)
            }
            do {
                let line = try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
                guard let self, !Task.isCancelled, self.record?.current?.id == question.id,
                      self.shouldShowReference, self.referenceQuestionID == question.id else { return }
                self.referenceTrajectory = line
                self.scene.addDashedPolyline(self.points(line), color: SeparationRouteStyle.reference, radius: self.scene.trajectoryWidths.hintRadius,
                    placement: .table, into: &self.referenceNodes)
                self.referenceNodes.forEach {
                    $0.name = "separation.reference"
                    // Actual / target paths stay legible when they coincide with the baseline.
                    $0.renderingOrder -= 1
                }
                self.topDownContentRevision += 1
                self.referenceWork = nil
            } catch is CancellationError {
                // The owner of cancellation resets referenceWork; no stale callback may replace it.
            } catch {
                guard let self, !Task.isCancelled, self.record?.current?.id == question.id,
                      self.shouldShowReference, self.referenceQuestionID == question.id else { return }
                self.referenceWork = nil
                self.referenceFailed = true
                if let feedback = TrainingPracticeNotice.recoverable(error, reference: true) {
                    self.notice = feedback
                } else {
                    PracticeRecoveryDiagnostics.record(error,stage:"separation.reference"); self.message = "参考轨迹暂时无法生成，请重试。"
                }
            }
        }
    }
    private func clearReference() {
        referenceWork?.cancel(); referenceWork = nil
        referenceNodes.forEach { $0.removeFromParentNode() }; referenceNodes = []
        referenceTrajectory = nil; referenceQuestionID = nil; referenceFailed = false
    }
    private func clearActual() {
        actualNodes.forEach { $0.removeFromParentNode() }; actualNodes = []
        objectNodes.forEach { $0.removeFromParentNode() }; objectNodes = []
        drawAimingGuides()
    }
    private func drawActual(showsObjectRoute: Bool = true, presentation: TrajectoryStyle.Presentation = .current) {
        actualRoutePresentation = presentation
        prepareReference()
        clearActual()
        topDownContentRevision += 1
        guard record?.latestShot != nil else { return }
        scene.addDashedPolyline(points(record?.latestShot?.trajectory ?? []), color: presentation.color(SeparationRouteStyle.actual),
            placement: .table, into: &actualNodes)
        actualNodes.forEach { $0.name = "separation.actual" }
        guard showsObjectRoute else { return }
        scene.pocketLineNode?.isHidden = true
        scene.addDashedPolyline(points(record?.latestShot?.objectTrajectory ?? []),
            color: presentation.color(TrajectoryStyle.potColor(forNumber: record?.current?.ballNumber ?? 1)),
            placement: .table, into: &objectNodes)
        objectNodes.forEach { $0.name = "separation.objectActual" }
    }
    func prepareGeometryReference() {
        guard canAdjust, let question = record?.current else { return }
        let y = scene.surfaceY + BallPhysics.radius
        geometryReference.update(identity: "\(question.id)",
            cue: .init(question.board.cue.x, y, question.board.cue.z),
            target: .init(question.board.target.x, y, question.board.target.z),
            pocketIndex: selectedPocketIndex)
    }
    private func redrawCue() {
        prepareGeometryReference()
        guard phase == .aiming, let cue = scene.cueBallNode, let aim = currentPlayerAim else { return }
        scene.updateCueStick(cueBallPosition: CueStroke.strikePosition(cue: cue.position, aim: aim,
            spinX: Double(input.spinX), spinY: Double(input.spinY)), aimDirection: aim)
    }
    func strike() {
        guard canAdjust, permitted(), let question = record?.current else { return }
        pendingPremium = limiter.isPremium
        prepareGeometryReference(); geometryReference.freeze()
        invalidate(preservingCue: true)
        let token = generation, frozen = input, surface = scene.surfaceY, animate = playsStroke
        shotPoses = scene.captureBallPoses(); shotCamera = ShotReplayCamera.capture(in: scene)
        record?.initialPoses = encodePoses(shotPoses ?? [:])
        #if DEBUG
        revealedAt = nil; strokeStartedAt = nil; cueVisibleAtReveal = false; cueVisibleAtStroke = false
        #endif
        phase = .preparing; message = nil
        work = Task {
            let worker = Task.detached(priority: .userInitiated) { () throws -> (SeparationShot, ShotCameraTransitionPlan?) in
                let prediction = try SeparationQuestionGenerator.solve(board: question.board, input: frozen,
                    surfaceY: surface, profile: AccuracyTipSelector.renderedProfile())
                return (try SeparationShot(question: question, input: frozen, prediction: prediction, surfaceY: surface),
                        ShotCameraTransitionPlan.make(prediction: prediction, target: .nominated(ShotInput.targetBallName)))
            }
            do {
                let (shot, cameraPlan) = try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
                guard !Task.isCancelled, token == generation, question.id == record?.current?.id else { return }
                var submission = shot
                submission.playsStroke = animate
                submission.presentation = .init(view: .init(is3D: is3D),
                    observed: record?.presentation?.observed[question.id] ?? [], premium: pendingPremium)
                pendingShot = submission
                pendingShotCameraPlan = cameraPlan
                commitAndPlay()
            } catch {
                guard token == generation, !Task.isCancelled else { return }
                phase = .aiming
                if let feedback = TrainingPracticeNotice.recoverable(error) { notice = feedback }
                else {
                    PracticeRecoveryDiagnostics.record(error,stage:"separation.strike")
                    if let failure=error as? SeparationQuestionGenerator.Failure,case .incompatible=failure {
                        recoveryIssue = .cannotContinue;settingsReturnPhase = .aiming;phase = .settings;message=nil
                    } else { message="本次击球未能完成，请重试。" }
                }
                redrawCue()
            }
        }
    }
    private func commitAndPlay() {
        if let repository, !repository.hasTrainingWriteAccess {
            submitWrite { [weak self] in guard let self else { return }; self.commitAndPlay() }; return
        }
        guard let pendingShot, var next = record, let repository else { return }
        checkpointTime(); next.activeSeconds = record?.activeSeconds ?? next.activeSeconds
        next.geometricReference = geometryReference.snapshot
        next.presentation?.accept(questionID: pendingShot.questionID, at: pendingShot.submittedAt, premium: pendingPremium)
        next.accept(pendingShot); next.showingResult = pendingShot.isTrajectoryOnly
        next.finalPoses = [:]
        solvedAim = pendingShot.direction.vector
        if is3D, scene.cameraRig?.overviewControlSelected != true, scene.cameraRig?.observesCloth != true {
            // Keep the selected first/third-person mode; prepare the selected camera before the stroke.
            requestPlayerView(scene.cameraRig?.twoViewMode ?? .thirdPerson, animated: false)
        }
        shotCamera = ShotReplayCamera.capture(in: scene)
        if is3D { next.shotBookmark = scene.cameraRig?.trainingBookmark() }
        do { try repository.save(next) }
        catch LocalSeparationPracticeRepository.Failure.oversizedRecord {
            self.pendingShot = nil; pendingShotCameraPlan = nil; phase = .aiming
            message = "本题的轨迹记录过大，请调整打点或力度后重试；尚未扣除题数。"; return
        }
        catch { phase = .saveFailed; message = "未能保存本杆，请重试保存；尚未扣除题数。"; return }
        let cameraPlan = pendingShotCameraPlan
        record = next; self.pendingShot = nil; pendingShotCameraPlan = nil; accountForSavedAttempts()
        refreshNextQuestion()
        if pendingShot.isTrajectoryOnly {
            beginTeachingRollingCamera(aim: pendingShot.direction.vector, replaying: false, automaticPlan: cameraPlan)
            scene.cameraRig?.finishOrdinaryShotCamera()
            scene.hideCueStick(); drawActual(); phase = .result
            refreshObservationCameraContext()
            return
        }
        // Establish the compensated address and directly start the ordinary cue stroke.
        if let cue = scene.cueBallNode {
            scene.updateCueStick(cueBallPosition: CueStroke.strikePosition(cue: cue.position, aim: pendingShot.direction.vector,
                spinX: Double(pendingShot.input.spinX), spinY: Double(pendingShot.input.spinY)),
                aimDirection: pendingShot.direction.vector)
        }
        drawActual(); scene.isPaused = false
        #if DEBUG
        revealedAt = ProcessInfo.processInfo.systemUptime
        cueVisibleAtReveal = scene.cueStick?.rootNode.isHidden == false
        #endif
        play(pendingShot, automaticPlan: cameraPlan)
    }
    func retrySave() { guard phase == .saveFailed else { return }; commitAndPlay() }
    private func play(_ shot: SeparationShot, automaticPlan: ShotCameraTransitionPlan? = nil) {
        phase = .playing
        if !isReplaying { record?.showingResult = true; _ = save() }
        #if DEBUG
        strokeStartedAt = ProcessInfo.processInfo.systemUptime
        cueVisibleAtStroke = scene.cueStick?.rootNode.isHidden == false
        #endif
        if isReplaying { seatBalls() }
        if demonstrationInput == nil { solvedAim = shot.direction.vector }
        if isReplaying {
            if shotCamera == nil, let saved = record?.shotBookmark, let cue = scene.cueBallNode?.position {
                scene.cameraRig?.restoreTrainingBookmark(saved, cue: cue, aim: shot.direction.vector)
            } else { replayCamera.showShot(shotCamera, in: scene, aim: shot.direction.vector) }
        }
        guard let cue = scene.cueBallNode else { phase = .result; return }
        let prediction = shot.prediction()
        guard let recorder = prediction.recorder else { phase = .result; return }
        let playback = scene.shotPlayback(recorder: recorder, surfaceY: scene.surfaceY + BallPhysics.radius,
                                          prediction: prediction)
        if !isReplaying {
            var terminal = shotPoses ?? [:]
            for (key, name) in [(PositionPlayBall.cueKey, ShotInput.cueBallName), (selectedTargetKey ?? "", ShotInput.targetBallName)] {
                let node = SCNNode()
                node.simdOrientation = terminal[key] ?? BallSpinIntegrator.identityOrientation
                let end = shot.captures.first { $0.name == name }?.frame.time ?? shot.duration
                let steps = max(1, Int(ceil(end * 240)))
                var previous = playback.stateAt(ballName: name, time: 0)?.angularVelocity ?? SCNVector3Zero
                for index in 1...steps {
                    let now = Float(index)*end/Float(steps)
                    let omega = playback.stateAt(ballName: name, time: now)?.angularVelocity ?? SCNVector3Zero
                    BallSpinIntegrator.advance(node: node, from: previous, to: omega, dt: end/Float(steps))
                    previous = omega
                }
                terminal[key] = node.simdOrientation
            }
            record?.finalPoses = encodePoses(terminal); _ = save()
        }
        let strike = CueStroke.strikePosition(cue: cue.position, aim: shot.direction.vector,
            spinX: Double(shot.input.spinX), spinY: Double(shot.input.spinY))
        scene.updateCueStick(cueBallPosition: strike, aimDirection: shot.direction.vector)
        let token = generation
        scene.runCueStroke(strikePosition: strike, aim: shot.direction.vector, velocity: shot.input.velocity,
            rehearsalEnabled: false,
            clearanceProbe: { playback.allBallCentersByName(at: Float($0)) }) { [weak self] in
            guard let self, self.generation == token, self.phase == .playing else { return }
            self.beginTeachingRollingCamera(aim: shot.direction.vector, replaying: self.isReplaying,
                                             automaticPlan: automaticPlan)
            var actions: [(SCNNode, SCNAction)] = []
            for (node, name) in [(self.scene.cueBallNode, ShotInput.cueBallName), (self.targetNode, ShotInput.targetBallName)] {
                if let node, let action = playback.action(for: node, ballName: name, removeOnPocket: false,
                                                          maxSimTime: playback.duration,
                                                          onSimulationTimeApplied: self.scene.cameraRig?.ordinaryShotCameraTimeObserver(ballName: name)) { actions.append((node, action)) }
            }
            guard !actions.isEmpty else { self.completedPlayback(token); return }
            var remaining = actions.count
            for (node, action) in actions {
                node.runAction(action, forKey: "separation.play") { [weak self] in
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
        guard token == generation else { return }
        if isReplaying { stopPlayback(); return }
        scene.cameraRig?.finishOrdinaryShotCamera()
        scene.railInventory.finishPlayback()
        scene.hideCueStick(); phase = .result; refreshObservationCameraContext()
        record?.finalPoses = encodePoses(scene.captureBallPoses())
        _ = save()
    }
    func retry() {
        guard canRetry, permitted(), let shot = record?.latestShot else { return }
        invalidate(); record?.draftInput = shot.input; record?.showingResult = false
        solvedAim = shot.direction.vector; phase = .aiming
        seatBalls(); drawActual(showsObjectRoute: false, presentation: .historical)
        if let shotCamera { scene.restorePerspectiveView(shotCamera) }
        else if let saved = record?.shotBookmark, let cue = scene.cueBallNode?.position {
            scene.cameraRig?.restoreTrainingBookmark(saved, cue: cue, aim: shot.direction.vector)
        }
        redrawCue(); geometryReference.restore(); _ = save()
        scene.remindTargetPocket(at: selectedPocketIndex)
    }
    private func beginReplay() -> Bool {
        guard canPlayback, let cue = scene.cueBallNode, let target = targetNode else { return false }
        let state = (phase, BallDisplay(cue), BallDisplay(target), scene.railInventory.snapshot())
        invalidate(); replayReturn = state; replayCamera.begin(in: scene); isReplaying = true
        return true
    }

    func replayLastShot() {
        guard let shot = record?.latestShot, beginReplay() else { return }
        drawActual(); play(shot)
    }

    var canReplayReference: Bool {
        phase == .result && canPlayback && record?.demonstrationUnlocked == true
    }

    func replayReference() {
        guard canReplayReference, let question = record?.current, beginReplay() else { return }
        let token = generation
        demonstrationInput = question.demonstrationInput
        phase = .preparing
        work = question.loadDemonstration(surfaceY: scene.surfaceY) { [weak self] result in
            guard let self, generation == token else { return }
            switch result {
            case .success(let shot):
                drawActual()
                play(shot)
            case .failure(let error):
                demonstrationInput = nil
                stopPlayback()
                PracticeRecoveryDiagnostics.record(error,stage:"separation.demonstration"); message = "示范暂时无法完成，请重试。"
            }
        }
    }
    func stopPlayback() {
        guard isReplaying else { return }
        let displayed = demonstrationInput
        invalidate()
        demonstrationInput = displayed
        if phase == .aiming { drawActual(showsObjectRoute: false, presentation: .historical); redrawCue() }
    }
    private func restoreReplay() {
        guard let state = replayReturn else { return }
        state.1.restore(scene.cueBallNode); state.2.restore(targetNode)
        replayCamera.finish(in: scene); phase = state.0; record?.showingResult = state.0 == .result
        replayReturn = nil; isReplaying = false
        if phase == .aiming { drawActual(showsObjectRoute: false, presentation: .historical) }
    }
    private var nextQuestionKey: NextQuestionKey? {
        guard let record, let question = record.current, let repository,
              repository.ownerKey == record.ownerKey else { return nil }
        return .init(sessionID: record.id, questionID: question.id, ownerKey: record.ownerKey)
    }
    private var canPrepareNextQuestion: Bool {
        guard teachingActive, phase != .settings, phase != .summary, phase != .loading,
              let record, record.status == .active, nextQuestionKey != nil else { return false }
        // Reserve the current unanswered question before speculating on another free question.
        guard record.configuration.freePractice || (record.questionNumber < 15 && record.attempts.count < 15) else { return false }
        if !limiter.isPremium {
            guard !record.configuration.freePractice else { return false }
            return limiter.remainingToday > (record.currentAttempt == nil ? 1 : 0)
        }
        return true
    }
    private func discardNextQuestion() {
        nextQuestionObserver?.cancel(); nextQuestionObserver = nil
        nextQuestionRequest?.task.cancel(); nextQuestionRequest = nil
        nextQuestionReady = false
    }
    /// A single speculative slot, never a recorded/charged question. Also called when rights change.
    func refreshNextQuestion() {
        guard canPrepareNextQuestion, let key = nextQuestionKey, let record else {
            discardNextQuestion(); return
        }
        if nextQuestionRequest?.key == key { return }
        discardNextQuestion()
        let configuration = record.configuration, excluded = Set(record.questions.map { $0.board.id })
        let prepare = prepareQuestion
        let worker = Task.detached(priority: .utility) { try prepare(configuration, excluded) }
        let request = NextQuestionRequest(key: key, task: worker)
        nextQuestionRequest = request
        nextQuestionObserver = Task { [weak self] in
            do {
                let prepared = try await worker.value
                guard !Task.isCancelled, let self, self.nextQuestionRequest === request else { return }
                guard self.nextQuestionKey == key, self.canPrepareNextQuestion else {
                    self.discardNextQuestion(); return
                }
                guard prepared.fingerprint == self.record?.bankFingerprint,
                      !excluded.contains(prepared.question.board.id) else {
                    self.discardNextQuestion(); return
                }
                request.prepared = prepared; self.nextQuestionReady = true
            } catch {
                // Speculation is silent; a foreground Next may retry and surface its own failure.
                guard !Task.isCancelled, let self, self.nextQuestionRequest === request else { return }
                self.discardNextQuestion()
            }
        }
    }
    func next() {
        guard !writes.isWaiting else { return }
        guard phase == .result else { return }
        limiter.refreshDay()
        if shouldFinish { finish(); return }
        guard permitted(newQuestion: true) else { discardNextQuestion(); return }
        refreshNextQuestion()
        guard let request = nextQuestionRequest else { return }
        invalidate(); let token = generation; phase = .preparing; message = nil
        if let prepared = request.prepared {
            // Reuse the prepared question; only write admission may suspend.
            submitWrite { [weak self] in guard let self else { return };
                do { try self.installNextQuestion(prepared, request: request, token: token) }
                catch { self.handleNextFailure(error) }
            }
        } else {
            work = Task { [weak self] in
                do {
                    let prepared = try await request.task.value
                    guard !Task.isCancelled, let self, self.generation == token else { return }
                    guard let repository = self.repository else { return }
                    try await repository.withTrainingWriteAccess {
                        try self.installNextQuestion(prepared, request: request, token: token)
                    }
                } catch {
                    guard !Task.isCancelled, let self, self.generation == token else { return }
                    self.phase = .result
                    if self.shouldFinish { self.finish(); return }
                    guard self.permitted(newQuestion: true) else { self.discardNextQuestion(); return }
                    if !(error is CancellationError) { self.handleNextFailure(error) }
                }
            }
        }
    }
    private func handleNextFailure(_ error: Error) {
        PracticeRecoveryDiagnostics.record(error, stage: "separation.next")
        if let failure = error as? SeparationQuestionGenerator.Failure, case .incompatible = failure {
            recoveryIssue = .cannotContinue
            settingsReturnPhase = .result; phase = .settings
            message = nil
        } else {
            phase = .result
            message = "暂时无法进入下一题，请重试。"
        }
    }
    private func installNextQuestion(_ prepared: SeparationQuestionGenerator.Prepared,
                                     request: NextQuestionRequest, token: UUID) throws {
        guard generation == token, nextQuestionKey == request.key else { return }
        // Recheck after awaiting: quota, subscription and owner may change while generating.
        limiter.refreshDay()
        if shouldFinish { phase = .result; finish(); return }
        guard permitted(newQuestion: true), teachingActive else {
            discardNextQuestion(); phase = .result; return
        }
        guard var next = record, let repository else { return }
        guard prepared.fingerprint == next.bankFingerprint,
              !next.questions.contains(where: { $0.board.id == prepared.question.board.id }) else {
            discardNextQuestion(); throw SeparationQuestionGenerator.Failure.incompatible
        }
        // A revoked and later restored entitlement can create a new request for the same key.
        // Never resurrect the cancelled request simply because the question still matches.
        guard nextQuestionRequest === request, !request.task.isCancelled else { phase = .result; return }
        // Keep a valid result for a save retry; consume the slot only after the atomic save succeeds.
        request.prepared = prepared; nextQuestionRequest = request; nextQuestionReady = true
        checkpointTime(); next.activeSeconds = record?.activeSeconds ?? next.activeSeconds
        let payloadSize = try next.encodedPayload().count
        let segmentFull = next.configuration.freePractice && (next.attempts.count >= 10 || payloadSize >= 512_000)
        var archived: SeparationPracticeRecord?
        if segmentFull {
            archived = next; archived?.status = .completed; archived?.updatedAt = Date()
            next = next.continuation(prepared: prepared)
        } else { next.questions.append(prepared.question); next.cursor += 1 }
        next.draftInput = .init()
        next.demonstrationProgress = nil
        next.latestShot = nil; next.showingResult = false; next.updatedAt = Date()
        next.initialPoses = [:]; next.finalPoses = [:]
        next.viewBookmark = nil; next.shotBookmark = nil; next.geometricReference = nil
        guard let id = next.current?.id, limiter.reserve(questionID: id) else {
            throw TrainingQuotaLedger.Failure.unreadable
        }
        let view = next.presentation?.current ?? .init(is3D: is3D)
        next.presentation?.observe(view, questionID: id)
        do { try repository.saveAtomically(archived.map { [$0, next] } ?? [next]) }
        catch { limiter.release(questionID: id); throw error }
        discardNextQuestion()
        record = next.retainingRequiredReplays; shotPoses = nil; shotCamera = nil; solvedAim = nil; installQuestion()
    }
    func finish() {
        if let repository, !repository.hasTrainingWriteAccess {
            submitWrite { [weak self] in guard let self else { return }; self.finish() }; return
        }
        guard !isBusy else { return }
        discardNextQuestion()
        checkpointTime()
        guard var next = record else { return }
        next.status = !next.configuration.freePractice && next.attempts.count >= 15 ? .completed : .ended
        next.updatedAt = Date()
        do { try repository?.save(next); record = next; if let id = next.current?.id { limiter.release(questionID: id) }; invalidate(); phase = .summary; activeSince = nil }
        catch { PracticeRecoveryDiagnostics.record(error,stage:"separation.finish"); message = "练习未能保存，请重试结束。" }
    }
    func reviewLastQuestion() {
        if phase == .summary, record?.latestShot != nil { phase = .result; activeSince = Date() }
    }
    func restart() {
        limiter.refreshDay()
        guard limiter.isPremium || !limiter.isLimitReached else {
            upgradeIntent = .restart; needsSubscription = true; return
        }
        openSettings()
    }
    func subscriptionDismissed() {
        let intent = upgradeIntent; upgradeIntent = nil
        guard limiter.isPremium else { return }
        switch intent {
        case .strike: strike()
        case .next: next()
        case .restart: openSettings()
        case nil: break
        }
    }
    func openSettings() {
        guard !isBusy else { return }
        discardNextQuestion()
        settingsReturnPhase = record == nil ? nil : phase; phase = .settings
    }
    func cancelSettings() -> Bool {
        guard let previous = settingsReturnPhase else { return false }
        phase = previous; settingsReturnPhase = nil; refreshNextQuestion(); return true
    }
    private func showFinal() {
        guard let shot = record?.latestShot else { return }
        if shot.isTrajectoryOnly {
            seatBalls(); scene.hideCueStick()
            return
        }
        for (node, name) in [(scene.cueBallNode, ShotInput.cueBallName), (targetNode, ShotInput.targetBallName)] {
            if let position = shot.finalPositions[name] { node?.position = position.value }
            node?.isHidden = shot.pocketedBalls.contains(name)
        }
        scene.hideCueStick()
        if let record, !record.finalPoses.isEmpty { scene.restoreBallPoses(decodePoses(record.finalPoses)) }
        // Rebuild the presentation-only pocket rails from the same capture facts.
        // A restored result must not lose the potted ball's visible return-rail resident.
        scene.railInventory.clear()
        if let recorder = shot.prediction().recorder, let railShot = scene.railInventory.beginShot(recorder: recorder) {
            for (node, name) in [(scene.cueBallNode, ShotInput.cueBallName), (targetNode, ShotInput.targetBallName)] {
                if let node, shot.pocketedBalls.contains(name) {
                    scene.railInventory.bind(node, alias: name, to: railShot)
                    scene.railInventory.beginTail(alias: name, source: node, shot: railShot)
                }
            }
            scene.railInventory.finishPlayback()
        }
    }
    private func encodePoses(_ poses: BallPoseSnapshot) -> [String: [Float]] {
        poses.mapValues { [$0.vector.x, $0.vector.y, $0.vector.z, $0.vector.w] }
    }
    private func decodePoses(_ poses: [String: [Float]]) -> BallPoseSnapshot {
        poses.compactMapValues { value in
            guard value.count == 4, value.allSatisfy(\.isFinite) else { return nil }
            return simd_quatf(vector: .init(value[0], value[1], value[2], value[3]))
        }
    }
    private func checkpointTime() {
        if let activeSince { record?.activeSeconds += max(0, Date().timeIntervalSince(activeSince)); self.activeSince = Date() }
    }
    @discardableResult private func save(blocksInteraction: Bool = true) -> Bool {
        // Rejected restoration is read-only until the user explicitly starts anew.
        guard !(phase == .settings && recoveryIssue != nil && settingsReturnPhase == nil) else { return false }
        draftSave?.cancel(); checkpointTime()
        record?.geometricReference = geometryReference.snapshot
        guard let record, let repository else { return false }
        if !repository.hasTrainingWriteAccess {
            let token = generation
            // Keep only the immutable checkpoint and repository alive after a
            // page closes. Queued navigation/actions must not retain its scene.
            writes.submit(using: repository, blocksInteraction: blocksInteraction,
                isCurrent: { [weak self] in self == nil || self?.generation == token }) { [weak self] in
                if let self { _ = self.save() }
                else {
                    do { try repository.save(record) }
                    catch { PracticeRecoveryDiagnostics.record(error, stage: "practice.finalCheckpoint") }
                }
            }
            return false
        }
        do { try repository.save(record); return true }
        catch {
            PracticeRecoveryDiagnostics.record(error, stage: "separation.save")
            message = "练习尚未保存，请重试。"; return false
        }
    }
    private func scheduleSave() {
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
    @discardableResult func switchTrainingView(to is3D: Bool) -> Bool {
        guard !isBusy, !isReplaying, !temporaryTopDownActive, !cameraTransitionBusy else { return false }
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
        geometryReference.endDrag()
        guard var next = record else { setCameraMode(is3D ? .perspective3D : .topDown2D); return true }
        if self.is3D { next.viewBookmark = scene.cameraRig?.trainingBookmark() }
        let questionID = next.current?.id
        let oldMode = next.presentation?.current ?? .init(is3D: self.is3D)
        next.presentation?.observe(oldMode, questionID: questionID)
        next.presentation?.current = .init(is3D: is3D)
        next.presentation?.observe(.init(is3D: is3D), questionID: questionID)
        next.updatedAt = Date()
        do { try repository?.save(next) } catch { PracticeRecoveryDiagnostics.record(error,stage:"separation.switchView"); message = "视角未能保存，请重试。"; return false }
        record = next
        setCameraMode(is3D ? .perspective3D : .topDown2D)

        return true
    }
    func trainingObservedTopDown() {
        let id = record?.current?.id
        record?.presentation?.observe(.twoD, questionID: id)
        _ = save()
    }
    private func invalidate(preservingCue: Bool = false) {
        questionCameraEntry.cancel()
        pendingShotCameraPlan = nil
        scene.cameraRig?.endP01RollingShot()
        if writes.isWaiting { writes.cancel() }
        else { writes.cancelCheckpoints() }
        demonstrationInput = nil
        notice = nil
        generation = UUID(); work?.cancel(); work = nil; scene.frameReceipt.cancel()
        // Finish rail cancellation before taking SceneKit's lock: rail callbacks
        // hold their own state lock while updating nodes.
        if let state = replayReturn { scene.railInventory.restore(state.3) }
        // SceneKit can evaluate actions on its render thread. Cancel and restore
        // under the same transaction lock, without implicit position animations.
        SCNTransaction.lock()
        defer { SCNTransaction.unlock() }
        SCNTransaction.begin(); SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        scene.cueBallNode?.removeAllActions(); targetNode?.removeAllActions()
        if preservingCue { scene.cueStick?.cancelAnimations() }
        else { scene.hideCueStick() }
        ShotAudioScheduler.shared.cancel(); restoreReplay()
    }
    func suspendTeachingActivity() {
        scene.cancelPocketSelectionFeedback()
        teachingActive = false; discardNextQuestion()
        referenceWork?.cancel(); referenceWork = nil
        if is3D, !isReplaying, !temporaryTopDownActive { record?.viewBookmark = scene.cameraRig?.trainingBookmark() }
        let wasPlaying = phase == .playing && !isReplaying
        invalidate()
        if wasPlaying { phase = .result; record?.showingResult = true; showFinal() }
        else if phase == .preparing {
            phase = record?.showingResult == true ? .result : .aiming
            if phase == .aiming { seatBalls(); drawActual(showsObjectRoute: false, presentation: .historical); record?.showingResult = false }
        }
        _ = save(); activeSince = nil
    }
    func resumeTeachingActivity() {
        teachingActive = true
        refreshNextQuestion()
        if phase != .summary { activeSince = Date() }
        limiter.refreshDay()
        guard builtScene else { return }
        scene.isPaused = false
        prepareReference()
        if phase == .aiming { redrawCue() }
    }
    func layoutEditingChanged(_ editing: Bool) {
        if editing { _ = save(); activeSince = nil }
        else { activeSince = Date() }
    }
    func ownerChanged() {
        questionCameraEntry.cancel()
        writes.cancel()
        recoveryIssue = nil; settingsReturnPhase = nil
        if let id = record?.current?.id { limiter.release(questionID: id) }
        discardNextQuestion()
        clearReference()
        invalidate(); draftSave?.cancel(); record = nil; pendingShot = nil; phase = .settings
        upgradeIntent = nil; shotPoses = nil; shotCamera = nil; solvedAim = nil
        targetNodes.forEach { $0.removeFromParentNode() }; targetNodes = []; clearActual()
        scene.hideAllVisualization()
        message = "账号已切换，请重新开始练习。"
    }
    func selectPocket(at index: Int) {}
    func selectTarget(key: String) {}
    func placeFromPalette(_ key: String) {}
    func palettePlacement(_ key: String, atWorld world: SCNVector3) -> SCNVector3? { nil }
    func removeFromTable(_ key: String) {}
    func dragBegan(node: SCNNode) { if node === geometryReference.handle { geometryReference.beginDrag() } }
    func dragMoved(node: SCNNode, worldPosition: SCNVector3) {
        if canAdjust, node === geometryReference.handle { geometryReference.drag(to: worldPosition) }
    }
    func dragEnded(node: SCNNode) { if node === geometryReference.handle { geometryReference.endDrag() } }
}
