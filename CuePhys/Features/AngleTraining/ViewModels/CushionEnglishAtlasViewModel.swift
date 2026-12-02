import Foundation
import SceneKit
import SwiftUI

/// 「加塞吃库图谱」交互页 VM（v20 W2）：真台 + 可拖多球 + 8 档 spinX 库后出射轨迹。
///
/// 坐标契约（与 `CushionEnglishAtlasGeometry` / `.kiro/steering/table-geometry.md` 对齐）：
/// - SceneKit 水平 **X–Z**，**Y 朝上**；单位米；+X 右端，+Z 顶视图上方
/// - `spinX` 正 = **左塞**；`spinY` 由右缘打点盘选定（默认 0 = 中杆）
/// - 8 档 `spinX` = 该 `spinY` 处打滑圆水平弦上均匀采样
/// - 每档：`aimDir = aimDirCompensatingSquirt(geometric:spinX:)` 后 `simulateFree`；
///   首库前/后均按该档实况上色（8 线）；按事件时间显示到所选第 N 库
///
/// 性能契约：力度/拖球变更 → 15Hz 节流 + 单飞 + 末班车连续交付；
/// 后台 `DispatchQueue.concurrentPerform` 并行 8 次 `simulateFree`。
/// 球库语义对齐「角度与瞄准」/ Y3：换目标 / 加减障碍 / 母球不可撤（D-v15-1/3）。
@MainActor
final class CushionEnglishAtlasViewModel: TeachingTableHost {

    let scene = AngleTrainingScene(trajectoryWidths: .interactiveTable)
    private var pocketMarkers: [SCNNode] = []
    private var trajectoryNodes: [SCNNode] = []

    @Published var cameraMode: AngleTrainingScene.CameraMode = .topDown2DRotated
    @Published var cameraTransitionBusy = false
    @Published var temporaryTopDownActive = false
    @Published var topDownContentRevision = 0
    var topDownSelectionChanged = false
    var currentPlayerAim: SCNVector3? { currentIntent()?.aim }
    var allowsCueOnlyObservation: Bool { true }

    @Published var velocity: Double = ShotTuning.defaultVelocity
    /// 选定高低杆（接触点/R）；默认中杆。左右塞由该高度下的打滑弦重算。
    @Published var spinY: Double = 0
    /// 打点盘竖轴锁定：加塞量不由用户点选，始终为 0。
    let displaySpinX: Double = 0
    @Published private(set) var cutAngleDegrees: Double = 0
    @Published private(set) var isDragging = false
    @Published private(set) var isComputing = false
    @Published private(set) var statusText: String?

    /// 在桌球键（球库加减）。
    @Published private(set) var onTableKeys: [String] = []
    /// 当前目标球键（换号后进球线 / 切角 / 轨迹瞄准随之切换）。
    @Published private(set) var selectedTargetKey: String?

    /// 右侧迷你图示当前高低杆（无左右塞）。
    var displaySpinY: Double { spinY }

    /// 左缘 8 档开关；默认全开，至少留 1 档。只挡画线，不挡并行计算。
    @Published private(set) var enabledTracks: Set<Int> = AtlasSpinTrackSelection.allEnabled
    private var lastTracks: [AtlasCushionTrack?] = []
    @Published private(set) var cushionSelection = AtlasCushionSelection()

    private let solveScheduler = SolveDebounceScheduler(
        idleInterval: SolveDebounceScheduler.defaultFastInterval,
        fastInterval: SolveDebounceScheduler.defaultFastInterval
    )
    private let predictQueue = DispatchQueue(label: "qiuji.cushionEnglishAtlas.predict",
                                             qos: .userInitiated)
    private var predictInFlight = false
    private var predictRerunWanted = false
    private var predictGeneration = 0
    private var previewContext: TeachingCameraDecisionInput?
    private var previewEpoch = 0
    private var lastPreviewStart: TimeInterval = 0
    #if DEBUG
    private(set) var previewDeliveriesForTesting = 0
    var previewDelayForTesting: TimeInterval = 0
    var trackCountForTesting: Int { lastTracks.compactMap { $0 }.count }
    var routeCountForTesting: Int { trajectoryNodes.count }
    #endif

