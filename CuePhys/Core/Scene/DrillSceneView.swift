import SwiftUI
import SceneKit

/// 详情页用的 live「USDZ 球桌 2D 顶视」场景：与角度页同一套 `AngleTrainingScene`
/// （`TaiQiuZhuo.usdz` 台呢 + 抽取球节点 + plain 光照），切正交顶视相机，按 drill 摆球。
///
/// 首帧与列表缩略图共用 `DrillStaticPreview`（代表性球形 · 真球号 · 杆 · 线语言 v2 · ghost）。
/// 回放由 `TrajectoryPlayback` 按物理记录驱动全桌球；无可行预测时退回手画折线。
///
/// ⚠️ 仅用于单个全屏/横幅场景。列表缩略图请用离线烘焙 PNG（`BTBakedDrillTable`）。
@MainActor
final class DrillSceneController: ObservableObject {
    let scene = AngleTrainingScene()
    @Published private(set) var cameraMode: AngleTrainingScene.CameraMode = .topDown2D

    /// Sequence timing owns when to move; CameraRig owns framing and the connector.
    enum PlaybackPhase { case idle, arranging, observing, transitioning, aiming, moving, holding, finished }
    @Published private(set) var playbackPhase: PlaybackPhase = .idle
    var phaseLabel: String { phaseLabel(in: .simplified) }
    func phaseLabel(in language: CueLanguage) -> String {
        switch playbackPhase {
        case .idle: return language.text(.replayIdle)
        case .arranging: return language.text(.replayArranging)
        case .observing: return language.text(.replayObserving)
        case .transitioning: return language.text(.replayTransitioning)
        case .aiming: return language.text(.replayAiming)
        case .moving: return language.text(.replayMoving)
        case .holding: return language.text(.replayHolding)
        case .finished: return language.text(.replayFinished)
        }
    }
    private struct StoppedShot {
        let number: Int
        let key: CueLanguage.Key
        let originalReason: String
    }
    @Published private var stoppedShot: StoppedShot?
    var playbackMessage: String? { playbackMessage(in: .simplified) }

    func playbackMessage(in language: CueLanguage) -> String? {
        guard let stoppedShot else { return nil }
        // Preserve the original solver detail in Chinese. Never pass a raw diagnostic
        // through a translated sentence or infer a category by parsing its text.
        if language == .simplified {
            return "第 \(stoppedShot.number) 杆已停止：\(stoppedShot.originalReason)。可重新回放或切换球形。"
        }
        return language.countText(stoppedShot.key, stoppedShot.number)
    }
    private var shotView: SequenceSceneTransition.Address?
    private var completed = false

    func setCameraMode(_ mode: AngleTrainingScene.CameraMode) {
        guard mode != cameraMode else { return }
        if mode == .perspective3D, shotView == nil { prepareOpeningShotView() }
        cameraMode = mode
        scene.setCameraMode(mode, animated: false) { [weak self] in
            self?.enterShotView(animated: false) ?? false
        }
        if mode == .perspective3D, playbackPhase == .transitioning, isPlaying {
            _ = enterShotView(animated: true)
        }
    }

    /// 本杆「打点 + 力度」HUD 条数据（逐杆更新为当前杆参数）。
    struct ShotOverlayData {
        let spinX: Double      // +左塞 / −右塞
        let spinY: Double      // +高杆 / −低杆
        let velocity: Double   // 杆头速度 m/s
    }
    @Published var overlayData: ShotOverlayData?
    @Published var showOverlay = false

    /// 该 drill 的全部球形（≥2 时视图出切换控件）与当前展示的球形 token。
    @Published private(set) var availableFormations: [DrillTryoutFormation] = []
    @Published private(set) var currentToken: String?

    /// 相框/正交取景与 `DrillSceneView` 必须一致，否则世界→屏幕映射会偏。
    static let frameAspect = CameraRig.defaultTableOuterAspect

    private var didSetup = false
    private var didPlaceBoard = false
    private var drill: DrillContent?
    private var previewSource: DrillStaticPreview.Source?
    private var prediction: ShotPrediction?
    /// 整条示范序列（与静帧同一 formation）。为空 = 无多杆数据，退回单杆演示。
    private var steps: [SequenceStep] = []
    @Published private var stepIndex = 0
    var stepLabel: String { stepLabel(in: .simplified) }
    func stepLabel(in language: CueLanguage) -> String {
        guard !steps.isEmpty else { return "" }
        return language.progress(.shotProgress, index: stepIndex + 1, count: steps.count)
    }
    private var homePositions: [String: SCNVector3] = [:]
    private var surfaceY: Float = 0
    private var trajectoryNodes: [SCNNode] = []

    /// 演示播放状态机。
    ///
    /// F-SC-01 原为「回放不可打断」（按钮 disabled、不给 stop 图标以免假 affordance）；
    /// 序列演示可长达数十秒，现放开为**杆边界可暂停**：暂停请求不打断当前杆，
    /// 当前杆完整播完后停在该杆结果盘面，再点继续从下一杆接上。
    /// 因为暂停此刻是真行动，pause 图标不再是假 affordance。
    enum PlaybackState: Equatable {
        case idle
        /// 正在演示。
        case playing
        /// 已请求暂停，等当前杆播完（此期间仍在播，可再点取消）。
        case pausingAfterShot
        /// 停在某杆结果盘面，等待继续。
        case paused
    }
    @Published private(set) var playbackState: PlaybackState = .idle

    /// 演示进行中（含「等当前杆播完」）：用于拦截已排期的异步回调。
    var isPlaying: Bool {
        playbackState == .playing || playbackState == .pausingAfterShot
    }

