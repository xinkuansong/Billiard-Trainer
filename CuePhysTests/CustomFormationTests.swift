import CoreText
import XCTest
import SceneKit
@testable import CuePhys

@MainActor
final class CustomFormationTests: XCTestCase {
    private var directory: URL!
    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("CustomFormationTests-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    func testFormationReadSaveAndConflictNoticesUseDisplayLanguage() throws {
        let cases: [(String, CueLanguage.Key)] = [
            ("练习进度无法读取，原文件已保留", .formationProgressRead),
            ("练习进度与球形不符", .formationProgressMismatch),
            ("模板版本暂不支持，原文件已保留", .formationUnsupportedVersion),
            ("模板数据重复或游标无效，原文件已保留", .formationInvalidArchive),
            ("模板同步记录缺失，原文件已保留", .formationMissingSync),
            ("模板同步记录无效，原文件已保留", .formationInvalidSync),
            ("待同步操作无效，原文件已保留", .formationInvalidPending),
            ("其他设备也修改或删除了此球形，已将当前修改保留为副本", .formationChangedElsewhere),
            ("原球形已删除，当前修改已保存为副本", .formationDeletedElsewhere),
            ("其他设备也修改了此球形，已保留两个版本", .formationBothVersions),
            ("其他设备已更新此球形，如需删除请再次操作", .formationRetryDelete),
            ("模板名称最多120字", .formationNameLimit),
            ("同步球形超过旧版25颗目标球上限", .formationLegacyLimit),
            ("最多256条辅助线和512个端点", .formationGuideLimit),
            ("球形数据超过256KB", .formationDataLimit),
        ]
        for language in CueLanguage.allCases {
            for (raw, key) in cases {
                XCTAssertEqual(language.formationNotice(raw), language.text(key))
                XCTAssertEqual(CueLanguage.simplified.formationNotice(raw), raw)
                #if DEBUG
                if language != .simplified { XCTAssertNotEqual(language.formationNotice(raw), raw) }
                #endif
            }
            XCTAssertEqual(language.formationNotice("my note · 原句"), "my note · 原句")
        }

        let library = CustomFormationLibrary(ownerKey: "guest:notice", directory: directory)
        var tooLong = template()
        tooLong.name = String(repeating: "x", count: 121)
        XCTAssertFalse(library.save(tooLong))
        let raw = try XCTUnwrap(library.error)
        XCTAssertEqual(raw, "模板名称最多120字")
        for language in CueLanguage.allCases {
            XCTAssertEqual(language.formationNotice(raw), language.text(.formationNameLimit))
        }
    }

    private func template() -> CustomFormationTemplate {
        let keys = (1...3).map { PositionPlayBall.instanceKey(number: $0) }
        var board = [PositionPlayBall.cueKey: CanvasPoint(x: 0.25, y: 0.35)]
        for (i, key) in keys.enumerated() { board[key] = CanvasPoint(x: 0.35 + Double(i) * 0.12, y: 0.25) }
        return .init(name: "三颗不同号球", ballKeys: keys, board: .init(onTable: board))
    }

    func testPhotoFormationPreservesNumbersAndPositionsAfterReopening() throws {
        let board = BoardSnapshot(onTable: [
            "cueBall": CanvasPoint(x: 0.2, y: 0.3),
            "_12": CanvasPoint(x: 0.84, y: 0.42),
            "_3": CanvasPoint(x: 0.51, y: 0.11)
        ])
        let template = try CustomFormationTemplate.fromPhoto(board, name: "  照片复盘  ")
        let library = CustomFormationLibrary(ownerKey: "guest:photo", directory: directory)
        XCTAssertTrue(library.save(template), library.error ?? "")
        let reopened = try XCTUnwrap(CustomFormationLibrary(ownerKey: "guest:photo", directory: directory).selected)
        XCTAssertEqual(reopened.name, "照片复盘")
        XCTAssertEqual(reopened.ballKeys.compactMap(PositionPlayBall.number), [3, 12])
        XCTAssertTrue(reopened.ballKeys.allSatisfy(PositionPlayBall.isInstance))
        XCTAssertEqual(reopened.board.onTable.count, 3)
        for (key, point) in reopened.board.onTable {
            let source = PositionPlayBall.number(for: key).map { "_\($0)" } ?? PositionPlayBall.cueKey
            XCTAssertEqual(board.onTable[source]?.x, point.x)
            XCTAssertEqual(board.onTable[source]?.y, point.y)
        }
    }

    private func practice(_ template: CustomFormationTemplate, owner: String = "guest:progress") throws -> CustomFormationSession {
        let library = CustomFormationLibrary(ownerKey: owner, directory: directory)
        let session = try XCTUnwrap(library.practiceSession(for: template), library.error ?? "")
        session.vm.setupScene(loadsDefaultLayout: false)
        session.setup()
        return session
    }

    func testPracticeProgressRestoresBoardAndInputAcrossLibraryInstances() throws {
        let value = template()
        let session = try practice(value)
        session.vm.removeFromTable(value.ballKeys[0])
        session.vm.velocity = 2.7
        session.vm.spinX = 0.15
        session.vm.setPreferredAimMode(.free)
        session.vm.nudgeFreeAim(byDegrees: 27)
        let before = session.vm.currentSnapshot()
        let input = session.vm.trainingInput
        session.finishPractice()
        let restored = try practice(value)
        defer { restored.finishPractice() }
        XCTAssertEqual(Set(restored.vm.onTableKeys), Set(before.onTable.keys))
        for (key, point) in before.onTable {
            XCTAssertEqual(try XCTUnwrap(restored.vm.currentSnapshot().onTable[key]).x, point.x, accuracy: 1e-6)
            XCTAssertEqual(try XCTUnwrap(restored.vm.currentSnapshot().onTable[key]).y, point.y, accuracy: 1e-6)
        }
        XCTAssertEqual(restored.vm.velocity, input.velocity)
        XCTAssertEqual(restored.vm.spinX, input.spinX)
        XCTAssertEqual(restored.vm.preferredAimMode, .free)
        XCTAssertEqual(restored.vm.aimMode, .free)
        XCTAssertEqual(restored.vm.selectedTargetKey, input.target)
        XCTAssertEqual(restored.vm.selectedPocketIndex, input.pocket)
        XCTAssertEqual(restored.vm.trainingInput.direction, input.direction)
        XCTAssertEqual(value.board.onTable.count, 4)
    }

