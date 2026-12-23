import XCTest
import SceneKit
@testable import CuePhys

/// v79: production tool inputs and real SceneKit playback, including both solver modes.
@MainActor
final class V79ToolCameraTests: XCTestCase {
    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(90)
        while !condition() && Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(condition(), "Tool did not reach its required state")
    }

    private func bankKick(_ vm: any SolverStageHosting, free: Bool) async throws {
        let power = CushionReflectionSettings.power
        defer { vm.stopForDismissal(); CushionReflectionSettings.power = power }
        vm.setupScene(); vm.reflectionPower = 3.6
        if free { vm.toggleMode() }
        try await waitUntil { free ? vm.canFreeStrike : vm.canStrike }
        let before = vm.scene.allBallNodes.filter { !$0.value.isHidden }.mapValues(\.simdPosition)
        _ = try await verifyV79OrdinaryPlayback(vm, strike: {
            if free { vm.freeStrike() } else { vm.strike() }
            XCTAssertTrue(vm.isPlaying)
        }, settled: { !vm.isPlaying })
        if free { XCTAssertTrue(vm.canUndoShot); vm.undoLastShot() }
        else { XCTAssertTrue(vm.canUndoSolve); vm.undoSolveShot() }
        for (key, position) in before {
            XCTAssertEqual(vm.scene.allBallNodes[key]?.simdPosition, position, "Undo must keep the original board")
        }
    }

    func testBankSolveOrdinaryCamera() async throws { try await bankKick(BankShotViewModel(), free: false) }
    func testBankFreeOrdinaryCamera() async throws { try await bankKick(BankShotViewModel(), free: true) }
    func testDiamondSolveOrdinaryCamera() async throws { try await bankKick(DiamondSystemViewModel(), free: false) }
    func testDiamondFreeOrdinaryCamera() async throws { try await bankKick(DiamondSystemViewModel(), free: true) }

    func testClothObservationInSolverAndFreeShots() async throws {
        for free in [false, true] {
            for vm: any SolverStageHosting in [BankShotViewModel(), DiamondSystemViewModel()] {
                let power = CushionReflectionSettings.power
                defer { vm.stopForDismissal(); CushionReflectionSettings.power = power }
                vm.setupScene()
                vm.reflectionPower = 3.6
                if free { vm.toggleMode() }
                try await waitUntil { free ? vm.canFreeStrike : vm.canStrike }
                try await verifyClothStroke(vm, strike: {
                    if free { vm.freeStrike() } else { vm.strike() }
                }, settled: { !vm.isPlaying }, undo: {
                    if free { vm.undoLastShot() } else { vm.undoSolveShot() }
                })
            }
        }
    }

    private func prepareSilu() -> SiluTrainerViewModel {
        let vm = SiluTrainerViewModel(); vm.setupScene()
        vm.loadBoard(.init(onTable: [PositionPlayBall.cueKey: .init(x: 0.5, y: 0.36),
                                    "_1": .init(x: 0.5, y: 0.16)]))
        vm.selectPocket(at: 4)
        return vm
    }
    private func drawRegion(_ vm: SiluTrainerViewModel) {
        vm.toolDrag(startNormalized: .init(x: 0.02, y: 0.02),
                    currentNormalized: .init(x: 0.98, y: 0.48), ended: true)
    }

    func testClothPlanAdvanceAndUndo() async throws {
        let vm = PlanThreeViewModel()
        vm.setupScene()
        defer { vm.stopForDismissal() }
        vm.uiTestConfigure("threeBall")
        try await waitUntil { vm.canStrike }
        let prediction = try XCTUnwrap(vm.currentSolution?.prediction)
        XCTAssertTrue(prediction.objectPocketed)
        try await verifyClothStroke(vm, strike: { vm.play() }, settled: { !vm.isPlaying }, advances: true) {
            try await self.waitUntil { !vm.isComputing }
            XCTAssertEqual(vm.selectedTargetKey, "_2")
            vm.undoLastShot()
        }
        XCTAssertEqual(vm.selectedTargetKey, "_1")
    }

    func testClothSiluNoNextAndUndo() async throws {
        let vm = prepareSilu()
        defer { vm.stopForDismissal() }
        drawRegion(vm)
        try await waitUntil { vm.canStrike }
        try await verifyClothStroke(vm, strike: { vm.play() }, settled: { !vm.isPlaying }, undo: vm.undoLastShot)
        XCTAssertTrue(vm.hasConstraint)
    }

    func testSiluOrdinaryCamera() async throws {
        let vm = prepareSilu(); defer { vm.stopForDismissal() }
        drawRegion(vm); try await waitUntil { vm.canStrike }
        _ = try await verifyV79OrdinaryPlayback(vm, strike: {
            vm.play(); XCTAssertTrue(vm.isPlaying)
        }, settled: { !vm.isPlaying })
        XCTAssertTrue(vm.canUndoShot); vm.undoLastShot()
        XCTAssertEqual(vm.selectedTargetKey, "_1"); XCTAssertEqual(vm.selectedPocketIndex, 4)
        XCTAssertTrue(vm.hasConstraint)
    }

    func testPlanThreeOrdinaryCameraAndRoleAdvance() async throws {
        let vm = PlanThreeViewModel(); vm.setupScene(); defer { vm.stopForDismissal() }
        vm.uiTestConfigure("threeBall"); try await waitUntil { vm.canStrike }
        let prediction = try XCTUnwrap(vm.currentSolution?.prediction)
        _ = try await verifyV79OrdinaryPlayback(vm, strike: {
            vm.play(); XCTAssertTrue(vm.isPlaying)
        }, settled: { !vm.isPlaying })
        if prediction.objectPocketed { XCTAssertEqual(vm.selectedTargetKey, "_2") }
        XCTAssertTrue(vm.canUndoShot); vm.undoLastShot()
        XCTAssertEqual(vm.selectedTargetKey, "_1")
    }

    func testDiamondTemporaryTargetEditReturnsThirdPerson() async throws {
        let vm = DiamondSystemViewModel(); vm.setupScene(); vm.toggleMode()
        defer { vm.stopForDismissal() }
        try await waitUntil { vm.canFreeStrike }
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        vm.beginTemporaryTopDown()
        let node = try XCTUnwrap(vm.targetNode), old = node.position
        vm.dragBegan(node: node)
        vm.handleDrag(node: node, to: .init(old.x + 0.12, old.y, old.z))
        vm.dragEnded(node: node); vm.endTemporaryTopDown()
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(rig.playerView, .thirdPerson)
        XCTAssertNotEqual(node.position.x, old.x)
    }

    func testSiluConstraintCommitFramesBeforeSolverReturns() throws {
        let vm = prepareSilu(); defer { vm.stopForDismissal() }
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertTrue(rig.observeWholeTable())
        drawRegion(vm)
        XCTAssertTrue(vm.isComputing)
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(rig.playerView, .thirdPerson, "A completed decision must not wait for a successful solve")
    }
}