    private var currentPreviewContext: TeachingCameraDecisionInput {
        .init(scene: scene, choices: [selectedTargetKey ?? "", String(selectedPocketIndex)])
    }

    private func enqueuePreview() {
        let delay = max(0, 1.0 / 15.0 - (ProcessInfo.processInfo.systemUptime - lastPreviewStart))
        solveScheduler.schedule(interactive: false, delayOverride: delay) { [weak self] in
            self?.launchIfIdle()
        }
    }

    /// 最近一次 8 路并行耗时（ms），供性能取证；0 = 尚未跑过。
    /// `-w2.uiHooks` 下由 View 以只读读数暴露，UI 测抽取实测值。
    @Published private(set) var lastParallelSimMs: Double = 0

    var tableOuterHalfExtents: (length: Double, width: Double) {
        if let rig = scene.cameraRig {
            return (rig.tableOuterHalfLength, rig.tableOuterHalfWidth)
        }
        return (ShotTableLayout.defaultHalfLength, ShotTableLayout.defaultHalfWidth)
    }

    var draggableBalls: [SCNNode] {
        onTableKeys.compactMap { scene.allBallNodes[$0] }.filter { !$0.isHidden }
    }

    /// 可点选为目标球的节点（在桌、非母球）。
    var selectableBalls: [SCNNode] {
        onTableKeys
            .filter { !PositionPlayBall.isCue($0) }
            .compactMap { scene.allBallNodes[$0] }
    }

    var targetNode: SCNNode? {
        selectedTargetKey.flatMap { scene.allBallNodes[$0] }
    }

    // MARK: - Setup

    func setupScene() {
        scene.usesAdaptiveDiagramLabels = true
        scene.configureReferenceTableRendering()
        scene.configureShotAwareCamera()
        scene.setupScene()
        configureTeachingCamera(policy: .p01Replayable)
        scene.setupVisualizationNodes()
        pocketMarkers = scene.addPocketMarkers()
        placeDefaultBalls()
        selectBestPocket()
        updateAimVisualization()
        scheduleRecompute(interactive: false)
    }

    private func placeDefaultBalls() {
        let y = CushionEnglishAtlasGeometry.sceneKitBallY(surfaceY: scene.surfaceY)
        let s = CushionEnglishAtlasGeometry.defaultTeachingScene()
        scene.hideAllBalls()
        scene.showBall(key: PositionPlayBall.cueKey,
                       scenePosition: SCNVector3(Float(s.cue.x), y, Float(s.cue.y)),
                       cuePose: .reseat)
        scene.showBall(key: "_8",
                       scenePosition: SCNVector3(Float(s.target.x), y, Float(s.target.y)))
        selectedTargetKey = "_8"
        scene.setCurrentTargetNumber(8)
        refreshOnTableKeys()
    }

    // MARK: - Palette (D-v15-1/3：对齐角度与瞄准语义)

    private func refreshOnTableKeys() {
        onTableKeys = PositionPlayBall.allKeys.filter {
            !(scene.allBallNodes[$0]?.isHidden ?? true)
        }
    }

    /// 从球库上一颗球（自动找空位）；若当前无目标则自动选中非母球。
    func placeFromPalette(_ key: String) {
        guard scene.allBallNodes[key]?.isHidden ?? false else { return }
        guard let pos = freeSlot() else { return }
        scene.showBall(key: key, scenePosition: pos, cuePose: .reseat)
        refreshOnTableKeys()
        if !PositionPlayBall.isCue(key), selectedTargetKey == nil {
            selectTarget(key: key)
        } else {
            updatePocketHighlights()
            updateAimVisualization()
            scheduleRecompute(interactive: false)
        }
    }