    /// 开场三拍（与 `SequenceVideoExporter.Options.teachingVideo()` 同节奏）：
    /// 「读球形」只摆球 → 「亮方案」预告线 + 假想球 + 瞄准位杆 → 「执行」运杆出杆。
    private let observeHold: TimeInterval = 1.5
    private let setupHold: TimeInterval = 1.5
    /// 序列后续杆的亮方案定格：与试打页 `runSequenceStep` 的 0.4s 同量级，
    /// 不用首杆的 1.5s，否则多杆序列整体拖沓。
    private let followUpSetupHold: TimeInterval = 0.45
    /// 杆间停顿：与 `PositionPlayViewModel.sequenceInterShotPause` 同值。
    private let interShotPause = SequenceSceneTransition.resultHold

    func setup(drill: DrillContent) {
        guard !didSetup else { return }
        didSetup = true
        self.drill = drill

        scene.configureShotAwareCamera()
        scene.setupScene(recipe: .liveReference)
        scene.cameraRig?.isEmbeddedStrokePreview = true
        scene.cameraRig?.configurePlayerCameraControls(daily: true, policy: .p01Replayable, anchoredP01Transitions: true)
        scene.setCameraMode(cameraMode, animated: false)
        surfaceY = scene.surfaceY

        // 物理求解放后台；回主线程画与缩略图同契约的静帧。
        guard let source = DrillStaticPreview.resolveSource(for: drill) else { return }
        previewSource = source
        currentToken = source.token

        // 整条示范序列：必须取 `resolveSource` 选中的同一 formation（按 token 命中），
        // 否则静帧球形与回放序列会分属不同球形而对不上。
        availableFormations = DrillTryoutBoardStore.formations(for: drill.id)
        steps = availableFormations.first(where: { $0.token == source.token })?.steps ?? []

        preparePreviewBoard(source)
        solvePreviewShot(for: source)
    }

    /// 切换展示球形（v34 后续）：停掉进行中的演示，重摆新球形并重画静帧。
    /// 训练页与动作详情页的「球台示意」共用此入口。
    func switchFormation(token: String) {
        guard token != currentToken,
              let formation = availableFormations.first(where: { $0.token == token }),
              let shot = formation.firstShot
        else { return }

        scene.railInventory.clear()
        // 停演示：置 idle 让已排期的异步回调全部失效，清动画与装饰。
        ShotAudioScheduler.shared.cancel()
        playbackGeneration += 1
        cancelScheduledPlayback()
        scene.isPaused = false
        completed = false
        stoppedShot = nil
        playbackPhase = .idle
        shotView = nil
        playbackState = .idle
        showOverlay = false
        for (_, node) in scene.allBallNodes { node.removeAllActions() }
        scene.hideCueStick()
        clearTrajectory()

        let board = formation.steps.first?.before ?? formation.initial
        let source = DrillStaticPreview.Source(
            board: board, shot: shot, token: formation.token, kind: .boardSequence,
            recordedStep: formation.steps.first
        )
        previewSource = source
        currentToken = formation.token
        steps = formation.steps
        stepIndex = 0
        prediction = nil
        homePositions = [:]
        didPlaceBoard = false

        // 先按新盘面摆球（无线），解算完成后再补画完整静帧。
        preparePreviewBoard(source)
        solvePreviewShot(for: source)
    }

    /// Seating the saved formation does not depend on a physics result.
    /// It must also exist before play() can restore its opening board.
    private func preparePreviewBoard(_ source: DrillStaticPreview.Source) {
        placeStepBoard(source.board)
        homePositions = source.board.onTable.mapValues { point($0) }
        didPlaceBoard = true
        scene.discardSavedPerspectiveView()
        if cameraMode == .perspective3D {
            prepareOpeningShotView()
            _ = enterShotView(animated: false)
        }
    }

    private func prepareOpeningShotView() {
        guard let source = previewSource,
              let pred = prediction ?? Self.openingPrediction(for: source, step: steps.first, surfaceY: surfaceY),
              pred.feasible, let cue = scene.cueBallNode else { return }
        shotView = .init(cue: cue.position, aim: pred.aimDirection, shot: steps.first?.shot ?? source.shot)
    }

    @discardableResult
    private func enterShotView(animated: Bool) -> Bool {
        guard let shotView, scene.cameraRig != nil else { return false }
        // A positive request selects the shared surface speed clock (not a fixed duration).
        return SequenceSceneTransition.enterThirdPerson(in: scene, address: shotView, animated: animated)
    }

    private func freezeCamera() {
        guard cameraMode == .perspective3D, let rig = scene.cameraRig else { return }
        rig.restorePerspectiveState(rig.capturePerspectiveState())
    }

    nonisolated private static func openingPrediction(for source: DrillStaticPreview.Source,
                                                      step: SequenceStep?, surfaceY: Float) -> ShotPrediction? {
        if let step { return SequenceReplayResolver.solve(step: step, surfaceY: surfaceY) }
        return PositionPlayShotSolver.solve(before: source.board, shot: source.shot, surfaceY: surfaceY)
    }