@MainActor
final class BankKickAutomaticSolveTests: XCTestCase {
    private func checkNotice(_ vm: any SolverStageHosting, bank: CueLanguage.Key, kick: CueLanguage.Key,
                             file: StaticString = #filePath, line: UInt = #line) {
        let key = vm is BankShotViewModel ? bank : kick
        let original = vm.tableStatusText
        let solutions = vm.solutionCount
        let pocket = vm.selectedPocketIndex
        let rails = vm.selectedCushions
        let target = vm.selectedTargetKey
        for language in CueLanguage.allCases {
            let expected = language.text(key)
            XCTAssertEqual(vm.solverDisplay(in: language), expected, file: file, line: line)
            if language != .simplified, CueLanguage.available.contains(language) {
                XCTAssertNotEqual(expected, original, file: file, line: line)
            }
        }
        XCTAssertEqual(vm.tableStatusText, original, file: file, line: line)
        XCTAssertEqual(vm.solutionCount, solutions, file: file, line: line)
        XCTAssertEqual(vm.selectedPocketIndex, pocket, file: file, line: line)
        XCTAssertEqual(vm.selectedCushions, rails, file: file, line: line)
        XCTAssertEqual(vm.selectedTargetKey, target, file: file, line: line)
    }

    private func idle(_ vm: any SolverStageHosting) async throws {
        let deadline = Date().addingTimeInterval(90)
        while vm.isSolving && Date() < deadline { try await Task.sleep(for: .milliseconds(30)) }
        XCTAssertFalse(vm.isSolving)
    }

    func testP01TablePanChangesOnlyFreeAimInBankAndKick() async throws {
        for vm in [BankShotViewModel() as any SolverStageHosting, DiamondSystemViewModel()] {
            vm.setupScene()
            defer { vm.stopForDismissal() }
            // A cold solver schedules its own initial solve. Test input only after
            // that work ends so an unexpected new solve remains observable.
            try await idle(vm)
            let rig = try XCTUnwrap(vm.scene.cameraRig)
            rig.viewportSize = CGSize(width: 874, height: 402)
            vm.setCameraMode(.perspective3D)
            XCTAssertFalse(vm.canNudgeP01FreeAim)
            let initialAim = vm.currentPlayerAim
            let pocket = vm.selectedPocketIndex, count = vm.selectedCushions, index = vm.currentIndex
            let solutions = vm.solutionCount
            vm.nudgeP01FreeAim(byDegrees: 7)
            XCTAssertEqual(vm.currentPlayerAim?.x, initialAim?.x)
            XCTAssertEqual(vm.currentPlayerAim?.z, initialAim?.z)
            XCTAssertEqual(vm.selectedPocketIndex, pocket)
            XCTAssertEqual(vm.selectedCushions, count)
            XCTAssertEqual(vm.currentIndex, index)
            XCTAssertEqual(vm.solutionCount, solutions)
            XCTAssertFalse(vm.isSolving)

            vm.toggleMode()
            XCTAssertTrue(vm.requestPlayerView(.thirdPerson, animated: false))
            let oldAim = try XCTUnwrap(vm.currentPlayerAim)
            XCTAssertTrue(vm.canNudgeP01FreeAim)
            for delta: Float in [0.5, 0.25, -0.4, 1] {
                let prior = try XCTUnwrap(vm.currentPlayerAim)
                vm.nudgeP01FreeAim(byDegrees: delta)
                let aim = try XCTUnwrap(vm.currentPlayerAim)
                let expected = AngleSceneCalculator.rotatedAim(prior, byDegrees: delta)
                let snapshot = try XCTUnwrap(rig.p01Snapshot)
                XCTAssertEqual(aim.x, expected.x, accuracy: 0.0001)
                XCTAssertEqual(aim.z, expected.z, accuracy: 0.0001)
                XCTAssertEqual(snapshot.shot.aim.x, aim.x, accuracy: 0.0001)
                XCTAssertEqual(snapshot.shot.aim.z, aim.z, accuracy: 0.0001)
                XCTAssertTrue(vm.canNudgeP01FreeAim)
            }
            let changed = try XCTUnwrap(vm.currentPlayerAim)
            XCTAssertNotEqual(SIMD2(changed.x, changed.z), SIMD2(oldAim.x, oldAim.z))
        }
    }

    func testBankAutomaticSolveLifecycle() async throws { try await lifecycle(BankShotViewModel()) }
    func testKickAutomaticSolveLifecycle() async throws { try await lifecycle(DiamondSystemViewModel()) }