    /// 从球库拖放到指定世界坐标（落点钳制 + 互斥）。
    func placeFromPalette(_ key: String, atWorld world: SCNVector3) {
        guard scene.allBallNodes[key]?.isHidden ?? false else { return }
        guard let node = scene.allBallNodes[key] else { return }
        var p = clampBall(world, moving: node)
        p = AngleSceneCalculator.clampAwayFromPockets(p, surfaceY: scene.surfaceY)
        scene.showBall(key: key, scenePosition: p, cuePose: .reseat)
        refreshOnTableKeys()
        if !PositionPlayBall.isCue(key), selectedTargetKey == nil {
            selectTarget(key: key)
        } else {
            updatePocketHighlights()
            updateAimVisualization()
            scheduleRecompute(interactive: false)
        }
    }

    /// 撤下一颗在桌球（母球不可撤）。
    func removeFromTable(_ key: String) {
        guard !PositionPlayBall.isCue(key), onTableKeys.contains(key) else { return }
        scene.hideBall(key: key)
        refreshOnTableKeys()
        if selectedTargetKey == key {
            selectedTargetKey = onTableKeys.first { !PositionPlayBall.isCue($0) }
            scene.setCurrentTargetNumber(selectedTargetKey.flatMap { PositionPlayBall.number(for: $0) })
            selectBestPocket()
        }
        updatePocketHighlights()
        updateAimVisualization()
        scheduleRecompute(interactive: false)
        selectionCameraChanged()
    }

    /// 点选目标球（换号后切角 / 轨迹瞄准随之切换）。
    func selectTarget(key: String) {
        guard !PositionPlayBall.isCue(key), onTableKeys.contains(key) else { return }
        selectedTargetKey = key
        scene.setCurrentTargetNumber(PositionPlayBall.number(for: key))
        selectBestPocket()
        updateAimVisualization()
        scheduleRecompute(interactive: false)
        selectionCameraChanged()
        if let node = scene.allBallNodes[key], !node.isHidden { TableBallPulse.pulse(node) }
    }

    /// 点在桌球的球库槽位 → 脉冲提示位置。
    func pulseTableBall(_ key: String) {
        guard let node = scene.allBallNodes[key], !node.isHidden else { return }
        TableBallPulse.pulse(node)
    }

    private func freeSlot() -> SCNVector3? {
        let surfaceY = scene.surfaceY
        let r = AngleSceneCalculator.ballRadius
        let halfL = AngleSceneCalculator.innerLength / 2
        let halfW = AngleSceneCalculator.innerWidth / 2
        for x in stride(from: -0.7, through: 0.7, by: 0.2) {
            for z in stride(from: -0.35, through: 0.35, by: 0.14) {
                let candidate = SCNVector3(Float(x) * halfL, surfaceY + r, Float(z) * halfW)
                if !overlapsExisting(candidate) { return candidate }
            }
        }
        return nil
    }

    private func overlapsExisting(_ pos: SCNVector3) -> Bool {
        for k in onTableKeys {
            guard let node = scene.allBallNodes[k], !node.isHidden else { continue }
            if AngleSceneCalculator.horizontalDistance(pos, node.position)
                < 2.2 * AngleSceneCalculator.ballRadius {
                return true
            }
        }
        return false
    }

    // MARK: - Pocket

    @Published private(set) var selectedPocketIndex: Int = -1

    func selectPocket(at index: Int) {
        selectedPocketIndex = index
        updatePocketHighlights(confirmsSelection: false)
        scene.confirmPocketSelection(at: index, source: .manual)
        updateAimVisualization()
        scheduleRecompute(interactive: false)
        selectionCameraChanged()
    }

    func selectBestPocket() {
        guard let cue = scene.cueBallNode,
              let target = targetNode, !target.isHidden else { return }
        let count = AngleSceneCalculator.pocketPositions(surfaceY: scene.surfaceY).count
        var best = 0
        var bestAngle = Double.greatestFiniteMagnitude
        for i in 0..<count {
            let aim = AngleSceneCalculator.effectivePocketAimPoint(
                targetBall: target.position, pocketIndex: i, surfaceY: scene.surfaceY)
            let angle = AngleSceneCalculator.cutAngle(
                cueBall: cue.position, targetBall: target.position, pocket: aim)
            if angle < bestAngle, angle < AngleSceneCalculator.maxCutAngle {
                bestAngle = angle
                best = i
            }
        }
        selectedPocketIndex = best
        updatePocketHighlights(confirmsSelection: false)
        scene.confirmPocketSelection(at: selectedPocketIndex)
    }