    func testProgressIsIndependentPerTemplateAndOwnerAndSurvivesRename() throws {
        let value = template(), second = template()
        let session = try practice(value)
        session.vm.removeFromTable(value.ballKeys[0]); session.finishPractice()
        for (layout, owner) in [(second, "guest:progress"), (value, "account:other")] {
            let fresh = try practice(layout, owner: owner)
            XCTAssertEqual(fresh.vm.onTableKeys.count, 4); fresh.finishPractice()
        }
        var renamed = value; renamed.name = "新名字"; renamed.updatedAt = Date()
        let restored = try practice(renamed)
        XCTAssertEqual(restored.vm.onTableKeys.count, 3); restored.finishPractice()
    }

    func testPracticeResumeKeepsManualBallAndPocketWithV9Enabled() throws {
        let value = template()
        let session = try practice(value)
        let vm = session.vm
        let manualTarget = try XCTUnwrap(value.ballKeys.first { $0 != vm.selectedTargetKey })
        XCTAssertTrue(vm.selectTarget(key: manualTarget))
        vm.selectPocket(at: 4)
        XCTAssertEqual(vm.selectedPocketIndex, 4)
        session.finishPractice()

        let resumed = try practice(value)
        defer { resumed.finishPractice() }
        XCTAssertTrue(resumed.vm.usesAttackRecommendations)
        let vmAfterResume = resumed.vm
        vmAfterResume.enablePlayerCameraControls(policy: .p01Replayable)
        let rig = try XCTUnwrap(vmAfterResume.scene.cameraRig)
        rig.viewportSize = CGSize(width: 874, height: 402)
        let restoredBoard = vmAfterResume.currentSnapshot().onTable.mapValues { SIMD2($0.x, $0.y) }
        ShotPlayCamera.setMode(.perspective3D, on: vmAfterResume)
        XCTAssertTrue(vmAfterResume.requestPlayerView(.firstPerson, animated: false))
        XCTAssertTrue(vmAfterResume.requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true))
        XCTAssertEqual(vmAfterResume.currentSnapshot().onTable.mapValues { SIMD2($0.x, $0.y) }, restoredBoard)
        XCTAssertEqual(resumed.vm.selectedTargetKey, manualTarget)
        XCTAssertEqual(resumed.vm.selectedPocketIndex, 4)
        resumed.vm.refreshLegalAimSelection()
        XCTAssertEqual(resumed.vm.selectedTargetKey, manualTarget)
        XCTAssertEqual(resumed.vm.selectedPocketIndex, 4)
    }

    func testProgressSaveFailureKeepsCurrentBoardAndRetriesBeforeExit() throws {
        let value=template()
        let repo=CustomFormationRepository(ownerKey:"guest:progress",directory:directory)
        let store=CustomFormationProgressStore(repository:repo)
        try Data("blocked directory".utf8).write(to:store.directory)
        let session=CustomFormationSession(template:value,editing:false,progress:nil,progressStore:store)
        session.vm.setupScene(loadsDefaultLayout:false);session.setup()
        session.vm.removeFromTable(value.ballKeys[0])
        let before=session.vm.currentSnapshot().onTable.mapValues { SIMD2($0.x,$0.y) }
        XCTAssertFalse(session.saveProgress());XCTAssertNotNil(session.progressSaveError)
        XCTAssertFalse(session.finishPractice())
        XCTAssertEqual(session.vm.currentSnapshot().onTable.mapValues { SIMD2($0.x,$0.y) },before)
        try FileManager.default.removeItem(at:store.directory)
        XCTAssertTrue(session.saveProgress());XCTAssertNil(session.progressSaveError)
        let restored=try XCTUnwrap(store.load(for:value))
        XCTAssertEqual(restored.board.onTable.mapValues { SIMD2($0.x,$0.y) },before)
        XCTAssertTrue(session.finishPractice())
    }

    func testChangedLayoutAndCopiedTemplateDoNotRestoreStaleProgress() throws {
        let value = template()
        let session = try practice(value)
        session.vm.removeFromTable(value.ballKeys[0]); session.finishPractice()
        var edited = value
        edited.board.onTable[PositionPlayBall.cueKey] = .init(x: 0.2, y: 0.3)
        for layout in [value.copied(), edited] {
            let fresh = try practice(layout)
            XCTAssertEqual(fresh.vm.onTableKeys.count, 4); fresh.finishPractice()
        }
    }

    func testExistingRestartReplacesProgressAndCompletedPracticeStartsFresh() throws {
        let value = BuiltInCustomFormations.templates[0]
        let session = try practice(value)
        session.vm.removeFromTable(value.ballKeys[0]); session.saveProgress()
        session.reset(); session.finishPractice()
        let restored = try practice(value)
        XCTAssertEqual(restored.vm.onTableKeys.count, 16)
        for key in value.ballKeys { restored.vm.removeFromTable(key) }
        restored.finishPractice()
        let progress = CustomFormationProgressStore(repository: .init(ownerKey: "guest:progress", directory: directory))
        XCTAssertFalse(FileManager.default.fileExists(atPath: progress.url(for: value.id).path), "Completed working progress must be retired")
        let completed = try practice(value)
        XCTAssertEqual(completed.vm.onTableKeys.count, 16); completed.finishPractice()
    }

    func testDeleteClearsOnlyItsProgressAndEditorDoesNotOverwritePractice() throws {
        let value = template()
        let library = CustomFormationLibrary(ownerKey: "guest:progress", directory: directory)
        XCTAssertTrue(library.save(value))
        let session = try practice(value)
        session.vm.removeFromTable(value.ballKeys[0]); session.finishPractice()
        let editor = CustomFormationSession(template: value, editing: true)
        editor.vm.setupScene(loadsDefaultLayout: false); editor.setup(); editor.finishPractice()
        let store = CustomFormationProgressStore(repository: .init(ownerKey: "guest:progress", directory: directory))
        XCTAssertEqual(try store.load(for: value)?.board.onTable.count, 3)
        library.delete(value.id)
        XCTAssertNil(try store.load(for: value))
    }

    func testCorruptProgressIsReportedAndPreserved() throws {
        let value = template()
        let store = CustomFormationProgressStore(repository: .init(ownerKey: "guest:progress", directory: directory))
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        let corrupt = Data("broken progress".utf8)
        try corrupt.write(to: store.url(for: value.id))
        let library = CustomFormationLibrary(ownerKey: "guest:progress", directory: directory)
        XCTAssertNil(library.practiceSession(for: value)); XCTAssertNotNil(library.error)
        XCTAssertEqual(try Data(contentsOf: store.url(for: value.id)), corrupt)
    }

    func testBuiltInLayoutsHaveUniqueBallsClearanceAndExpectedShapes() throws {
        for template in BuiltInCustomFormations.templates {
            try template.validateForPractice()
            XCTAssertEqual(template.ballKeys.compactMap(PositionPlayBall.number), Array(1...15))
            let cue = try XCTUnwrap(template.board.onTable[PositionPlayBall.cueKey])
            XCTAssertEqual(cue.x, 0.5)
            XCTAssertEqual(cue.y, 0.25)
            let points = Array(template.board.onTable.values)
            let radius = Double(AngleSceneCalculator.ballRadius / AngleSceneCalculator.innerLength)
            for (i, p) in points.enumerated() {
                XCTAssertGreaterThanOrEqual(min(p.x, 1 - p.x, p.y, 0.5 - p.y), radius - 1e-8)
                for q in points.dropFirst(i + 1) {
                    XCTAssertGreaterThan(hypot(p.x - q.x, p.y - q.y), 2 * radius)
                }
            }
        }
        let four = BuiltInCustomFormations.templates[0]
        let groups = Dictionary(grouping: four.ballKeys.map { four.board.onTable[$0]! }) {
            "\($0.x > 0.5)-\($0.y > 0.25)"
        }
        XCTAssertEqual(groups.values.map(\.count).sorted(), [3, 4, 4, 4])
        let lShape = BuiltInCustomFormations.templates[1]
        let points = lShape.ballKeys.map { lShape.board.onTable[$0]! }
        XCTAssertEqual(points.filter { abs($0.x - 0.25) < 1e-8 }.count, 8)
        XCTAssertEqual(points.filter { abs($0.y - 0.25) < 1e-8 }.count, 8)
        let radius = Double(AngleSceneCalculator.ballRadius) / Double(AngleSceneCalculator.innerLength)
        XCTAssertEqual(0.5 - points[0].y, 2 * radius, accuracy: 1e-8)
        XCTAssertEqual(points[14].x, 2 * radius, accuracy: 1e-8)
        XCTAssertEqual(points[7].x, 0.25, accuracy: 1e-8)
        XCTAssertEqual(points[7].y, 0.25, accuracy: 1e-8)
        let spacing = hypot(points[1].x - points[0].x, points[1].y - points[0].y)
        for (a, b) in zip(points, points.dropFirst()) {
            XCTAssertEqual(hypot(b.x - a.x, b.y - a.y), spacing, accuracy: 1e-8)
        }
    }

    func test4443GroupsPreserveSpacingAndOneBallLongCushionGap() throws {
        let template = BuiltInCustomFormations.templates[0]
        let groups = Dictionary(grouping: template.ballKeys.map { template.board.onTable[$0]! }) { "\($0.x > 0.5)-\($0.y > 0.25)" }
        for group in groups.values {
            let ys = group.map(\.y).sorted(), upper = ys[0] < 0.25
            let edgeDistance = (upper ? ys[0] : 0.5 - ys.last!) * 2.54
            XCTAssertEqual(edgeDistance - 0.028575, 0.05715, accuracy: 1e-7)
            for (a,b) in zip(ys, ys.dropFirst()) { XCTAssertEqual((b-a)*2.54, 0.1143, accuracy: 1e-7) }
        }
    }

    func testNewPracticesAndRestartUseV9BallAndPocketRecommendation() throws {
        for layout in BuiltInCustomFormations.templates + [template()] {
            let session = CustomFormationSession(template: layout, editing: false)
            let vm = session.vm
            vm.setupScene(loadsDefaultLayout: false)
            vm.usesAutomaticPocketFallback = true
            defer { session.finishPractice() }
            session.setup()
            XCTAssertTrue(vm.usesAttackRecommendations)

            let cue = try XCTUnwrap(vm.scene.cueBallNode).position
            if BuiltInCustomFormations.contains(layout.id) {
                XCTAssertEqual(cue.x, 0, accuracy: 1e-6)
                XCTAssertEqual(cue.z, 0, accuracy: 1e-6)
            }
            // Separate throwing node extraction from tuple construction to avoid
            // an Xcode 26.2 type-checker recursion in the combined map closure.
            var balls: [(key: String, position: SCNVector3)] = []
            for key in layout.ballKeys {
                let node = try XCTUnwrap(vm.scene.allBallNodes[key])
                balls.append((key: key, position: node.position))
            }
            var assessment = DefenseAttackAssessment()
            assessment.usePrecomputedWindows = true
            let candidates = try balls.flatMap { ball in
                try DailyShotRecommendation.attackCandidates(cue: cue, target: ball.position,
                    targetKey: ball.key,
                    obstacles: balls.filter { $0.key != ball.key }.map(\.position),
                    surfaceY: vm.scene.surfaceY, assessment: &assessment)
            }
            let best = try XCTUnwrap(DailyShotRecommendation.best(candidates), layout.name)
            for restart in [false, true] {
                if restart { vm.nudgeFreeAim(byDegrees: 30); session.reset() }
                XCTAssertEqual(vm.preferredAimMode, .pocket, layout.name)
                XCTAssertEqual(vm.aimMode, .pocket, layout.name)
                XCTAssertEqual(vm.selectedTargetKey, best.targetKey, layout.name)
                XCTAssertEqual(vm.selectedPocketIndex, best.pocketIndex, layout.name)
            }
            vm.setPreferredAimMode(.free)
            session.reset()
            XCTAssertEqual(vm.preferredAimMode, .free)
            XCTAssertEqual(vm.aimMode, .free)
        }
    }

    func testBuiltInsStayReadOnlyAndCopiesUsePersonalArchive() throws {
        let library = CustomFormationLibrary(ownerKey: "guest:builtins", directory: directory)
        let personal = template()
        XCTAssertTrue(library.save(personal))
        for builtIn in BuiltInCustomFormations.templates {
            library.select(builtIn.id)
            library.reload()
            XCTAssertEqual(library.selected?.id, builtIn.id)
            XCTAssertEqual(library.archive.selectedID, personal.id)
            XCTAssertEqual(library.templates.count, 1)
            XCTAssertFalse(library.save(builtIn))
            library.delete(builtIn.id)
            XCTAssertEqual(library.selected?.name, builtIn.name)

            let session = CustomFormationSession(template: builtIn, editing: false)
            session.vm.setupScene(loadsDefaultLayout: false)
            defer { session.vm.cancelDailyAttempt() }
            session.setup()
            let saved = try session.templateForSaving()
            XCTAssertNotEqual(saved.id, builtIn.id)
            session.remove(builtIn.ballKeys[0], permanently: true)
            session.reset()
            XCTAssertEqual(session.vm.currentSnapshot().onTable.count, 16)
            XCTAssertEqual(builtIn.board.onTable.count, 16)
        }
        let builtIn = BuiltInCustomFormations.templates[1]
        library.duplicate(builtIn)
        let copy = try XCTUnwrap(library.selected)
        XCTAssertFalse(BuiltInCustomFormations.contains(copy.id))
        XCTAssertTrue(Set(copy.ballKeys).isDisjoint(with: builtIn.ballKeys))
        library.rename(copy, name: "我的L型")
        let reopened = CustomFormationLibrary(ownerKey: "guest:builtins", directory: directory)
        XCTAssertEqual(reopened.selected?.name, "我的L型")
        XCTAssertEqual(reopened.templates.count, 2)
        XCTAssertEqual(BuiltInCustomFormations.templates[1].name, "L型球形")
    }

    func testDistinctNumbersSurviveAtomicSaveReloadAndCopy() throws {
        let library = CustomFormationLibrary(ownerKey: "guest:test", directory: directory)
        let original = template()
        XCTAssertTrue(library.save(original))
        let reopened = CustomFormationLibrary(ownerKey: "guest:test", directory: directory)
        let loaded = try XCTUnwrap(reopened.selected)
        XCTAssertEqual(loaded.ballKeys, original.ballKeys)
        XCTAssertEqual(loaded.ballKeys.compactMap(PositionPlayBall.number), [1, 2, 3])
        XCTAssertEqual(loaded.board.onTable.count, 4)
        reopened.duplicate(loaded)
        let copy = try XCTUnwrap(reopened.selected)
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertTrue(Set(copy.ballKeys).isDisjoint(with: original.ballKeys))
        reopened.delete(copy.id)
        XCTAssertEqual(reopened.templates.map(\.id), [original.id])
        XCTAssertNil(reopened.selected)
    }

    func testOwnerIsolationAndInvalidSavePreserveExistingTemplate() throws {
        let a = CustomFormationLibrary(ownerKey: "account:a", directory: directory)
        let b = CustomFormationLibrary(ownerKey: "account:b", directory: directory)
        let original = template(); XCTAssertTrue(a.save(original)); XCTAssertTrue(b.templates.isEmpty)
        var invalid = original; invalid.name = "  "
        XCTAssertFalse(a.save(invalid)); XCTAssertNotNil(a.error)
        let loaded = CustomFormationLibrary(ownerKey: "account:a", directory: directory)
        XCTAssertEqual(loaded.selected?.name, original.name)
    }

    func testCorruptArchiveIsNotOverwritten() throws {
        let repository = CustomFormationRepository(ownerKey: "bad", directory: directory)
        let bytes = Data("not JSON".utf8); try bytes.write(to: repository.url)
        let library = CustomFormationLibrary(ownerKey: "bad", directory: directory)
        XCTAssertTrue(library.failedToLoad); XCTAssertFalse(library.save(template()))
        XCTAssertEqual(try Data(contentsOf: repository.url), bytes)
    }

    func testRejectsDuplicateIdentityMissingCueAndInvalidCoordinates() throws {
        var value = template(); value.ballKeys[1] = value.ballKeys[0]
        XCTAssertThrowsError(try value.validated())
        value = template(); value.board.onTable.removeValue(forKey: PositionPlayBall.cueKey)
        XCTAssertThrowsError(try value.validated())
        value = template(); value.board.onTable[value.ballKeys[0]] = CanvasPoint(x: .nan, y: 0.2)
        XCTAssertThrowsError(try value.validated())
        for n in 1...15 { XCTAssertEqual(PositionPlayBall.number(for: "_\(n)"), n) }
        XCTAssertFalse(PositionPlayBall.isInstance("_1@bad"))
        XCTAssertNil(PositionPlayBall.number(for: "_16"))
    }

    func testInstancesRemainIndependentThroughRemovalReturnResetAndTrial() throws {
        let original = template()
        let session = CustomFormationSession(template: original, editing: false)
        session.vm.setupScene(loadsDefaultLayout: false); session.setup()
        defer { session.vm.cancelDailyAttempt() }
        XCTAssertEqual(Set(session.vm.onTableKeys), Set(original.ballKeys + [PositionPlayBall.cueKey]))
        let first = original.ballKeys[0], second = original.ballKeys[1]
        let firstNode = try XCTUnwrap(session.vm.scene.allBallNodes[first])
        let secondNode = try XCTUnwrap(session.vm.scene.allBallNodes[second])
        XCTAssertFalse(firstNode === secondNode)
        let secondPosition = secondNode.position
        session.remove(first)
        XCTAssertFalse(session.vm.onTableKeys.contains(first)); XCTAssertTrue(session.keys.contains(first))
        session.place(first, world: SCNVector3(0.5, session.vm.scene.surfaceY, -0.3))
        XCTAssertEqual(session.keys.count, 3)
        XCTAssertEqual(secondNode.position.x, secondPosition.x)
        XCTAssertEqual(secondNode.position.z, secondPosition.z)
        session.reset()
        XCTAssertEqual(try XCTUnwrap(session.vm.currentSnapshot().onTable[first]).x,
                       try XCTUnwrap(original.board.onTable[first]).x, accuracy: 0.000001)

        let editor = CustomFormationSession(template: original, editing: true)
        editor.vm.setupScene(loadsDefaultLayout: false); editor.setup()
        defer { editor.vm.cancelDailyAttempt() }
        editor.remove(first)
        XCTAssertEqual(editor.keys.count, 2)
        editor.undoEdit()
        XCTAssertEqual(editor.keys, original.ballKeys)
        editor.redoEdit()
        XCTAssertEqual(editor.keys.count, 2)
        XCTAssertFalse(editor.vm.canReplay)
        XCTAssertEqual(original.board.onTable.count, 4)
    }

    func testLineIncludesEndpointsAndSingleBallMidpoint() throws {
        let a = SCNVector3(-0.6,0,0), b = SCNVector3(0.6,0,0)
        for count in [1,2,3,16] {
            let line = try XCTUnwrap(FormationGeometry.line(a:a,b:b,count:count))
            XCTAssertEqual(line.count,count)
            XCTAssertEqual(line.first!.x,count == 1 ? 0 : a.x,accuracy:1e-6)
            XCTAssertEqual(line.last!.x,count == 1 ? 0 : b.x,accuracy:1e-6)
            for pair in zip(line,line.dropFirst()) { XCTAssertGreaterThanOrEqual(pair.1.x-pair.0.x,2*BallPhysics.radius-1e-6) }
        }
        XCTAssertNil(FormationGeometry.line(a:a,b:b,count:Int.max))
    }

    func testMeasurementAnglesAndDegenerateInput() {
        let o = SCNVector3Zero
        XCTAssertEqual(FormationGeometry.angle(SCNVector3(1,0,0),vertex:o,SCNVector3(0,0,1))!,90,accuracy:1e-6)
        XCTAssertEqual(FormationGeometry.angle(SCNVector3(1,0,0),vertex:o,SCNVector3(1,0,1))!,45,accuracy:1e-6)
        XCTAssertEqual(FormationGeometry.angle(SCNVector3(1,0,0),vertex:o,SCNVector3(-1,0,0))!,180,accuracy:1e-6)
        XCTAssertNil(FormationGeometry.angle(o,vertex:o,SCNVector3(1,0,1)))
    }
    private func editor() -> CustomFormationSession {
        let s = CustomFormationSession(template:nil,editing:true)
        s.vm.setupScene(loadsDefaultLayout:false); s.setup(); return s
    }
    func testManualAdditionConnectedEndpointDragAndUndo() throws {
        let s = editor(); defer { s.vm.cancelDailyAttempt() }
        s.beginTool(.line)
        s.editorTableTapped(SCNVector3(-0.5,0,-0.3)); s.editorTableTapped(SCNVector3(0.5,0,-0.3))
        XCTAssertEqual(s.keys.count,0)
        for n in 1...3 { s.place("_\(n)",world:nil) }
        XCTAssertEqual(s.lineBallCount,3)
        XCTAssertEqual(s.lineSpacingCM!,50,accuracy:0.0001)
        let sharedID = s.drawing.lines[0].end
        let sharedBall = try XCTUnwrap(s.drawing.lines[0].balls.last)
        s.beginTool(.line)
        s.editorTableTapped(SCNVector3(0.5,0,-0.3)); s.editorTableTapped(SCNVector3(0.5,0,0.4))
        XCTAssertEqual(s.drawing.vertices.count,3)
        XCTAssertEqual(s.drawing.lines[1].start,sharedID)
        s.place("_4",world:nil); s.place("_5",world:nil)
        XCTAssertEqual(s.keys.count,5)
        XCTAssertEqual(s.lineBallCount,3)
        XCTAssertEqual(s.drawing.lines[1].balls.first,sharedBall)
        let handle = try XCTUnwrap(s.precisionHandles.first)
        s.editorDragBegan(handle); s.editorDragMoved(handle,world:SCNVector3(0.7,0,-0.3)); s.editorDragEnded(handle)
        for line in s.drawing.lines {
            let positions = line.balls.map { s.vm.scene.allBallNodes[$0]!.position }
            XCTAssertEqual(AngleSceneCalculator.horizontalDistance(positions[0],positions[1]),AngleSceneCalculator.horizontalDistance(positions[1],positions[2]),accuracy:0.00001)
        }
        XCTAssertEqual(s.vm.scene.allBallNodes[sharedBall]!.position.x,0.7,accuracy:1e-5)
        s.undoEdit(); XCTAssertEqual(s.drawing.vertices.first { $0.id == sharedID }!.x,0.5,accuracy:1e-5)
        s.redoEdit(); XCTAssertEqual(s.drawing.vertices.first { $0.id == sharedID }!.x,0.7,accuracy:1e-5)
        let saved = try s.templateForSaving(), copy = saved.copied()
        XCTAssertEqual(copy.drawing?.lines.count,2)
        XCTAssertTrue(Set(copy.drawing!.lines.flatMap(\.balls)).isSubset(of:Set(copy.ballKeys)))
        let encoded = try JSONEncoder().encode(saved)
        let restored = try JSONDecoder().decode(CustomFormationTemplate.self,from:encoded)
        XCTAssertEqual(restored.drawing,saved.drawing)
    }
    func testSortCyclesPreserveSharedJointsAndUndo() throws {
        let s = editor(); defer { s.vm.cancelDailyAttempt() }
        s.beginTool(.line)
        s.editorTableTapped(SCNVector3(-0.6,0,-0.3)); s.editorTableTapped(SCNVector3(0.6,0,-0.3))
        for (number,x) in [(3,Float(-0.6)),(1,Float(0)),(2,Float(0.6))] {
            s.place("_\(number)",world:SCNVector3(x,0,-0.3))
        }
        let first = s.drawing.lines[0]
        XCTAssertEqual(first.balls.compactMap(PositionPlayBall.number),[3,1,2])
        s.beginTool(.line)
        s.editorTableTapped(SCNVector3(0.6,0,-0.3)); s.editorTableTapped(SCNVector3(0.6,0,0.4))
        s.place("_4",world:SCNVector3(0.6,0,0.4))
        let originalGraph = s.drawing
        let originalBoard = s.vm.currentSnapshot()
        s.selectedLineID = first.id
        for expected in [[1,2,3],[3,2,1],[3,1,2]] {
            s.sortSelectedLine(startPrecedesEnd:true)
            XCTAssertEqual(s.drawing.lines[0].balls.compactMap(PositionPlayBall.number),expected)
            XCTAssertEqual(s.drawing.lines[0].balls.last,s.drawing.lines[1].balls.first)
            XCTAssertEqual(s.keys.count,4)
            for line in s.drawing.lines {
                let a = s.drawing.vertex(line.start,y:0)!, b = s.drawing.vertex(line.end,y:0)!
                for (key,p) in zip(line.balls,FormationGeometry.line(a:a,b:b,count:line.balls.count)!) {
                    let node = s.vm.scene.allBallNodes[key]!
                    XCTAssertEqual(node.position.x,p.x,accuracy:1e-6)
                    XCTAssertEqual(node.position.z,p.z,accuracy:1e-6)
                }
            }
        }
        XCTAssertEqual(s.drawing,originalGraph)
        for (key,p) in originalBoard.onTable {
            XCTAssertEqual(s.vm.currentSnapshot().onTable[key]?.x,p.x)
            XCTAssertEqual(s.vm.currentSnapshot().onTable[key]?.y,p.y)
        }
        s.undoEdit()
        XCTAssertEqual(s.drawing.lines[0].balls.compactMap(PositionPlayBall.number),[3,2,1])
        XCTAssertEqual(s.lineSorts[first.id]?.reversed,true)
        s.redoEdit(); XCTAssertEqual(s.drawing,originalGraph)
        XCTAssertNil(s.lineSorts[first.id])
        XCTAssertNoThrow(try s.templateForSaving().validated())
    }
    func testReverseDrawnLineSortIdentityAndMembershipReset() throws {
        let s = editor(); defer { s.vm.cancelDailyAttempt() }
        s.beginTool(.line)
        s.editorTableTapped(SCNVector3(0.6,0,-0.3)); s.editorTableTapped(SCNVector3(-0.6,0,-0.3))
        for (number,x) in [(2,Float(0.6)),(1,Float(0)),(3,Float(-0.6))] {
            s.place("_\(number)",world:SCNVector3(x,0,-0.3))
        }
        let original = s.selectedLine!.balls, id = s.selectedLine!.id
        s.sortSelectedLine(startPrecedesEnd:false)
        XCTAssertEqual(s.selectedLine!.balls.compactMap(PositionPlayBall.number),[3,2,1])
        XCTAssertEqual(Set(s.selectedLine!.balls),Set(original))
        s.sortSelectedLine(startPrecedesEnd:false)
        XCTAssertEqual(s.selectedLine!.balls.compactMap(PositionPlayBall.number),[1,2,3])
        s.sortSelectedLine(startPrecedesEnd:false)
        XCTAssertEqual(s.selectedLine!.balls,original)
        s.sortSelectedLine(startPrecedesEnd:false)
        s.place("_4",world:nil)
        XCTAssertNil(s.lineSorts[id])
        let newOrder = s.selectedLine!.balls
        for _ in 0..<3 { s.sortSelectedLine(startPrecedesEnd:false) }
        XCTAssertEqual(s.selectedLine!.balls,newOrder)
    }
    func testSortUsesScreenDirectionIncludingVertical() {
        XCTAssertTrue(FormationGeometry.startPrecedesEnd(CGPoint(x:10,y:40),CGPoint(x:90,y:10)))
        XCTAssertFalse(FormationGeometry.startPrecedesEnd(CGPoint(x:90,y:10),CGPoint(x:10,y:40)))
        XCTAssertTrue(FormationGeometry.startPrecedesEnd(CGPoint(x:20,y:10),CGPoint(x:20,y:90)))
        XCTAssertFalse(FormationGeometry.startPrecedesEnd(CGPoint(x:20,y:90),CGPoint(x:20,y:10)))
    }
    func testEndpointBoundsAxisSnapRejectionAndManualDetach() throws {
        let s = editor(); defer { s.vm.cancelDailyAttempt() }
        s.beginTool(.line)
        s.editorTableTapped(SCNVector3(-0.6,0,-0.3)); s.editorTableTapped(SCNVector3(0.6,0,-0.28))
        s.cancelTool()
        XCTAssertEqual(s.drawing.vertices[0].z,s.drawing.vertices[1].z)
        for n in 1...5 { s.place("_\(n)",world:nil) }
        let line = s.drawing.lines[0], old = s.drawing
        s.moveVertex(line.end,to:SCNVector3(-0.58,0,-0.3))
        XCTAssertEqual(s.drawing,old)
        s.moveVertex(line.end,to:SCNVector3(100,0,-0.3))
        XCTAssertLessThanOrEqual(s.drawing.vertices[1].x,AngleSceneCalculator.innerLength/2-BallPhysics.radius)
        let key = s.keys[2], node = s.vm.scene.allBallNodes[key]!
        s.editorDragBegan(node); s.editorDragMoved(node,world:SCNVector3(0,0,0.3)); s.editorDragEnded(node)
        XCTAssertEqual(s.drawing.lines[0].balls.count,4)
        XCTAssertEqual(node.position.z,0.3,accuracy:1e-5)
        let before = s.vm.currentSnapshot()
        s.beginTool(.distance); s.editorTableTapped(SCNVector3(0,0,0)); s.editorTableTapped(SCNVector3(0.3,0,0.4))
        XCTAssertEqual(s.measurementValue!,50,accuracy:1e-4)
        s.beginTool(.angle); s.editorTableTapped(SCNVector3(0.5,0,0)); s.editorTableTapped(SCNVector3(0,0,0)); s.editorTableTapped(SCNVector3(0,0,0.5))
        XCTAssertEqual(s.measurementValue!,90,accuracy:1e-4)
        for (key,p) in before.onTable { XCTAssertEqual(s.vm.currentSnapshot().onTable[key]?.x,p.x) }
        s.cancelTool(); XCTAssertTrue(s.measurement.isEmpty); XCTAssertEqual(s.drawing.lines.count,1)
        s.clearDrawing(); XCTAssertTrue(s.drawing.lines.isEmpty); XCTAssertEqual(s.keys.count,5)
    }

    func testFifteenUniqueTargetLimitSaveReloadAndRender() throws {
        let session = editor()
        defer { session.vm.cancelDailyAttempt() }
        for n in 1...15 { session.place("_\(n)",world:nil) }
        XCTAssertEqual(session.keys.count,15)
        XCTAssertEqual(session.vm.onTableKeys.count,16)
        let keys = session.keys
        session.place("_2",world:nil)
        session.place("_2",world:SCNVector3(0,session.vm.scene.surfaceY,0.3))
        XCTAssertEqual(session.keys,keys)
        XCTAssertEqual(session.notice,"每个球号只能有一颗")
        XCTAssertTrue(session.canSave)
        let template = try session.templateForSaving()
        let library = CustomFormationLibrary(ownerKey:"large",directory:directory)
        XCTAssertTrue(library.save(template))
        let reloaded = try XCTUnwrap(CustomFormationLibrary(ownerKey:"large",directory:directory).selected)
        XCTAssertEqual(reloaded.ballKeys.compactMap(PositionPlayBall.number),Array(1...15))
        XCTAssertEqual(session.vm.scene.targetBallNodes.filter { !$0.isHidden }.count,15)
    }

    func testPaletteResolvesExistingBallAndReturnsSameIdentity() throws {
        let original = template()
        for editing in [true, false] {
            let s = CustomFormationSession(template:original,editing:editing)
            s.vm.setupScene(loadsDefaultLayout:false); s.setup()
            defer { s.vm.cancelDailyAttempt() }
            XCTAssertEqual(s.paletteCount("_1"),1)
            XCTAssertEqual(s.paletteActionKey("_1"),original.ballKeys[0])
            s.place("_1",world:nil)
            XCTAssertEqual(s.keys,original.ballKeys)
            s.remove(original.ballKeys[0])
            s.place(s.paletteActionKey("_1"),world:nil)
            XCTAssertEqual(s.keys.count,3)
            XCTAssertEqual(s.paletteCount("_1"),1)
            if !editing { XCTAssertTrue(s.vm.onTableKeys.contains(original.ballKeys[0])) }
        }
    }

    func testLegacyDuplicateTemplateCanBeReadAndRepairedWithoutOverwritingOnFailure() throws {
        var old = template()
        let duplicate = PositionPlayBall.instanceKey(number:1)
        let replaced = old.ballKeys[1]
        old.board.onTable[duplicate] = old.board.onTable.removeValue(forKey:replaced)
        old.ballKeys[1] = duplicate
        let repository = CustomFormationRepository(ownerKey:"legacy-duplicate",directory:directory)
        var archive = CustomFormationRepository.Archive(templates:[old],selectedID:old.id)
        archive.metadata[old.id.uuidString]?.pending = FormationMutation(clientId:old.id,generation:1,baseRevision:0,template:old)
        try repository.save(archive)
        let bytes = try Data(contentsOf:repository.url)
        let library = CustomFormationLibrary(ownerKey:"legacy-duplicate",directory:directory)
        XCTAssertFalse(library.failedToLoad)
        XCTAssertNotNil(library.selected?.practiceIssue)
        XCTAssertNoThrow(try old.validateForSync(), "Pending legacy sync must remain readable")
        XCTAssertFalse(library.save(old))
        XCTAssertFalse(library.save(old.copied()))
        XCTAssertEqual(try Data(contentsOf:repository.url),bytes)
        let s = CustomFormationSession(template:old,editing:true)
        s.vm.setupScene(loadsDefaultLayout:false); s.setup()
        defer { s.vm.cancelDailyAttempt() }
        XCTAssertFalse(s.canSave)
        XCTAssertThrowsError(try s.templateForSaving())
        s.remove(duplicate)
        XCTAssertTrue(s.canSave)
        let repaired = try s.templateForSaving()
        XCTAssertEqual(repaired.id,old.id)
        XCTAssertTrue(library.save(repaired,basedOn:old))
        XCTAssertNil(library.selected?.practiceIssue)
        XCTAssertEqual(library.selected?.ballKeys.count,2)
    }

    func testLegacyOversizeTemplateIsPreservedButCannotBeSavedAsNew() throws {
        var old = template()
        for i in 3..<26 {
            let key = PositionPlayBall.instanceKey(number:2); old.ballKeys.append(key)
            old.board.onTable[key] = CanvasPoint(x:0.05+Double(i%10)*0.08,y:0.05+Double(i/10)*0.1)
        }
        let repository = CustomFormationRepository(ownerKey:"legacy",directory:directory)
        try repository.save(.init(templates:[old],selectedID:old.id))
        let bytes = try Data(contentsOf:repository.url)
        let library = CustomFormationLibrary(ownerKey:"legacy",directory:directory)
        XCTAssertFalse(library.failedToLoad); XCTAssertEqual(library.selected?.ballKeys.count,26)
        XCTAssertFalse(library.save(old.copied())); XCTAssertEqual(try Data(contentsOf:repository.url),bytes)
    }
    func testAngleArcAndAxisSnapping() throws {
        let zero = SCNVector3(0,0,0), right = SCNVector3(0.5,0,0), down = SCNVector3(0,0,0.5)
        for pair in [(right,down),(down,right),(right,SCNVector3(-0.5,0,0))] {
            let arc = FormationGeometry.angleArc(pair.0,vertex:zero,pair.1)
            XCTAssertEqual(arc.count,49)
            for p in arc { XCTAssertEqual(hypot(p.x,p.z),0.15,accuracy:1e-5) }
            XCTAssertEqual(arc.first!.x,pair.0.x*0.3,accuracy:1e-5)
            XCTAssertEqual(arc.last!.z,pair.1.z*0.3,accuracy:1e-5)
        }
        XCTAssertTrue(FormationGeometry.angleArc(right,vertex:zero,right).isEmpty)
        let s = editor(); defer { s.vm.cancelDailyAttempt() }
        s.beginTool(.angle)
        s.editorTableTapped(SCNVector3(-0.5,0,-0.3))
        s.editorTableTapped(SCNVector3(0.2,0,-0.28))
        s.editorTableTapped(SCNVector3(0.22,0,0.3))
        XCTAssertEqual(s.measurement[0].z,s.measurement[1].z,accuracy:1e-6)
        XCTAssertEqual(s.measurement[1].x,s.measurement[2].x,accuracy:1e-6)
        XCTAssertEqual(s.measurementValue!,90,accuracy:1e-4)
        let endpoint = s.precisionHandles[2]
        s.editorDragBegan(endpoint); s.editorDragMoved(endpoint,world:SCNVector3(0.9,0,-0.28)); s.editorDragEnded(endpoint)
        XCTAssertEqual(s.measurement[1].z,s.measurement[2].z,accuracy:1e-6)
        XCTAssertEqual(s.measurementValue!,180,accuracy:1e-4)
    }

}