    private func lifecycle(_ vm: any SolverStageHosting) async throws {
        let power = CushionReflectionSettings.power
        defer { vm.stopForDismissal(); CushionReflectionSettings.power = power }
        vm.setupScene()
        vm.reflectionPower = 3.6
        vm.selectCushions(1)
        vm.selectCushions(nil)
        XCTAssertTrue(vm.isSolving)
        XCTAssertEqual(vm.primaryActionTitle, "计算中")
        XCTAssertFalse(vm.canStrike)
        try await idle(vm)
        XCTAssertTrue(vm.hasSolution)
        XCTAssertEqual(vm.primaryActionTitle, "击球")
        let count = vm.solutionCount
        vm.setCameraMode(.perspective3D)
        vm.setCameraMode(.topDown2DRotated)
        XCTAssertEqual(vm.solutionCount, count)
        XCTAssertFalse(vm.isSolving)
        vm.adjustCurrentSolution(velocity: 3.4, spinX: nil, spinY: nil)
        try await idle(vm)
        XCTAssertEqual(vm.reflectionPower, 3.4, accuracy: 0.0001)
        vm.adjustCurrentSolution(velocity: 3.3, spinX: nil, spinY: nil)
        vm.selectCushions(1)
        XCTAssertFalse(vm.isSolving, "A filter cancels a pending draft and never starts a new search")
        vm.selectCushions(nil)
        XCTAssertEqual(vm.solutionCount, count)
        XCTAssertEqual(vm.reflectionPower, 3.6, accuracy: 0.0001, "Filtering must restore catalog power, not relabel its prediction with draft power")
        vm.adjustCurrentSolution(velocity: 0.01, spinX: nil, spinY: nil)
        try await idle(vm)
        XCTAssertNotNil(vm.tableStatusText)
        vm.selectCushions(99)
        XCTAssertTrue(vm.tableStatusText?.hasPrefix("该库数下无解") == true,
                      "An empty filter must clear the discarded draft's failure notice")
        checkNotice(vm, bank: .solverBankNoCount, kick: .solverKickNoCount)
        vm.selectCushions(nil)
        XCTAssertNil(vm.tableStatusText)
        for language in CueLanguage.allCases { XCTAssertNil(vm.solverDisplay(in: language)) }
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        vm.dragBegan(node: cue)
        XCTAssertFalse(vm.canStrike)
        XCTAssertEqual(vm.solutionCount, 0)
        vm.dragEnded(node: cue)
        try await idle(vm)
        XCTAssertTrue(vm.canStrike, "Releasing the ball automatically restores an unchanged cached solution")
        vm.toggleMode()
        vm.toggleMode()
        try await idle(vm)
        XCTAssertTrue(vm.hasSolution)
        vm.placeObstacle("_1", atWorld: nil)
        XCTAssertTrue(vm.isSolving)
        XCTAssertFalse(vm.canStrike)
        vm.removeObstacle("_1")
        try await idle(vm)
        XCTAssertTrue(vm.hasSolution)
        vm.reflectionPower = 0.01
        try await idle(vm)
        XCTAssertFalse(vm.hasSolution)
        XCTAssertNotNil(vm.tableStatusText)
        checkNotice(vm, bank: .solverBankNoPocket, kick: .solverKickNoRoute)
        XCTAssertEqual(vm.primaryActionTitle, "击球")
        vm.requestPrimaryAction()
        XCTAssertFalse(vm.isPlaying)
        XCTAssertFalse(vm.isSolving, "The strike button must not start another search")
        vm.reflectionPower = 3.6
        try await idle(vm)
        XCTAssertTrue(vm.canStrike)
        for language in CueLanguage.allCases { XCTAssertNil(vm.solverDisplay(in: language)) }
    }

    func testCancelledSearchCannotPublishIntoDraggedOrSuspendedBoard() async throws {
        let power = CushionReflectionSettings.power
        defer { CushionReflectionSettings.power = power }
        for vm: any SolverStageHosting in [BankShotViewModel(), DiamondSystemViewModel()] {
            vm.setupScene()
            vm.reflectionPower = 3.37
            try await Task.sleep(for: .milliseconds(200))
            let cue = try XCTUnwrap(vm.scene.cueBallNode)
            vm.dragBegan(node: cue)
            vm.handleDrag(node: cue, to: SCNVector3(0.1, cue.position.y, 0.1))
            try await Task.sleep(for: .seconds(1))
            XCTAssertEqual(vm.solutionCount, 0)
            XCTAssertFalse(vm.canStrike)
            XCTAssertFalse(vm.isSolving, "Holding a drag must not search or accept the old result")
            vm.dragEnded(node: cue)
            XCTAssertTrue(vm.isSolving)
            vm.stopForDismissal()
            try await Task.sleep(for: .milliseconds(300))
            XCTAssertFalse(vm.isSolving)
            XCTAssertFalse(vm.hasSolution)
        }
    }