    private func updatePocketHighlights(confirmsSelection: Bool = true) {
        guard let cue = scene.cueBallNode,
              let target = targetNode, !target.isHidden else { return }
        for (i, marker) in pocketMarkers.enumerated() {
            if i == selectedPocketIndex {
                scene.setPocketHighlight(marker, style: .selected, confirmsSelection: confirmsSelection)
            } else {
                let aim = AngleSceneCalculator.effectivePocketAimPoint(
                    targetBall: target.position, pocketIndex: i, surfaceY: scene.surfaceY)
                let ok = AngleSceneCalculator.isFeasible(
                    cueBall: cue.position, targetBall: target.position, pocket: aim)
                scene.setPocketHighlight(marker, style: ok ? .viable : .infeasible)
            }
        }
    }

    // MARK: - Drag

    func dragBegan(node: SCNNode) {
        isDragging = true
        TableBallPulse.beginDrag(node)
    }

    func dragMoved(node: SCNNode, worldPosition: SCNVector3) {
        var p = clampBall(worldPosition, moving: node)
        p = AngleSceneCalculator.clampAwayFromPockets(p, surfaceY: scene.surfaceY)
        node.position = p
        updateAimVisualization()
        scheduleRecompute(interactive: true)
    }

    func dragEnded(node: SCNNode) {
        isDragging = false
        TableBallPulse.endDrag(node)
        updatePocketHighlights()
        updateAimVisualization()
        scheduleRecompute(interactive: false)
        selectionCameraChanged()
    }

    /// Pure preview: same constraints as the committed palette placement.
    func palettePlacement(_ key: String, atWorld world: SCNVector3) -> SCNVector3? {
        guard let node = scene.allBallNodes[key] else { return nil }
        return AngleSceneCalculator.clampAwayFromPockets(clampBall(world, moving: node), surfaceY: scene.surfaceY)
    }

    private func clampBall(_ world: SCNVector3, moving: SCNNode) -> SCNVector3 {
        let r = AngleSceneCalculator.ballRadius
        let halfL = AngleSceneCalculator.innerLength / 2
        let halfW = AngleSceneCalculator.innerWidth / 2
        let minDist = 2 * r * 1.02
        var p = world
        let others = draggableBalls.filter { $0 !== moving }
        for _ in 0..<6 {
            var moved = false
            for other in others {
                let dx = p.x - other.position.x, dz = p.z - other.position.z
                let dist = sqrtf(dx * dx + dz * dz)
                if dist < minDist {
                    if dist > 1e-4 {
                        p.x = other.position.x + (dx / dist) * minDist
                        p.z = other.position.z + (dz / dist) * minDist
                    } else {
                        p.x += minDist
                    }
                    moved = true
                }
            }
            p.x = max(-halfL + r, min(halfL - r, p.x))
            p.z = max(-halfW + r, min(halfW - r, p.z))
            if !moved { break }
        }
        return SCNVector3(p.x, scene.surfaceY + r, p.z)
    }

    // MARK: - Velocity

    func onVelocityChanged() {
        scheduleRecompute(interactive: false)
    }

    func onCueHeightChanged() {
        updateAimVisualization(preserveObservation: true)
        scheduleRecompute(interactive: true)
    }

    /// 点左缘迷你盘：开/关对应色轨迹。最后一档不可关。
    func toggleTrack(_ index: Int) {
        let next = AtlasSpinTrackSelection.toggle(enabledTracks, index: index)
        guard next != enabledTracks else { return }
        enabledTracks = next
        redrawEnabledTrajectories()
    }

    func selectCushionCount(_ count: Int) {
        guard !isComputing else { return }
        cushionSelection.select(count)
        redrawEnabledTrajectories()
    }

    // MARK: - Recompute (debounce + single-flight + last bus)

    private var activitySuspended = false
    func suspendTeachingActivity() {
        activitySuspended = true
        previewEpoch += 1
        predictGeneration += 1
        solveScheduler.cancel()
        predictRerunWanted = false
        isComputing = false
        isDragging = false
    }
    func resumeTeachingActivity() {
        guard activitySuspended else { return }
        activitySuspended = false
        scheduleRecompute(interactive: false)
    }