extension CustomFormationTests {
    func testFormationLanguageHonorsIdentityAndOriginalNames() throws {
        let builtIns = BuiltInCustomFormations.templates
        XCTAssertEqual(builtIns.count, 2)
        for template in builtIns {
            var user = template.copied()
            user.name = template.name
            let session = CustomFormationSession(template: template, editing: false)
            let source = session.name
            for language in CueLanguage.allCases {
                let key: CueLanguage.Key = template.id == BuiltInCustomFormations.fourFourFourThreeID ? .formationFour : .formationL
                XCTAssertEqual(language.formationName(session.startTemplateID, raw: source), language.text(key))
                XCTAssertEqual(language.formationName(user.id, raw: user.name), source)
                XCTAssertEqual(language.formationName(nil, raw: "已同步"), "已同步")
                XCTAssertEqual(language.formationNotice("已同步"), language.text(.formationSynced))
                XCTAssertEqual(language.formationNotice("母球 {name} 9"), "母球 {name} 9")
                XCTAssertEqual(language.formationNotice("每个球号只能有一颗"), language.text(.formationUnique))
                XCTAssertEqual(language.formationNotice("线段空间不足，请调整端点"), language.text(.formationShortSegment))
                XCTAssertEqual(language.formationNotice("点角顶点"), language.text(.formationVertex))
                XCTAssertEqual(session.name, source)
            }
        }
        XCTAssertEqual(CueLanguage.english.objectBallCount(1), "1 object ball")
        XCTAssertEqual(CueLanguage.english.objectBallCount(15), "15 object balls")
    }
}