    func testBankPocketSelectionAutoSolvesAndKeepsPersistentMarker() async throws {
        let vm = BankShotViewModel()
        let power = CushionReflectionSettings.power
        defer { vm.stopForDismissal(); CushionReflectionSettings.power = power }
        vm.setupScene()
        vm.selectPocket(2)
        vm.selectPocket(3)
        XCTAssertTrue(vm.isSolving)
        try await idle(vm)
        XCTAssertEqual(vm.selectedPocket, 3)
        try await Task.sleep(for: .seconds(4))
        for index in 0..<6 {
            let marker = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "pocketMarker_\(index)", recursively: true) as? PocketLeatherMarker)
            XCTAssertEqual(marker.style, index == 3 ? .practiceCurrent : .original)
        }
        vm.reflectionPower = 3.21
        vm.stopForDismissal()
        vm.resumeTeachingActivity()
        try await idle(vm)
        XCTAssertEqual(vm.selectedPocket, 3)
        XCTAssertEqual(vm.reflectionPower, 3.21, accuracy: 0.0001)
    }

    func testBankTargetSelectionThroughSharedHostPreservesBallIdentity() throws {
        let vm = BankShotViewModel()
        defer { vm.stopForDismissal() }
        vm.setupScene()
        vm.toggleMode()
        vm.placeObstacle("_1", atWorld: nil)
        let host: any SolverStageHosting = vm
        let old = try XCTUnwrap(vm.scene.allBallNodes["_8"])
        let new = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        let oldPose = BallRestState(node: old), newPose = BallRestState(node: new)
        XCTAssertEqual(host.selectableBalls.count, 2)
        host.selectTarget(key: "_1")
        XCTAssertEqual(host.selectedTargetKey, "_1")
        XCTAssertTrue(host.targetNode === new)
        XCTAssertEqual(vm.scene.currentTargetNumber, 1)
        XCTAssertEqual(vm.onTableObstacleKeys, ["_8"])
        for (node, pose) in [(old, oldPose), (new, newPose)] {
            XCTAssertFalse(node.isHidden)
            XCTAssertEqual(node.position.x, pose.position.x)
            XCTAssertEqual(node.position.z, pose.position.z)
            XCTAssertEqual(node.simdOrientation.vector, pose.orientation.vector)
        }
        host.removeFromTable("_1")
        XCTAssertFalse(new.isHidden, "The current target is protected, regardless of its number")
        host.removeFromTable("_8")
        XCTAssertTrue(old.isHidden, "The former target can return to the palette")
        host.placeFromPalette("_8")
        XCTAssertFalse(old.isHidden)
        host.selectTarget(key: "_8")
        XCTAssertEqual(host.selectedTargetKey, "_8")
        XCTAssertEqual(vm.onTableObstacleKeys, ["_1"])
        for key in ["cueBall", "_2", "missing"] { host.selectTarget(key: key) }
        XCTAssertEqual(host.selectedTargetKey, "_8")
        XCTAssertFalse(vm.isSolving, "Free mode selection does not start a bank search")
    }

    func testBankTargetSelectionInvalidatesPendingSearchAndRestoresSnapshotRole() async throws {
        let vm = BankShotViewModel()
        let power = CushionReflectionSettings.power
        defer { vm.stopForDismissal(); CushionReflectionSettings.power = power }
        vm.setupScene(); vm.reflectionPower = 3.6
        try await idle(vm)
        let original = try XCTUnwrap(vm.makeSolveUndo())
        let originalTarget = try XCTUnwrap(vm.scene.targetBallNodes.first)
        let position = originalTarget.position
        vm.toggleMode()
        vm.placeObstacle("_1", atWorld: nil)
        vm.selectTarget(key: "_1")
        vm.removeFromTable("_8")
        let target = try XCTUnwrap(vm.scene.targetBallNodes.first)
        vm.dragBegan(node: target)
        vm.handleDrag(node: target, to: position)
        vm.dragEnded(node: target)
        vm.toggleMode()
        XCTAssertTrue(vm.isSolving)
        XCTAssertFalse(vm.canStrike)
        try await idle(vm)
        let selected = try XCTUnwrap(vm.makeSolveUndo())
        XCTAssertEqual(selected.board.targetKey, "_1")
        let pathStart = try XCTUnwrap(vm.currentSolution?.prediction.objectPath.first)
        XCTAssertEqual(pathStart.x, target.position.x, accuracy: 0.001)
        XCTAssertEqual(pathStart.z, target.position.z, accuracy: 0.001)
        vm.restoreSolve(from: original)
        XCTAssertEqual(vm.selectedTargetKey, "_8")
        XCTAssertTrue(vm.scene.targetBallNodes.first === originalTarget)
        XCTAssertTrue(target.isHidden)
        vm.restoreSolve(from: selected)
        XCTAssertEqual(vm.selectedTargetKey, "_1")
        XCTAssertTrue(vm.scene.targetBallNodes.first === target)
        XCTAssertFalse(target.isHidden)
        XCTAssertTrue(originalTarget.isHidden)
        XCTAssertTrue(vm.canStrike)
        vm.placeObstacle("_8", atWorld: nil)
        XCTAssertTrue(vm.isSolving)
        vm.selectTarget(key: "_8")
        XCTAssertFalse(vm.hasSolution)
        XCTAssertFalse(vm.canStrike)
        vm.selectTarget(key: "_1")
        vm.removeFromTable("_8")
        try await idle(vm)
        XCTAssertEqual(vm.selectedTargetKey, "_1")
        XCTAssertTrue(vm.canStrike)
        vm.toggleMode()
        vm.restoreSolveSnapshot()
        XCTAssertEqual(vm.selectedTargetKey, "_1")
        vm.reset()
        XCTAssertEqual(vm.selectedTargetKey, "_8")
        XCTAssertEqual(vm.scene.currentTargetNumber, 8)
    }

    func testKickSharedHostKeepsFixedTargetContract() {
        let vm = DiamondSystemViewModel()
        defer { vm.stopForDismissal() }
        vm.setupScene(); vm.toggleMode(); vm.placeObstacle("_1", atWorld: nil)
        let host: any SolverStageHosting = vm
        host.selectTarget(key: "_1")
        XCTAssertEqual(host.selectedTargetKey, "_8")
        XCTAssertTrue(host.selectableBalls.isEmpty)
        XCTAssertEqual(host.onTableObstacleKeys, ["_1"])
    }

    func testRemovedKickPreferencesIgnoreLegacyValuesWithoutChangingBank() throws {
        let name = "BankKickAutomaticSolveTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let archive: [String: Any] = ["version": 1, "general": ["closeup": 1, "separation": 1],
            "pages": ["diamondSystem": ["closeup": 1, "separation": 1]]]
        defaults.set(try JSONSerialization.data(withJSONObject: archive), forKey: TablePreferencesStore.storageKey)
        let store = TablePreferencesStore(defaults: defaults)
        for field: TablePreferenceField in [.closeup, .separation] {
            XCTAssertFalse(store.snapshot(for: .diamondSystem).enabled(field))
            XCTAssertTrue(store.snapshot(for: .bankShot).enabled(field))
        }
    }
}

final class KickRouteQualityTests: XCTestCase {
    private let cue = ShotInput.cueBallName
    private func rail(_ n: Int, _ normal: SCNVector3, ball: String? = nil) -> ShotEvent {
        .init(time: 0.1, kind: .ballCushion(ball: ball ?? cue), contactNormal: normal, cushionIndex: n)
    }
    private var hit: ShotEvent { .init(time: 1, kind: .ballBall(ballA: cue, ballB: ShotInput.targetBallName)) }