    /// 后台解算静帧首杆；完成时若球形已被切走则丢弃结果（防在途结果串台）。
    private func solvePreviewShot(for source: DrillStaticPreview.Source) {
        let solveSurfaceY = surfaceY
        let openingStep = steps.first
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let pred = Self.openingPrediction(for: source, step: openingStep, surfaceY: solveSurfaceY)
            DispatchQueue.main.async {
                guard let self, self.previewSource?.token == source.token else { return }
                self.prediction = pred
                // A late preview result must not redraw decorations or reset cue
                // orientation during an already started or paused demonstration.
                if self.playbackState == .idle, !self.completed, self.playbackMessage == nil {
                    self.applyPreviewFrame()
                }
            }
        }
    }

    /// 应用与缩略图同契约的静帧（球 + 线 + ghost + 杆）。
    private func applyPreviewFrame() {
        guard let source = previewSource else { return }
        clearTrajectory()
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()
        scene.hideCueStick()

        var options = DrillStaticPreview.Options.detail
        options.adjustsTopDownCamera = cameraMode != .perspective3D
        let applied = DrillStaticPreview.apply(
            source: source, to: scene, options: options,
            prediction: prediction, placeBalls: !didPlaceBoard
        )
        didPlaceBoard = true
        trajectoryNodes = applied.trajectoryNodes
        if let pred = applied.prediction, pred.feasible {
            prediction = pred
        }

        if homePositions.isEmpty {
            for (key, pt) in source.board.onTable {
                let p = AngleSceneCalculator.normalizedToScene(
                    point: CGPoint(x: pt.x, y: pt.y), surfaceY: surfaceY
                )
                homePositions[key] = p
            }
        }

        // 静帧只备好数据不显示：HUD 仅在播放期间可见（点播放前后都隐藏）。
        overlayData = ShotOverlayData(
            spinX: applied.spinX, spinY: applied.spinY, velocity: applied.velocity
        )
    }

    /// 播放按钮单一入口：空闲开播 / 播放中请求暂停 / 暂停中继续 / 撤销暂停请求。
    func togglePlayback() {
        switch playbackState {
        case .idle:
            play()
        case .playing:
            if playbackPhase == .arranging || playbackPhase == .transitioning || playbackPhase == .holding {
                pauseAtCurrentPhase()
            } else {
                playbackState = .pausingAfterShot
            }
        case .pausingAfterShot:
            playbackState = .playing
        case .paused:
            resume()
        }
    }

    /// 从暂停处继续：接着下一杆演示（当前杆已在暂停时播完）。
    private var playbackGeneration = 0
    private var scheduleRevision = 0
    private var pendingWork: (() -> Void)?
    private var pendingDeadline: TimeInterval = 0
    private var remainingDelay: TimeInterval = 0

    /// Backgrounding freezes the actual scene, including ball orientations and cue actions.
    func suspendPlayback() {
        guard isPlaying else { return }
        scene.isPaused = true
        ShotAudioScheduler.shared.cancel()
        pauseAtCurrentPhase()
    }

    private func pauseAtCurrentPhase() {
        if playbackPhase == .arranging { scene.isPaused = true }
        remainingDelay = max(0, pendingDeadline - ProcessInfo.processInfo.systemUptime)
        scheduleRevision += 1
        freezeCamera()
        playbackState = .paused
    }

    private func cancelScheduledPlayback() {
        SequenceSceneTransition.cancelArrangement(in: scene)
        scheduleRevision += 1
        pendingWork = nil
        remainingDelay = 0
    }

    private func schedulePlayback(after delay: TimeInterval, _ work: @escaping () -> Void) {
        let generation = playbackGeneration
        scheduleRevision += 1
        let revision = scheduleRevision
        pendingWork = work
        pendingDeadline = ProcessInfo.processInfo.systemUptime + delay
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.playbackGeneration == generation,
                  self.scheduleRevision == revision, self.isPlaying else { return }
            self.pendingWork = nil
            work()
        }
    }

    /// SceneKit may already have queued a contact/completion when the app backgrounds.
    private func performWhenResumed(_ work: @escaping () -> Void) {
        if playbackState == .paused {
            pendingWork = work
            remainingDelay = 0
        } else if isPlaying {
            work()
        }
    }

    private func resume() {
        guard playbackState == .paused else { return }
        scene.isPaused = false
        playbackState = .playing
        showOverlay = overlayData != nil
        if cameraMode == .perspective3D, playbackPhase == .transitioning || scene.cameraRig?.observesCloth == true {
            _ = enterShotView(animated: true)
        }
        if let work = pendingWork { schedulePlayback(after: remainingDelay, work) }
    }

    /// 播放整条示范序列：开场「读球形」一拍后逐杆演示，杆间停顿衔接，全部走完才收尾。
    /// HUD 条自点播放起常显（逐杆更新为当前杆参数），整条序列播完才隐藏。
    func play() {
        guard !isPlaying, scene.cueBallNode != nil else { return }
        playbackGeneration += 1
        cancelScheduledPlayback()
        scene.isPaused = false
        completed = false
        stoppedShot = nil
        if cameraMode == .perspective3D, scene.cameraRig?.observesCloth == true {
            _ = enterShotView(animated: true)
        }
        playbackState = .playing
        stepIndex = 0
        restoreHomePositions(clearActions: true)

        // 第 1 拍·读球形：撤掉预告线 / 假想球 / 球杆，只留球形供观察。
        hidePlanDecorations()
        scene.hideCueStick()

        // HUD 随播放开始出现，并预置首杆参数。
        updateOverlay(shot: steps.first?.shot ?? previewSource?.shot)
        showOverlay = overlayData != nil

        runStep(0)
    }

    /// Authored resets are a separate board-change phase before the camera connector.
    private func runStep(_ i: Int) {
        guard isPlaying else { return }
        // 无多杆数据（shotIntent / animation 类）退回单杆演示。
        guard !steps.isEmpty else {
            playbackPhase = .observing
            schedulePlayback(after: observeHold) { [weak self] in self?.startSingleShot() }
            return
        }
        guard i < steps.count else { finishPlayback(); return }

        stepIndex = i
        if i > 0, Self.requiresBoardChange(after: steps[i - 1].after, before: steps[i].before) {
            changeBoard(to: steps[i].before) { [weak self] in self?.solveStep(i) }
        } else {
            solveStep(i)
        }
    }

    /// Compare authored intent, never live physics drift. Normalized XY has a uniform metre scale.
    static func requiresBoardChange(after: BoardSnapshot, before: BoardSnapshot) -> Bool {
        SequenceSceneTransition.requiresBoardChange(after: after, before: before)
    }

    private func changeBoard(to board: BoardSnapshot, completion: @escaping () -> Void) {
        playbackPhase = .arranging
        hidePlanDecorations()
        scene.hideCueStick()
        freezeCamera()
        let generation = playbackGeneration
        SequenceSceneTransition.arrange(board, in: scene) { [weak self] in
            guard let self, self.playbackGeneration == generation else { return }
            self.performWhenResumed { [weak self] in
                guard let self else { return }
                SequenceSceneTransition.finishArrangement(board, in: self.scene)
                completion()
            }
        }
    }

    private func solveStep(_ i: Int) {
        guard isPlaying, steps.indices.contains(i) else { return }
        var step = steps[i]
        step.before = currentBoard()
        updateOverlay(shot: step.shot)
        guard step.before.onTable[PositionPlayBall.cueKey] != nil else {
            stopUnavailableShot(.replayStoppedCue, reason: "母球已离台")
            return
        }
        guard step.shot.isFree || step.before.onTable[step.shot.targetKey] != nil else {
            stopUnavailableShot(.replayStoppedObject, reason: "目标球已离台")
            return
        }

        let solved = SequenceReplayResolver.solve(step: steps[i], before: step.before, surfaceY: surfaceY)
        guard let pred = solved, pred.feasible, pred.hasFinalTableState,
              let recorder = pred.recorder, pred.duration > 0.05,
              let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden
        else {
            let reason = solved?.infeasibleReason ?? ""
            stopUnavailableShot(.replayStoppedBoard, reason: reason.isEmpty ? "当前球位无法接续" : reason)
            return
        }

        shotView = .init(cue: cueNode.position, aim: pred.aimDirection, shot: step.shot)
        scene.discardSavedPerspectiveView()
        hidePlanDecorations()
        scene.hideCueStick()
        playbackPhase = .transitioning
        if cameraMode == .perspective3D { _ = enterShotView(animated: true) }
        waitForShotView { [weak self] in
            guard let self else { return }
            self.playbackPhase = .observing
            self.schedulePlayback(after: i == 0 ? self.observeHold : 0) { [weak self] in
                self?.prepareShot(step: step, prediction: pred, recorder: recorder, index: i)
            }
        }
    }

    /// Also used by continuity tests: only visible, on-table nodes feed the next solve.
    func currentBoard() -> BoardSnapshot {
        BoardSnapshot(onTable: scene.allBallNodes.reduce(into: [:]) { board, entry in
            let (key, node) = entry
            guard !node.isHidden, node.parent != nil else { return }
            let p = AngleSceneCalculator.sceneToNormalized(position: node.position)
            board[key] = CanvasPoint(x: Double(p.x), y: Double(p.y))
        })
    }

    private func waitForShotView(_ completion: @escaping () -> Void) {
        guard isPlaying else { return }
        if cameraMode == .perspective3D, scene.cameraRig?.isTransitioning == true {
            schedulePlayback(after: 1.0 / 60) { [weak self] in self?.waitForShotView(completion) }
        } else {
            completion()
        }
    }

    private func stopUnavailableShot(_ key: CueLanguage.Key, reason: String) {
        playbackGeneration += 1
        cancelScheduledPlayback()
        freezeCamera()
        playbackPhase = .finished
        playbackState = .idle
        stoppedShot = StoppedShot(number: stepIndex + 1, key: key, originalReason: reason)
        showOverlay = false
        hidePlanDecorations()
        scene.hideCueStick()
    }

    private func prepareShot(step: SequenceStep, prediction pred: ShotPrediction,
                             recorder: TrajectoryRecorder, index i: Int) {
        guard isPlaying, let cueNode = scene.cueBallNode else { return }
        playbackPhase = .aiming
        let aim = pred.aimDirection

        drawPlan(prediction: pred, shot: step.shot)
        let strikePos = CueStroke.strikePosition(
            cue: cueNode.position, aim: aim, spinX: step.shot.spinX, spinY: step.shot.spinY
        )
        // 瞄准位摆杆走 `updateCueStick`（与试打页一致），不用静帧的 `showCueAtRest`：
        // 两者杆位/仰角算法不同，混用会在「定格 → 运杆第一帧」处跳一下。
        scene.updateCueStick(cueBallPosition: strikePos, aimDirection: aim)

        let hold = (i == 0) ? setupHold : followUpSetupHold
        let clearancePlayback = TrajectoryPlayback(
            recorder: recorder, surfaceY: surfaceY + AngleSceneCalculator.ballRadius
        )
        let generation = playbackGeneration
        schedulePlayback(after: hold) { [weak self] in
            guard let self, self.isPlaying else { return }
            self.scene.runCueStroke(
                strikePosition: strikePos, aim: aim, velocity: Float(step.shot.velocity),
                clearanceProbe: { clearancePlayback.allBallCentersByName(at: Float($0)) }
            ) { [weak self] in
                guard let self, self.playbackGeneration == generation else { return }
                self.performWhenResumed { [weak self] in
                    self?.playStep(step: step, prediction: pred, recorder: recorder, index: i)
                }
            }
        }
    }

    /// 触球瞬间：清预告线，按真实轨迹回放全桌球；球停后落静止位并衔接下一杆。
    /// 收杆不在此处——跟杆与淡出由 `runCueStroke` 接管（与试打页同）。
    private func playStep(step: SequenceStep, prediction pred: ShotPrediction,
                          recorder: TrajectoryRecorder, index i: Int) {
        guard isPlaying else { return }
        playbackPhase = .moving
        clearTrajectory()
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()

        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        let playback = scene.shotPlayback(recorder: recorder, surfaceY: yLevel, prediction: pred)
        // G15：播到引擎自然静止，球停前无最后一跳/瞬移。
        let settle = playback.duration

        var completionDuration: TimeInterval = 0
        var cueAction: SCNAction?
        for (key, node) in scene.allBallNodes where !node.isHidden {
            let name = PositionPlayShotSolver.predName(boardKey: key, shot: step.shot)
            // 逐杆演示：进袋球只淡出、保留节点，否则下一杆无法重新挂回父节点。
            let action = playback.action(for: node, ballName: name, speed: 1.0,
                                         removeOnPocket: false, maxSimTime: settle)
            completionDuration = max(completionDuration, action?.duration ?? 0)
            if PositionPlayBall.isCue(key) {
                cueAction = action
            } else if let action {
                node.runAction(action)
            }
        }

        let hasLegacyCapture = pred.pocketedBalls.contains {
            playback.collectionOpacity(ballName: $0, time: 0) == nil
        }
        if hasLegacyCapture { completionDuration += TrajectoryPlayback.pocketSettleDuration + 0.1 }
        guard let cueAction, let cueNode = scene.allBallNodes[PositionPlayBall.cueKey] else {
            applyStepRest(step: step, prediction: pred)
            scheduleNextStep(after: i)
            return
        }
        let generation = playbackGeneration
        let finishPlayback: @MainActor @Sendable () -> Void = { [weak self] in
            guard let self, self.playbackGeneration == generation else { return }
            self.performWhenResumed { [weak self] in
                guard let self else { return }
                self.applyStepRest(step: step, prediction: pred)
                self.scheduleNextStep(after: i)
            }
        }
        cueNode.runAction(.group([cueAction, .wait(duration: completionDuration)])) {
            Task { @MainActor in finishPlayback() }
        }
        ShotAudioScheduler.shared.play(prediction: pred)
    }

    /// Playback has already written the final poses; never overwrite surviving balls here.
    private func applyStepRest(step: SequenceStep, prediction pred: ShotPrediction) {
        scene.railInventory.finishPlayback()
        ShotAudioScheduler.shared.cancel()
        let potted = Set(pred.pocketedBalls.map { boardKey(forPredName: $0, shot: step.shot) })
        for (key, node) in scene.allBallNodes {
            guard step.before.onTable[key] != nil else { continue }
            if node.parent == nil { scene.rootNode.addChildNode(node) }
            node.removeAllActions()
            node.opacity = 1
            if potted.contains(key) {
                node.isHidden = true
            } else {
                node.isHidden = false
            }
        }
        scene.hideCueStick()
        clearTrajectory()
    }

    /// 杆边界：这里是唯一的暂停生效点——当前杆已完整播完并落到静止位。
    private func scheduleNextStep(after i: Int) {
        guard isPlaying else { return }
        let next = i + 1
        guard next < steps.count else { finishPlayback(); return }
        playbackPhase = .holding
        schedulePlayback(after: interShotPause) { [weak self] in
            self?.runStep(next)
        }
        if playbackState == .pausingAfterShot {
            // 停在本杆结果盘面；HUD 保留（整条序列尚未播完）。
            pauseAtCurrentPhase()
        }
    }

    /// Keep the final board and camera until the user explicitly replays.
    private func finishPlayback() {
        playbackGeneration += 1
        cancelScheduledPlayback()
        completed = true
        playbackPhase = .finished
        playbackState = .idle
        showOverlay = false
        scene.hideCueStick()
        ShotAudioScheduler.shared.cancel()
    }

    /// 无序列数据时的单杆演示：沿用静帧的代表性一杆。
    private func startSingleShot() {
        guard let source = previewSource,
              let pred = prediction, pred.feasible,
              let recorder = pred.recorder, pred.duration > 0.05,
              let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden,
              let aim = DrillStaticPreview.aimDirection(path: pred.cuePath, from: cueNode.position)
        else {
            hidePlanDecorations()
            playAnimationFallback()
            return
        }

        drawPlan(prediction: pred, shot: source.shot)
        let strikePos = CueStroke.strikePosition(
            cue: cueNode.position, aim: aim, spinX: source.shot.spinX, spinY: source.shot.spinY
        )
        scene.updateCueStick(cueBallPosition: strikePos, aimDirection: aim)

        let clearancePlayback = TrajectoryPlayback(
            recorder: recorder, surfaceY: surfaceY + AngleSceneCalculator.ballRadius
        )
        schedulePlayback(after: setupHold) { [weak self] in
            guard let self, self.isPlaying else { return }
            self.scene.runCueStroke(
                strikePosition: strikePos, aim: aim, velocity: Float(source.shot.velocity),
                clearanceProbe: { clearancePlayback.allBallCentersByName(at: Float($0)) }
            ) { [weak self] in
                self?.launchSingleShot(source: source, prediction: pred, recorder: recorder)
            }
        }
    }

    private func launchSingleShot(source: DrillStaticPreview.Source,
                                  prediction pred: ShotPrediction,
                                  recorder: TrajectoryRecorder) {
        guard isPlaying else { return }
        hidePlanDecorations()

        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        let playback = scene.shotPlayback(recorder: recorder, surfaceY: yLevel, prediction: pred)
        for (key, node) in scene.allBallNodes where !node.isHidden {
            let name = PositionPlayShotSolver.predName(boardKey: key, shot: source.shot)
            guard let action = playback.action(
                for: node, ballName: name, speed: 1.0, removeOnPocket: false
            ) else { continue }
            node.runAction(action)
        }
        ShotAudioScheduler.shared.play(prediction: pred)

        let ballTail: TimeInterval = pred.pocketedBalls.isEmpty
            ? 0 : TrajectoryPlayback.pocketSettleDuration + 0.1
        schedulePlayback(after: TimeInterval(playback.duration) + ballTail) { [weak self] in
            self?.finishPlayback()
        }
    }

    /// 亮方案：预告线 + 假想球（与试打页 `drawTrajectory` 同 `.positionPlay` 口径）。
    private func drawPlan(prediction pred: ShotPrediction, shot: PlannedShot) {
        clearTrajectory()
        TrajectoryRenderer.draw(
            prediction: pred,
            options: .illustration,
            context: TrajectoryRenderer.Context(
                prediction: pred,
                targetKey: shot.targetKey,
                pocket: shot.isFree ? nil : shot.pocket,
                surfaceY: surfaceY,
                showGhost: !shot.isFree
            ),
            scene: scene,
            into: &trajectoryNodes,
            detailOverride: DrillStaticPreview.Options.detail.trajectoryDetail
        )
    }

    /// Explicit formation selection seats its opening board. Shot boundaries never call this.
    private func placeStepBoard(_ board: BoardSnapshot) {
        for (key, node) in scene.allBallNodes {
            node.removeAllActions()
            if board.onTable[key] == nil {
                node.isHidden = true
                continue
            }
            if node.parent == nil { scene.rootNode.addChildNode(node) }
            node.opacity = 1
            node.isHidden = false
        }
        DrillStaticPreview.placeBoard(
            board, on: scene, ballScale: DrillStaticPreview.Options.detail.ballScale
        )
        scene.setCueBallHomeOrientation(BallSpinIntegrator.identityOrientation, apply: true)
    }

    /// `PositionPlayShotSolver.predName` 的逆映射（引擎球名 → 盘面键）。
    private func boardKey(forPredName name: String, shot: PlannedShot) -> String {
        if name == ShotInput.cueBallName { return PositionPlayBall.cueKey }
        if !shot.isFree, name == ShotInput.targetBallName { return shot.targetKey }
        return name
    }

    private func updateOverlay(shot: PlannedShot?) {
        guard let shot else { return }
        overlayData = ShotOverlayData(
            spinX: shot.spinX, spinY: shot.spinY, velocity: shot.velocity
        )
    }

    /// 收起预告线 / 假想球 / 接触点。球杆与 HUD 不在此列。
    private func hidePlanDecorations() {
        clearTrajectory()
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()
    }

    private func clearTrajectory() {
        scene.clearResultNodes(nodes: &trajectoryNodes)
    }

    // MARK: - Animation fallback playback

    private func playAnimationFallback() {
        guard let animation = drill?.animation,
              let cue = scene.cueBallNode,
              let cueHome = homePositions[PositionPlayBall.cueKey]
        else {
            resetBalls()
            return
        }
        let targetKey = previewSource?.shot.targetKey
            ?? homePositions.keys.first(where: { !PositionPlayBall.isCue($0) })
            ?? DrillBoardBuilder.targetKey
        let target = scene.allBallNodes[targetKey]
        let targetHome = homePositions[targetKey] ?? cueHome
        let total: TimeInterval = 1.4
        let cuePts = scenePoints(start: animation.cueBall.start, path: animation.cueBall.path, y: cueHome.y)
        let tgtPts = scenePoints(start: animation.targetBall.start, path: animation.targetBall.path, y: targetHome.y)
        if let cueAction = moveAction(points: cuePts, duration: total * 0.9, initialDelay: 0) {
            let generation = playbackGeneration
            cue.runAction(cueAction) { [weak self] in Task { @MainActor in
                guard let self, self.playbackGeneration == generation else { return }
                self.resetBalls()
            } }
        }
        if let target, let tgtAction = moveAction(points: tgtPts, duration: total * 0.5, initialDelay: total * 0.38) {
            target.runAction(tgtAction)
        }
    }

    /// 回到静帧（与缩略图同契约）：HUD 仅在播放期间可见，故一并隐藏。
    private func resetBalls() {
        ShotAudioScheduler.shared.cancel()
        restoreHomePositions(clearActions: true)
        playbackGeneration += 1
        playbackState = .idle
        showOverlay = false
        applyPreviewFrame()
    }

    private func restoreHomePositions(clearActions: Bool) {
        scene.railInventory.clear()
        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        for (key, home) in homePositions {
            guard let node = scene.allBallNodes[key] else { continue }
            if node.parent == nil { scene.rootNode.addChildNode(node) }
            if clearActions { node.removeAllActions() }
            node.opacity = 1
            node.isHidden = false
            scene.restoreNodePose(node)
            node.position = SCNVector3(home.x, yLevel, home.z)
            if PositionPlayBall.isCue(key) {
                scene.setCueBallHomeOrientation(
                    BallSpinIntegrator.identityOrientation, apply: true
                )
            }
        }
    }

    // MARK: - Geometry helpers

    private func point(_ p: CanvasPoint) -> SCNVector3 {
        AngleSceneCalculator.normalizedToScene(point: CGPoint(x: p.x, y: p.y), surfaceY: surfaceY)
    }

    private func lifted(_ v: SCNVector3, y: Float) -> SCNVector3 {
        SCNVector3(v.x, y, v.z)
    }

    private func scenePoints(start: CanvasPoint, path: [PathPoint], y: Float) -> [SCNVector3] {
        func at(_ c: CanvasPoint) -> SCNVector3 { lifted(point(c), y: y) }
        var pts: [SCNVector3] = [at(start)]
        var prev = start
        for p in path {
            if p.isCurve, let c1 = p.cp1, let c2 = p.cp2 {
                for s in 1...14 {
                    let t = Double(s) / 14
                    pts.append(at(cubicBezier(prev, c1, c2, p.endPoint, t)))
                }
            } else {
                pts.append(at(p.endPoint))
            }
            prev = p.endPoint
        }
        return pts
    }

    private func moveAction(points: [SCNVector3], duration: TimeInterval, initialDelay: TimeInterval) -> SCNAction? {
        guard points.count >= 2 else { return nil }
        var lengths: [Double] = []
        var total = 0.0
        for i in 1..<points.count {
            let d = distance(points[i - 1], points[i])
            lengths.append(d); total += d
        }
        guard total > 0.0001 else { return nil }

        var seq: [SCNAction] = []
        if initialDelay > 0 { seq.append(.wait(duration: initialDelay)) }
        for i in 1..<points.count {
            let segDur = duration * (lengths[i - 1] / total)
            let m = SCNAction.move(to: points[i], duration: segDur)
            m.timingMode = .linear
            seq.append(m)
        }
        return .sequence(seq)
    }

    private func distance(_ a: SCNVector3, _ b: SCNVector3) -> Double {
        let dx = Double(a.x - b.x), dz = Double(a.z - b.z)
        return (dx * dx + dz * dz).squareRoot()
    }

    private func cubicBezier(_ p0: CanvasPoint, _ p1: CanvasPoint,
                             _ p2: CanvasPoint, _ p3: CanvasPoint, _ t: Double) -> CanvasPoint {
        let mt = 1 - t
        let a = mt * mt * mt, b = 3 * mt * mt * t, c = 3 * mt * t * t, d = t * t * t
        return CanvasPoint(x: a * p0.x + b * p1.x + c * p2.x + d * p3.x,
                           y: a * p0.y + b * p1.y + c * p2.y + d * p3.y)
    }
}