    func scheduleRecompute(interactive: Bool) {
        guard !activitySuspended else { return }
        let context = currentPreviewContext
        if previewContext != context {
            previewContext = context
            previewEpoch += 1
            lastTracks = []
            clearTrajectories()
        }
        predictGeneration += 1
        isComputing = true
        statusText = "计算中…"
        if predictInFlight { predictRerunWanted = true }
        else { enqueuePreview() }
    }

    private func launchIfIdle() {
        guard !activitySuspended else { return }
        if predictInFlight {
            predictRerunWanted = true
            return
        }
        guard let intent = currentIntent() else {
            isComputing = false
            statusText = "请摆好母球与目标球"
            lastTracks = []
            cushionSelection.update(maximum: 0)
            clearTrajectories()
            return
        }
        solveScheduler.cancel()
        lastPreviewStart = ProcessInfo.processInfo.systemUptime
        let epoch = previewEpoch
        let context = currentPreviewContext
        let gen = predictGeneration
        #if DEBUG
        let testDelay = previewDelayForTesting
        #endif
        let cue = intent.cue
        let geometricAim = intent.aim
        let v = Float(velocity)
        let spinY = Float(self.spinY)
        let y = scene.surfaceY
        let balls = intent.balls
        let spins = CushionEnglishAtlasGeometry.spinXLevels(spinY: spinY)
        predictInFlight = true
        isComputing = true

        predictQueue.async { [weak self] in
            #if DEBUG
            if testDelay > 0 { Thread.sleep(forTimeInterval: testDelay) }
            #endif
            let t0 = CFAbsoluteTimeGetCurrent()
            var tracks = [AtlasCushionTrack?](repeating: nil, count: spins.count)
            let resultLock = NSLock()

            DispatchQueue.concurrentPerform(iterations: spins.count) { i in
                let spinX = spins[i]
                let aim = CushionEnglishAtlasGeometry.aimDirCompensatingSquirt(
                    geometric: geometricAim, spinX: spinX)
                let track = AtlasCushionTrack.predict(
                    cueBall: cue, aimDir: aim, velocity: v,
                    spinX: spinX, spinY: spinY,
                    surfaceY: y, balls: balls
                )
                resultLock.lock()
                tracks[i] = track
                resultLock.unlock()
            }
            let ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000
#if DEBUG
            print(String(format: "[CushionEnglishAtlas] 8×simulateFree parallel %.1f ms", ms))
#endif
            DispatchQueue.main.async {
                guard let self else { return }
                self.lastParallelSimMs = ms
                self.predictInFlight = false
                if self.predictRerunWanted {
                    self.predictRerunWanted = false
                    if !self.activitySuspended { self.enqueuePreview() }
                }
                guard !self.activitySuspended, self.previewEpoch == epoch,
                      self.currentPreviewContext == context else { return }
                let latest = self.predictGeneration == gen
                let complete = !tracks.contains(where: { $0 == nil })
                if latest {
                    self.isComputing = false
                    self.statusText = complete ? nil : "部分轨迹模拟未完成，请调整击球参数后重试"
                }
                // Older inputs may refresh a coherent eight-track display, but
                // incomplete older results must not replace the last complete one.
                guard complete || latest else { return }
                #if DEBUG
                self.previewDeliveriesForTesting += 1
                #endif
                self.drawTrajectories(tracks)
            }
        }
    }

    private struct Intent {
        let cue: SCNVector3
        let aim: SCNVector3
        let balls: [ObstacleBall]
        let ghost: SCNVector3
        let potAim: SCNVector3
        let target: SCNVector3
    }