    func testParallelPairsAreExcludedButPerpendicularTurnsRemain() {
        let cases: [([BankShotCalculator.Rail], Bool)] = [([], false), ([.left, .right], true), ([.near, .far], true), ([.left], false), ([.left, .left], false),
            ([.left, .right, .left], true), ([.right, .left, .right], true),
            ([.near, .far, .near], true), ([.far, .near, .far], true),
            ([.left, .near, .left], false), ([.left, .near, .right], false),
            ([.left, .near, .far, .near], true)]
        for (rails, expected) in cases { XCTAssertEqual(BankKickRouteQuality.hasConsecutiveParallelRails(rails), expected) }
    }

    func testQualityUsesAllPreContactEventsAndIgnoresPostContactAndOtherBalls() {
        let left = rail(0, .init(0, 0, 1)), right = rail(2, .init(0, 0, -1))
        let near = rail(5, .init(-1, 0, 0))
        let jaw = rail(8, .init(-1, 0, 0))
        XCTAssertEqual(KickRouteQuality.rejection(events: [left, jaw, hit]), .pocketCushion)
        XCTAssertEqual(KickRouteQuality.rejection(events: [jaw, left, hit]), .pocketCushion)
        XCTAssertEqual(KickRouteQuality.rejection(events: [left, right, left, hit]), .consecutiveParallelRails)
        XCTAssertEqual(KickRouteQuality.rejection(events: [left, right, hit]), .consecutiveParallelRails)
        XCTAssertNil(KickRouteQuality.rejection(events: [left, near, hit, jaw, left, right]))
        XCTAssertNil(KickRouteQuality.rejection(events: [rail(8, .init(1, 0, 0), ball: "obstacle"), left, hit]))
        XCTAssertNil(KickRouteQuality.rejection(events: [left, left, near, hit]))
    }

    func testRealOldCandidatesAreRejectedWithExplicitReasons() {
        let surface = BTTablePhysics.surfaceY, y = surface + BallPhysics.radius
        var rejected: [String: Int] = [:]
        for (cue, target) in [(SCNVector3(-0.5, y, -0.2), SCNVector3(0.4, y, 0.25)),
                              (SCNVector3(0.70, y, 0.28), SCNVector3(-0.57, y, -0.19))] {
            for spin: Float in [-0.3, 0, 0.3] {
                let input = ShotInput(cueBall: cue, targetBall: target, pocketIndex: 0,
                    velocity: 3.6, spinX: spin, spinY: 0, surfaceY: surface)
                let old = FrozenBankQualityPredictor20261102.predictKickAll(input, includePresentation: false)
                for (rails, prediction) in old {
                    if let reason = KickRouteQuality.rejection(events: prediction.events) {
                        rejected[reason.rawValue, default: 0] += 1
                        XCTAssertTrue(prediction.hasFinalTableState && !prediction.cuePocketed
                            && ShotPredictor.kickContactInfo(events: prediction.events).contacted,
                            "Physical target contact is distinct from legal/recommendable kick success")
                        XCTAssertNil(BankKickSolvePipeline.kickSolution(input: input,
                            seedRails: rails, prediction: prediction, measureRobustness: false))
                    }
                }
            }
        }
        XCTAssertGreaterThan(rejected["pocketCushion", default: 0], 0)
        XCTAssertGreaterThan(rejected["consecutiveParallelRails", default: 0], 0)
        print("KICK_QUALITY_OLD_REJECTIONS \(rejected)")
    }

    func testRealCatalogsAreCleanAndKeepNormalRoutesAcrossMirrors() throws {
        let surface = BTTablePhysics.surfaceY, y = surface + BallPhysics.radius
        var total = 0
        for sx: Float in [-1, 1] {
            for sz: Float in [-1, 1] {
                let cue = SCNVector3(-0.5 * sx, y, -0.2 * sz)
                let target = SCNVector3(0.4 * sx, y, 0.25 * sz)
                let solutions = BankKickSolvePipeline.solveKick(cue: cue, target: target,
                    surfaceY: surface, power: 3.6, limit: nil)
                XCTAssertFalse(solutions.isEmpty)
                for sol in solutions {
                    XCTAssertTrue(sol.prediction.hasFinalTableState)
                    XCTAssertTrue(BankKickValidity.kick(sol.prediction))
                    XCTAssertNil(KickRouteQuality.rejection(events: sol.prediction.events))
                    // Independent wall-axis check against actual route metadata.
                    let walls = sol.rails
                    for i in walls.indices where i + 1 < walls.count {
                        let long: Set<DiamondSystemCalculator.Rail> = [.left, .right]
                        XCTAssertFalse(walls[i] != walls[i + 1]
                            && long.contains(walls[i]) == long.contains(walls[i + 1]))
                    }
                }
                total += solutions.count
            }
        }
        print("KICK_QUALITY_CATALOG_ACCEPTED \(total)")
    }
}

@MainActor
final class PlanningAutomaticSolveTests: XCTestCase {
    private func idle(_ busy: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(90)
        while busy() && Date() < deadline { try await Task.sleep(for: .milliseconds(30)) }
        XCTAssertFalse(busy())
    }