extension CustomFormationTests {
    func testMenuCopyGeneratesANewNameOnlyForTheSelectedTemplate() throws {
        let builtIns = BuiltInCustomFormations.templates
        for (language, four, lShape, suffix) in [
            (CueLanguage.simplified, "4443球形 副本", "L型球形 副本", " 副本"),
            (.traditional, "4443 球形 副本", "L 型球形 副本", " 副本"),
            (.english, "4443 layout copy", "L-shaped layout copy", " copy")
        ] {
            for source in builtIns {
                let expected = source.id == BuiltInCustomFormations.lShapeID ? lShape : four
                let copy = source.copiedForMenu(in: language)
                XCTAssertEqual(copy.name, expected)
                XCTAssertNotEqual(copy.id, source.id)
                XCTAssertTrue(Set(copy.ballKeys).isDisjoint(with: source.ballKeys))
                XCTAssertEqual(copy.board.onTable.count, source.board.onTable.count)
                XCTAssertEqual(source.copied().name, source.name + " 副本")
                for display in CueLanguage.allCases {
                    XCTAssertEqual(display.formationName(copy.id, raw: copy.name), expected)
                }
                var changed = source
                changed.name = "旧名 副本 · {name}"
                XCTAssertEqual(changed.copiedForMenu(in: language).name, changed.name + suffix)
                changed.id = UUID()
                changed.name = source.name
                XCTAssertEqual(changed.copiedForMenu(in: language).name, source.name + suffix)
            }
        }
    }