    /// 目标球 + 全部障碍球进入 `simulateFree`（D-v15-3）。
    private func currentIntent() -> Intent? {
        guard let cueNode = scene.cueBallNode,
              let targetKey = selectedTargetKey,
              let targetNode = scene.allBallNodes[targetKey], !targetNode.isHidden,
              selectedPocketIndex >= 0 else { return nil }
        let potAim = AngleSceneCalculator.effectivePocketAimPoint(
            targetBall: targetNode.position,
            pocketIndex: selectedPocketIndex,
            surfaceY: scene.surfaceY
        )
        let ghost = AngleSceneCalculator.ghostBallPosition(
            targetBall: targetNode.position, pocket: potAim,
            ballRadius: AngleSceneCalculator.ballRadius
        )
        let dx = ghost.x - cueNode.position.x
        let dz = ghost.z - cueNode.position.z
        let len = sqrtf(dx * dx + dz * dz)
        guard len > 1e-4 else { return nil }
        let aim = SCNVector3(dx / len, 0, dz / len)

        var balls: [ObstacleBall] = [
            ObstacleBall(name: ShotInput.targetBallName, position: targetNode.position)
        ]
        for key in onTableKeys where key != targetKey && !PositionPlayBall.isCue(key) {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            balls.append(ObstacleBall(name: key, position: node.position))
        }

        return Intent(
            cue: cueNode.position,
            aim: aim,
            balls: balls,
            ghost: ghost,
            potAim: potAim,
            target: targetNode.position
        )
    }

    // MARK: - Visualization

    private func updateAimVisualization(preserveObservation: Bool = false) {
        if temporaryTopDownActive { topDownContentRevision &+= 1 }
        guard let intent = currentIntent() else {
            scene.hideCueStick()
            cutAngleDegrees = 0
            scene.hideAllVisualization()
            return
        }
        if let point = scene.correctedCueSpin(aim: intent.aim, spinX: 0, spinY: spinY, locksSideSpin: true) {
            spinY = point.y
            scheduleRecompute(interactive: true)
        }
        cutAngleDegrees = AngleSceneCalculator.cutAngle(
            cueBall: intent.cue, targetBall: intent.target, pocket: intent.potAim)
        // Aim / ghost / pot line via shared viz; 8-color post-cushion tracks drawn separately.
        scene.updateVisualization(
            cueBall: intent.cue, targetBall: intent.target, pocket: intent.potAim,
            showAngleAnnotations: true, showOverlapMarkers: true, showLineLabels: false)
        let updateShaft = {
            self.scene.updateCueStick(
                cueBallPosition: CueStroke.strikePosition(
                    cue: intent.cue, aim: intent.aim, spinX: 0, spinY: self.spinY),
                aimDirection: intent.aim)
        }
        if preserveObservation, let rig = scene.cameraRig, rig.p01AnchoredTransitions,
           let snapshot = rig.p01Snapshot, snapshot.state.view != .firstPerson {
            // Store the actual new shaft for the next along-cue view without
            // nudging an observation camera when only the tip height changes.
            _ = rig.updateP01TargetCue(resolved: true, align: true, preservePose: true,
                                       animated: false, update: updateShaft)
        } else {
            updateShaft()
        }
    }

    private func clearTrajectories() {
        scene.clearResultNodes(nodes: &trajectoryNodes)
    }

    private func drawTrajectories(_ tracks: [AtlasCushionTrack?]) {
        lastTracks = tracks
        cushionSelection.update(maximum: tracks.compactMap { $0?.cushionCount }.max() ?? 0)
        redrawEnabledTrajectories()
    }

    private func redrawEnabledTrajectories() {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        if temporaryTopDownActive { topDownContentRevision &+= 1 }
        clearTrajectories()
        for (index, track) in lastTracks.enumerated() where enabledTracks.contains(index) {
            guard let track else { continue }
            let color = CushionEnglishAtlasGeometry.trackColor(at: index)
            if track.beforeFirstCushion.count >= 2 {
                scene.addDashedPolyline(track.beforeFirstCushion, color: color,
                    radius: scene.trajectoryWidths.mainRadius, placement: .table, into: &trajectoryNodes)
            }
            let path = track.afterFirstCushion(limit: cushionSelection.selected)
            if path.count >= 2 {
                scene.addDashedPolyline(path, color: color,
                    radius: scene.trajectoryWidths.mainRadius, placement: .table, into: &trajectoryNodes)
            }
        }
    }
}