    func testPlanThreeP01TablePanOnlyEditsPreparedBreakAim() async throws {
        let vm = PlanThreeViewModel()
        vm.setupScene()
        defer { vm.stopForDismissal() }
        vm.uiTestConfigure("threeBallDimmed")
        // The completed draw schedules a solve. Break entry is only legal after
        // that solve settles, just as it is through the production action.
        try await idle { vm.isComputing }
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = CGSize(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        let roles = [vm.ball1Key, vm.ball2Key, vm.ball3Key]
        let pockets = [vm.pocket1Index, vm.pocket2Index]
        let solutions = vm.solutions.count
        let tool = vm.activeTool
        XCTAssertFalse(vm.canNudgeP01BreakAim)
        vm.nudgeP01BreakAim(byDegrees: 8)
        XCTAssertEqual([vm.ball1Key, vm.ball2Key, vm.ball3Key], roles)
        XCTAssertEqual([vm.pocket1Index, vm.pocket2Index], pockets)
        XCTAssertEqual(vm.solutions.count, solutions)
        XCTAssertEqual(vm.activeTool, tool)
        XCTAssertFalse(vm.isComputing)

        vm.startBreakFlow(game: .chineseEightBall, seed: 52)
        let runner = try XCTUnwrap(vm.breakRunner)
        XCTAssertTrue(vm.requestPlayerView(.thirdPerson, animated: false))
        XCTAssertFalse(vm.canNudgeP01BreakAim)
        let beforeWheel = try XCTUnwrap(runner.aimDir)
        vm.nudgeP01BreakAim(byDegrees: 4)
        let afterWheel = try XCTUnwrap(runner.aimDir)
        XCTAssertNotEqual(SIMD2(beforeWheel.x, beforeWheel.z), SIMD2(afterWheel.x, afterWheel.z))
        XCTAssertEqual(rig.p01Snapshot?.shot.aim.z ?? .nan, afterWheel.z, accuracy: 0.0001)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        let firstAim = try XCTUnwrap(runner.aimDir)
        XCTAssertTrue(vm.canNudgeP01BreakAim)
        vm.nudgeP01BreakAim(byDegrees: 8)
        let adjusted = try XCTUnwrap(runner.aimDir)
        XCTAssertNotEqual(SIMD2(firstAim.x, firstAim.z), SIMD2(adjusted.x, adjusted.z))
        XCTAssertEqual(rig.p01Snapshot?.shot.aim.z ?? .nan, adjusted.z, accuracy: 0.0001)
        XCTAssertEqual(runner.phase, .racked)
        XCTAssertNil(runner.lastBreakSpin)
    }

    func testSiluDrawCompletionClearDragAndPersistentPocket() async throws {
        let vm = SiluTrainerViewModel(); vm.setupScene()
        defer { vm.stopForDismissal() }
        vm.loadBoard(.init(onTable: [PositionPlayBall.cueKey: .init(x: 0.5, y: 0.36),
                                    "_1": .init(x: 0.5, y: 0.16)]))
        vm.selectPocket(at: 4)
        XCTAssertFalse(vm.isComputing)
        XCTAssertFalse(vm.hasSolutions)
        XCTAssertEqual(vm.activeTool, .region)
        let start = CanvasPoint(x: 0.02, y: 0.02), end = CanvasPoint(x: 0.98, y: 0.48)
        vm.toolDrag(startNormalized: start, currentNormalized: end, ended: false)
        XCTAssertFalse(vm.isComputing)
        XCTAssertFalse(vm.canStrike)
        vm.toolDrag(startNormalized: start, currentNormalized: end, ended: true)
        XCTAssertTrue(vm.isComputing)
        try await idle { vm.isComputing }
        XCTAssertTrue(vm.hasSolutions)
        XCTAssertTrue(vm.canStrike)
        let marker = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "pocketMarker_4", recursively: true) as? PocketLeatherMarker)
        try await Task.sleep(for: .seconds(4))
        XCTAssertEqual(marker.style, .practiceCurrent)
        XCTAssertFalse(vm.draggableBalls.isEmpty)
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        vm.dragBegan(node: cue)
        XCTAssertFalse(vm.canStrike)
        XCTAssertFalse(vm.hasSolutions)
        vm.dragEnded(node: cue)
        XCTAssertTrue(vm.isComputing)
        vm.clearConstraint()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertFalse(vm.isComputing)
        XCTAssertFalse(vm.hasSolutions)
        XCTAssertFalse(vm.hasConstraint)
        XCTAssertEqual(marker.style, .practiceCurrent)
    }

    func testPlanIncompleteStrikeUsesExistingHintAndCompletedPlanAutoSolves() async throws {
        let vm = PlanThreeViewModel(); vm.setupScene()
        defer { vm.stopForDismissal() }
        vm.loadBoard(.init(onTable: [PositionPlayBall.cueKey: .init(x: 0.24, y: 0.30),
            "_1": .init(x: 0.52, y: 0.16), "_2": .init(x: 0.70, y: 0.34),
            "_3": .init(x: 0.86, y: 0.16)]))
        XCTAssertEqual(vm.primaryActionTitle, "击球")
        vm.requestPrimaryAction()
        XCTAssertEqual(vm.statusText, vm.missingSelection)
        XCTAssertFalse(vm.isPlaying)
        XCTAssertFalse(vm.isComputing)
        vm.selectPaletteBall("_1"); vm.selectPocket(at: 1)
        vm.selectPaletteBall("_2"); vm.selectPocket(at: 3)
        XCTAssertNotNil(vm.missingSelection)
        XCTAssertFalse(vm.isComputing)
        vm.requestPrimaryAction()
        XCTAssertEqual(vm.statusText, vm.missingSelection)
        vm.selectPaletteBall("_3")
        XCTAssertNil(vm.missingSelection)
        XCTAssertTrue(vm.isComputing)
        vm.stopForDismissal()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertFalse(vm.hasSolutions)
        XCTAssertFalse(vm.isComputing)
    }

    func testPlanLastBallAutomaticallySolvesAndBackRevokesIt() async throws {
        let vm = PlanThreeViewModel(); vm.setupScene()
        defer { vm.stopForDismissal() }
        vm.uiTestConfigure("oneBall")
        XCTAssertTrue(vm.isComputing)
        try await idle { vm.isComputing }
        XCTAssertTrue(vm.canStrike)
        XCTAssertTrue(vm.hasSolutions)
        XCTAssertEqual(vm.primaryActionTitle, "击球")
        vm.goToPreviousStep()
        XCTAssertFalse(vm.hasSolutions)
        XCTAssertFalse(vm.isComputing)
        vm.requestPrimaryAction()
        XCTAssertFalse(vm.isPlaying)
        XCTAssertEqual(vm.statusText, vm.missingSelection)
    }
}