extension CueLanguage {
    func replayFrameReadout(_ sample: String) -> (text: String, label: String) {
        #if DEBUG
        let language = presentationLanguage(requiring: sample == "FPS · 静止"
            ? [.replayRate, .sceneIdleFPS] : [.replayRate])
        #else
        let language = self
        #endif
        let value = language.sceneFrameText(sample)
        return (value, language.libraryTitle(.replayRate, value))
    }
}

/// 详情页 live USDZ 2D 顶视球桌（2:1）+ 回放按钮 + 播放期 HUD。
/// 「上手试打」入口在详情底栏（DR-057），台面不再叠主色胶囊以免与内容争抢。
struct DrillSceneView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.scenePhase) private var scenePhase
    let drill: DrillContent
    let preferencePage: TablePreferencePage
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    private func applyPagePreferences() {
        guard !controller.isPlaying else { return }
        let next = tablePreferences.snapshot(for: preferencePage)
        let previous = controller.scene.tablePreferences
        controller.scene.tablePreferencePage = preferencePage
        controller.scene.tablePreferences = next
        if previous?.enabled(.view3D) != next.enabled(.view3D) {
            controller.setCameraMode(next.enabled(.view3D) ? .perspective3D : .topDown2D)
        }
        controller.scene.setTableGridVisible(next.enabled(.grid))
    }
    @StateObject private var controller = DrillSceneController()
    @StateObject private var fpsReadout = TableFPSReadoutState()
    @State private var didAppear = false
    @State private var playbackControlsVisible = true
    @State private var controlHideTask: Task<Void, Never>?

    /// 取景余量处的兜底背景：与 `btTableFelt` 同源（F-SC-06），避免 letterbox 硬编码绿。
    private static let feltBackground = UIColor(Color.btTableFelt)

    /// HUD 条等比系数（设计基准 80pt 条高）：0.62 ⇒ 条高 ≈50pt、读数 12.4pt，
    /// 在详情横幅宽度下仍可读；力度条自适应剩余宽度。
    private static let hudScale: CGFloat = 0.62

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.sm) {
                Button {
                    let next: AngleTrainingScene.CameraMode = controller.cameraMode == .perspective3D ? .topDown2D : .perspective3D
                    tablePreferences.apply(.view3D, value: next == .perspective3D ? 1 : 0, to: preferencePage)
                    // An explicit switch applies during playback; passive preference
                    // refresh still waits so it cannot interrupt the current shot.
                    controller.setCameraMode(next)
                    revealPlaybackControls()
                } label: {
                    HStack(spacing: 0) {
                        cameraModeLabel("2D", selected: controller.cameraMode == .topDown2D)
                        Text("/")
                            .foregroundStyle(Color.btTextSecondary)
                        cameraModeLabel("3D", selected: controller.cameraMode == .perspective3D)
                    }
                    .font(.btSubheadlineSemibold)
                    .padding(.horizontal, 4)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(language.text(controller.cameraMode == .perspective3D ? .replay2D : .replay3D))
                .accessibilityValue(controller.cameraMode == .perspective3D ? "3D" : "2D")
                .accessibilityIdentifier("drillScene.cameraMode")
                Spacer(minLength: 0)
                Text(controller.stepLabel(in: language))
                    .font(.btFootnote)
                    .foregroundStyle(Color.btTextSecondary)
                    .accessibilityValue(controller.phaseLabel(in: language))
                    .accessibilityIdentifier("drillScene.step")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Spacing.sm)
            .background(Color.btBGSecondary)
            ZStack(alignment: .bottomLeading) {
                AngleSceneView(
                    scene: controller.scene,
                    cameraMode: Binding(get: { controller.cameraMode }, set: { controller.setCameraMode($0) }),
                    interactionMode: controller.cameraMode == .perspective3D ? .cameraControl : .none,
                    autoFitsLandscapeTable: true,
                    backgroundColor: controller.cameraMode == .perspective3D ? .black : Self.feltBackground,
                    onTableTapped: controller.isPlaying ? { _ in revealPlaybackControls() } : nil,
                    contentIsAnimating: controller.isPlaying,
                    fpsReadoutState: fpsReadout,
                    onClothObservation: controller.isPlaying ? nil : { revealPlaybackControls() }
                )
                // 相框比例取 USDZ 外框实测兜底；相机再按运行时实测外框与容器双轴自适应，
                // 保证六袋四库完整可见且保留抗锯齿安全余量。
                .aspectRatio(CGFloat(DrillSceneController.frameAspect), contentMode: .fit)
                .accessibilityIdentifier("drillScene.renderViewport")
                .overlay(alignment: .topTrailing) {
                    if controller.cameraMode == .perspective3D {
                        let rate = language.replayFrameReadout(fpsReadout.text)
                        Text(rate.text)
                            .font(.btCaption2)
                            .monospacedDigit()
                            .fixedSize()
                            .foregroundStyle(Color.btTextSecondary)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, Spacing.xs)
                            .background(Color.btBGSecondary.opacity(0.85), in: Capsule())
                            .environment(\.colorScheme, .dark)
                            .padding(Spacing.sm)
                            .allowsHitTesting(false)
                            .accessibilityLabel(rate.label)
                            .accessibilityIdentifier("table.renderFPS")
                    }
                }

                // 球桌控制面：播放中控件隐藏后，轻点这里只唤出控件，不直接暂停。
                // 独立 AX 元素也供 UI 测试量取台面 frame；不能把 identifier 挂在 ZStack 上，
                // 否则 SwiftUI 会合并子树并吞掉播放按钮的辅助功能语义。
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        revealPlaybackControls()
                    }
                    .accessibilityElement()
                    .accessibilityLabel(language.text(.replayTable))
                    .accessibilityHint(
                        language.text(playbackControlsVisible ? .replayControls : .replayShow)
                    )
                    .accessibilityIdentifier("drillSceneTableViewport")
                    .allowsHitTesting(controller.cameraMode != .perspective3D)

                if playbackControlsVisible {
                    Button {
                        controller.togglePlayback()
                        updateControlVisibility(for: controller.playbackState)
                    } label: {
                        // 次级幽灵钮：主行动留在详情底栏「上手试打」。
                        // 播放中给真 pause（杆边界可暂停，非假 affordance）；已请求暂停时降透明
                        // 表示「等本杆播完」，仍可点以撤销。
                        Image(systemName: playIcon)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 28, height: 28)
                            .background(Color.btTablePocket.opacity(0.55))
                            .clipShape(Circle())
                            .opacity(controller.playbackState == .pausingAfterShot ? 0.45 : 1)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .buttonStyle(BTPressableStyle.capsule)
                    .padding(.leading, Spacing.md)
                    .padding(.bottom, Spacing.md)
                    .accessibilityLabel(playLabel)
                    .accessibilityIdentifier("drillPlayButton")
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    .zIndex(1)
                }

                // 多球形切换（v34 后续）：右下角短标签胶囊，训练页/详情页共用。
                if playbackControlsVisible, controller.availableFormations.count > 1 {
                    formationSwitcher
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        .zIndex(1)
                }
            }

            // 播放时动态插入球桌下方，不遮挡台面；空闲态不永久占位。
            if controller.showOverlay, controller.overlayData != nil {
                hudBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if let message = controller.playbackMessage(in: language) {
                Text(message)
                    .font(.btFootnote)
                    .foregroundStyle(Color.btTextSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Spacing.sm)
                    .background(Color.btBGSecondary)
                    .accessibilityIdentifier("drillScene.playbackMessage")
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
        .animation(BTMotion.easeInOutFast, value: controller.showOverlay)
        .animation(BTMotion.easeInOutFast, value: playbackControlsVisible)
        .onChange(of: controller.playbackState) { _, state in
            updateControlVisibility(for: state)
            applyPagePreferences()
        }
        .onChange(of: tablePreferences.revision) { _, _ in applyPagePreferences() }
        .onAppear {
            guard !didAppear else { applyPagePreferences(); return }
            didAppear = true
            applyPagePreferences()
            controller.setup(drill: drill)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { controller.suspendPlayback() }
        }
        .onDisappear {
            controller.suspendPlayback()
            controlHideTask?.cancel()
        }
    }

    private func cameraModeLabel(_ title: String, selected: Bool) -> some View {
        Text(title)
            .foregroundStyle(selected ? Color.btPrimary : Color.btTextSecondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 5)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.btPrimary.opacity(0.12))
                }
            }
    }

    private func revealPlaybackControls() {
        playbackControlsVisible = true
        if controller.playbackState == .playing {
            scheduleControlAutoHide()
        }
    }

    private func updateControlVisibility(for state: DrillSceneController.PlaybackState) {
        controlHideTask?.cancel()
        switch state {
        case .playing:
            playbackControlsVisible = true
            scheduleControlAutoHide()
        case .idle, .pausingAfterShot, .paused:
            playbackControlsVisible = true
        }
    }

    private func scheduleControlAutoHide() {
        controlHideTask?.cancel()
        guard controller.playbackState == .playing else { return }
        controlHideTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 2_000_000_000)
            } catch {
                return
            }
            guard controller.playbackState == .playing else { return }
            playbackControlsVisible = false
        }
    }

    private var playIcon: String {
        switch controller.playbackState {
        case .idle, .paused: return "play.fill"
        case .playing, .pausingAfterShot: return "pause.fill"
        }
    }

    private var playLabel: String {
        switch controller.playbackState {
        case .idle: return language.text(.replay)
        case .playing: return language.text(.pause)
        case .pausingAfterShot: return language.text(.replayPauseAfter)
        case .paused: return language.text(.resume)
        }
    }

    /// 球形切换胶囊组：选中项主色底、其余深底白字，样式与播放钮同一深色蒙层语言。
    private var formationSwitcher: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(Array(controller.availableFormations.enumerated()), id: \.element.id) { index, formation in
                let name = language.countText(.planDetailLayout, index + 1)
                let selected = formation.token == controller.currentToken
                Button {
                    controller.switchFormation(token: formation.token)
                } label: {
                    // 序号制展示名（「球形N」），不透出内容生产期的任意原始名。
                    Text(name)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(selected ? Color.white : Color.white.opacity(0.85))
                        .padding(.horizontal, Spacing.sm)
                        .frame(height: 24)
                        .background(
                            selected ? Color.btPrimary.opacity(0.9) : Color.btTablePocket.opacity(0.55)
                        )
                        .clipShape(Capsule())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(BTPressableStyle.capsule)
                .accessibilityLabel(language.libraryTitle(selected ? .libraryCurrentLayout : .librarySwitchLayout, name))
                .accessibilityIdentifier("formationSwitchChip_\(formation.token)")
            }
        }
        .padding(.trailing, Spacing.md)
        .padding(.bottom, Spacing.md)
    }

    @ViewBuilder
    private var hudBar: some View {
        if let data = controller.overlayData {
            BTShotHUDBar(
                spinX: data.spinX, spinY: data.spinY, velocity: data.velocity,
                k: Self.hudScale, powerBarWidth: nil, fixedWidth: false, language: language
            )
            .frame(maxWidth: .infinity)
            .background(Color.btTablePocket.opacity(0.86))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("drillShotHUDBar")
        }
    }
}