    func testMenuCopyKeepsScalarBoundaryAndUserSpellingAcrossReload() throws {
        for language in CueLanguage.allCases {
            let owner = "guest:copy-" + language.rawValue
            let library = CustomFormationLibrary(ownerKey: owner, directory: directory)
            for length in 115...120 {
                var source = try XCTUnwrap(BuiltInCustomFormations.templates.first).copied()
                source.name = "e\u{301}" + String(repeating: "球", count: length - 2)
                XCTAssertEqual(source.name.unicodeScalars.count, length)
                let copy = source.copiedForMenu(in: language)
                XCTAssertTrue(copy.name.utf8.starts(with: source.name.utf8))
                let expectedSuffix = language == .english ? ((116...117).contains(length) ? " ⧉" : " copy") : " 副本"
                XCTAssertEqual(copy.name, source.name + expectedSuffix)
                let previous = library.templates.map(\.id)
                XCTAssertEqual(library.save(copy), length <= 117)
                let reloaded = CustomFormationLibrary(ownerKey: owner, directory: directory)
                if length <= 117 {
                    XCTAssertEqual(reloaded.selectedID, copy.id)
                    XCTAssertEqual(reloaded.selected?.name, copy.name)
                } else {
                    XCTAssertEqual(reloaded.templates.map(\.id), previous)
                }
            }
        }
    }

    func testCompactCopySuffixHasASystemGlyph() throws {
        let font = CTFontCreateUIFontForLanguage(.system, 17, nil)!
        let glyph = "⧉" as CFString
        let face = CTFontCreateForString(font, glyph, CFRange(location: 0, length: 1))
        var code = UniChar(0x29C9)
        var result: CGGlyph = 0
        XCTAssertFalse((CTFontCopyPostScriptName(face) as String).lowercased().contains("lastresort"))
        XCTAssertTrue(CTFontGetGlyphsForCharacters(face, &code, &result, 1))
        XCTAssertNotEqual(result, 0)
    }
}