extension V79ToolCameraTests {
    private func bankKick2D(_ vm: any SolverStageHosting, free: Bool) async throws {
        let power = CushionReflectionSettings.power
        defer { vm.stopForDismissal(); CushionReflectionSettings.power = power }
        vm.setupScene(); vm.reflectionPower = 3.6
        if free { vm.toggleMode() }
        try await waitUntil { free ? vm.canFreeStrike : vm.canStrike }
        try await verifyV79Formal2DPlayback(vm, strike: {
            if free { vm.freeStrike() } else { vm.strike() }
        }, playing: { vm.isPlaying }, settled: { !vm.isPlaying })
    }
    func testBankSolveFormal2D() async throws { try await bankKick2D(BankShotViewModel(), free: false) }
    func testBankFreeFormal2D() async throws { try await bankKick2D(BankShotViewModel(), free: true) }
    func testDiamondSolveFormal2D() async throws { try await bankKick2D(DiamondSystemViewModel(), free: false) }
    func testDiamondFreeFormal2D() async throws { try await bankKick2D(DiamondSystemViewModel(), free: true) }
    func testSiluFormal2D() async throws {
        let vm = prepareSilu(); defer { vm.stopForDismissal() }
        drawRegion(vm); try await waitUntil { vm.canStrike }
        try await verifyV79Formal2DPlayback(vm, strike: vm.play,
            playing: { vm.isPlaying }, settled: { !vm.isPlaying })
    }
    func testPlanThreeFormal2D() async throws {
        let vm = PlanThreeViewModel(); vm.setupScene(); defer { vm.stopForDismissal() }
        vm.uiTestConfigure("threeBall"); try await waitUntil { vm.canStrike }
        try await verifyV79Formal2DPlayback(vm, strike: vm.play,
            playing: { vm.isPlaying }, settled: { !vm.isPlaying })
    }

    func testSiluPureViewCancelledConstraintAndLateSolveRespectManualChoice() async throws {
        let vm = prepareSilu(); defer { vm.stopForDismissal() }
        drawRegion(vm); try await waitUntil { vm.canStrike }
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        vm.beginTemporaryTopDown(); XCTAssertTrue(vm.temporaryTopDownActive)
        vm.endTemporaryTopDown()
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(rig.playerView, .firstPerson, "Pure viewing must preserve the original person")
        let original = vm.teachingCameraDecisionInput
        vm.beginTemporaryTopDown()
        vm.toolDrag(startNormalized: .init(x: 0.1, y: 0.1), currentNormalized: .init(x: 0.3, y: 0.3), ended: false)
        vm.cancelConstraintDrag(); vm.endTemporaryTopDown()
        XCTAssertEqual(vm.teachingCameraDecisionInput, original)
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(rig.playerView, .firstPerson)
        try await waitUntil { !vm.isComputing }
        vm.toolDrag(startNormalized: .init(x: 0.04, y: 0.04), currentNormalized: .init(x: 0.94, y: 0.46), ended: true)
        XCTAssertNotNil(vm.teachingCameraDecision?.pending)
        XCTAssertTrue(rig.observeWholeTable())
        XCTAssertNil(vm.teachingCameraDecision?.pending)
        try await waitUntil { !vm.isComputing }
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(rig.p01Snapshot?.state.view, .overview, "A late solution cannot override subsequent manual observation")
        vm.selectSolution(at: 0)
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(rig.playerView, .thirdPerson, "An explicit solution choice is a new valid decision")
    }

    func testDiamondPureViewAndSuspensionCancelPendingDecision() async throws {
        let vm = DiamondSystemViewModel(); vm.setupScene(); vm.toggleMode()
        defer { vm.stopForDismissal() }
        try await waitUntil { vm.canFreeStrike }
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        vm.beginTemporaryTopDown(); vm.endTemporaryTopDown()
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(rig.playerView, .firstPerson)
        vm.beginTemporaryTopDown()
        let node = try XCTUnwrap(vm.targetNode), old = node.position
        vm.dragBegan(node: node); vm.handleDrag(node: node, to: .init(old.x + 0.12, old.y, old.z)); vm.dragEnded(node: node)
        vm.stopForDismissal(); vm.resumeTeachingActivity()
        try await waitUntil { vm.canFreeStrike }
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertFalse(vm.temporaryTopDownActive)
        XCTAssertNil(vm.teachingCameraDecision?.pending)
        XCTAssertEqual(rig.playerView, .firstPerson, "Dismissal cancels an unsubmitted temporary edit")
    }
}

extension V79ToolCameraTests {
    func testRememberedSiluSolutionDoesNotCreateCameraDecision() async throws {
        let vm = prepareSilu(); defer { vm.stopForDismissal() }
        drawRegion(vm); try await waitUntil { vm.canStrike }
        let saved = try XCTUnwrap(vm.savedBoard)
        XCTAssertNotNil(saved.input)
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        vm.setCameraMode(.perspective3D); XCTAssertTrue(rig.observeWholeTable())
        let submissions = vm.teachingCameraDecision?.submissionCount
        try vm.restoreSavedBoard(saved)
        try await waitUntil { vm.canStrike }
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(vm.teachingCameraDecision?.submissionCount, submissions)
        XCTAssertEqual(rig.p01Snapshot?.state.view, .overview)
        XCTAssertEqual(vm.selectedTargetKey, "_1"); XCTAssertEqual(vm.selectedPocketIndex, 4)
    }
    func testRememberedPlanSolutionDoesNotCreateCameraDecision() async throws {
        let vm = PlanThreeViewModel(); vm.setupScene(); defer { vm.stopForDismissal() }
        vm.uiTestConfigure("threeBall"); try await waitUntil { vm.canStrike }
        let saved = try XCTUnwrap(vm.savedBoard)
        XCTAssertNotNil(saved.input)
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        vm.setCameraMode(.perspective3D); XCTAssertTrue(rig.observeWholeTable())
        let submissions = vm.teachingCameraDecision?.submissionCount
        try vm.restoreSavedBoard(saved)
        try await waitUntil { vm.canStrike }
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(vm.teachingCameraDecision?.submissionCount, submissions)
        XCTAssertEqual(rig.p01Snapshot?.state.view, .overview)
        XCTAssertEqual(vm.selectedTargetKey, "_1")
    }
}

extension V79ToolCameraTests {
    func testBankTwoCushionSolveWaitsUntilPocket() async throws {
        let vm = BankShotViewModel()
        let power = CushionReflectionSettings.power
        defer { vm.stopForDismissal(); CushionReflectionSettings.power = power }
        vm.setupScene()
        let y = vm.scene.surfaceY + BallPhysics.radius
        // Establish a reachable tool catalog using a bounded set of real board inputs.
        // Camera assertions remain independent of which physically valid route is found.
        let layouts: [(String, Float, Float, Float, Float)] = [
            ("typical", -0.5, -0.2, 0.1, 0.1),
            ("middle", -0.5, -0.2, 0.4, 0.25),
            ("long", -0.9, -0.4, 0.6, 0.3)]
        var catalogRows: [String] = []
        search: for (name, cx, cz, tx, tz) in layouts {
            for speed in [3.6, 4.8] {
                for pocket in [1, 4, 0, 2, 3, 5] {
                    vm.selectCushions(nil)
                    for (node, position) in [(try XCTUnwrap(vm.scene.cueBallNode), SCNVector3(cx, y, cz)),
                                             (try XCTUnwrap(vm.targetNode), SCNVector3(tx, y, tz))] {
                        vm.dragBegan(node: node); vm.handleDrag(node: node, to: position); vm.dragEnded(node: node)
                        XCTAssertEqual(node.position.x, position.x, accuracy: 0.00001)
                        XCTAssertEqual(node.position.z, position.z, accuracy: 0.00001)
                    }
                    vm.reflectionPower = speed; vm.selectPocket(pocket)
                    try await waitUntil { vm.hasAttemptedSolve && !vm.isSolving }
                    var routes: [String] = []
                    for index in 0..<vm.solutionCount {
                        vm.selectSolution(at: index)
                        if let solution = vm.currentSolution {
                            routes.append("\(solution.cushions):\(solution.railSequenceText):\(solution.prediction.hasFinalTableState)")
                        }
                    }
                    vm.selectCushions(2)
                    let row = "\(name) cue=\(cx),\(cz) target=\(tx),\(tz) pocket=\(vm.selectedPocket) power=\(vm.reflectionPower) routes=\(routes) twoCount=\(vm.solutionCount) canStrike=\(vm.canStrike)"
                    catalogRows.append(row); print("V79_BANK_TOOL_CATALOG", row)
                    if vm.canStrike { break search }
                }
            }
        }
        let attachment = XCTAttachment(string: catalogRows.joined(separator: "\n"))
        attachment.name = "v79-real-bank-two-rail-catalog"; attachment.lifetime = .keepAlways; add(attachment)
        XCTAssertTrue(vm.canStrike, "Bounded real tool inputs must expose a two-cushion solution: \(catalogRows)")
        let prediction = try XCTUnwrap(vm.currentSolution?.prediction)
        let expected = try XCTUnwrap(prediction.ordinaryShotCameraPlan)
        XCTAssertEqual(expected.reason, .targetPocket)
        let rails = prediction.events.filter {
            if case .ballCushion(let ball) = $0.kind { return ball == ShotInput.targetBallName && $0.time < expected.time }
            return false
        }
        XCTAssertGreaterThanOrEqual(rails.count, 2)
        let actual = try await verifyV79OrdinaryPlayback(vm, strike: vm.strike, settled: { !vm.isPlaying })
        XCTAssertEqual(actual, expected)
        XCTAssertTrue(vm.canUndoSolve)
    }
}

/// Exercise the real stroke, a manual rolling point and the page's own undo path.
@MainActor
func verifyClothStroke(_ host: any TeachingCameraHost, strike: () -> Void,
                       settled: () -> Bool, advances: Bool = false, startInCloth: Bool = true,
                       undo: () async throws -> Void) async throws {
    let rig = try XCTUnwrap(host.scene.cameraRig)
    rig.viewportSize = .init(width: 874, height: 402)
    host.setCameraMode(.perspective3D)
    let view = SCNView(frame: CGRect(x: 0, y: 0, width: 874, height: 402))
    view.scene = host.scene
    view.pointOfView = host.scene.cameraNode
    view.isPlaying = true
    let windowScene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
    let previous = windowScene.windows.first { $0.isKeyWindow }
    let window = UIWindow(windowScene: windowScene)
    let controller = UIViewController()
    controller.view = view
    window.rootViewController = controller
    window.makeKeyAndVisible()
    defer { view.isPlaying = false; window.isHidden = true; previous?.makeKey() }
    XCTAssertTrue(host.requestPlayerView(.thirdPerson, animated: false))
    host.cameraTransitionBusy = false
    let y = host.scene.surfaceY
    if startInCloth {
        XCTAssertTrue(rig.observeCloth(at: SCNVector3(0.4, y, 0.3), animated: false))
    }
    rig.handlePinch(scale: 1.3)
    let a = try XCTUnwrap(rig.p01Snapshot)
    strike()
    let deadline = Date().addingTimeInterval(45)
    var b: P01CameraMotion.Pose?
    while !settled(), Date() < deadline {
        rig.update(deltaTime: 0.01)
        guard rig.p01Snapshot?.pose == (b ?? a.pose) else { return XCTFail("Unexpected camera motion before rest") }
        if b == nil, rig.p01RollingShot != nil {
            XCTAssertTrue(rig.observeCloth(at: SCNVector3(-0.7, y, -0.24), animated: false))
            rig.handlePinch(scale: 0.7)
            b = rig.p01Snapshot?.pose
        }
        try await Task.sleep(for: .milliseconds(10))
    }
    XCTAssertTrue(settled())
    XCTAssertNotNil(b)
    if advances {
        XCTAssertFalse(rig.observesCloth)
        XCTAssertEqual(rig.playerView, .thirdPerson)
    } else {
        XCTAssertEqual(rig.p01Snapshot?.pose, b)
    }
    XCTAssertEqual(rig.ordinaryShotCameraRequestCount, 0)
    try await undo()
    XCTAssertEqual(rig.p01Snapshot?.pose, a.pose)
    XCTAssertEqual(rig.p01Snapshot?.state.cloth, a.state.cloth)
}
