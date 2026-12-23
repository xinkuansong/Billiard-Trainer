//
//  AngleResultSaveFailureTests.swift
//  CuePhysTests
//
//  问题集合 v29 W1：「练」分区 4 个答题入口的成绩落库失败路径。
//  改造前 4 处都是 `try? await repository?.save(result)`——保存失败静默丢题，
//  用户既看不到错误也拿不回答案。本组测试注入必然失败的仓储，断言：
//    1. 可见错误态 `saveErrorMessage` 被置起；
//    2. 用户答案仍在（`sessionResults` 保留本题）；
//    3. 失败成绩进入 `unsavedResults`，可重试而非丢弃。
//

import XCTest
import SwiftData
@testable import CuePhys

private struct AngleSaveFailureStub: AngleTestRepositoryProtocol {

    struct InjectedFailure: LocalizedError {
        var errorDescription: String? { "注入的落库失败" }
    }

    func save(_ result: AngleTestResult) async throws { throw InjectedFailure() }
    func fetchAll() async throws -> [AngleTestResult] { throw InjectedFailure() }
    func fetchInRange(from: Date, to: Date) async throws -> [AngleTestResult] {
        throw InjectedFailure()
    }
    func deleteAll() async throws { throw InjectedFailure() }
}

@MainActor
private final class AngleSaveRecoveryStub: AngleTestRepositoryProtocol {
    var saved: [AngleTestResult] = []
    func save(_ result: AngleTestResult) async throws { saved.append(result) }
    func fetchAll() async throws -> [AngleTestResult] { saved }
    func fetchInRange(from: Date, to: Date) async throws -> [AngleTestResult] { saved }
    func deleteAll() async throws { saved = [] }
}

@MainActor
final class AngleResultSaveFailureTests: XCTestCase {

    /// 独立 defaults + isPremium，避免测试消耗真实每日额度、也不受额度上限影响。
    private func makeLimiter() -> AngleUsageLimiter {
        let suite = UserDefaults(suiteName: "AngleResultSaveFailureTests-\(UUID().uuidString)")!
        let limiter = AngleUsageLimiter(defaults: suite)
        limiter.isPremium = true
        return limiter
    }

    /// 轮询等待异步保存 Task 落到错误态（最多 5 秒）。
    private func waitForErrorState(_ read: @MainActor () -> String?) async throws -> String {
        for _ in 0..<250 {
            if let message = read() { return message }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail("等待保存失败错误态超时")
        return ""
    }

    // MARK: - 1. 角度预测（GeometricAngleViewModel）

    func test_geometricAngle_errorBands_matchRecentAndCurrentResult() {
        let vm = GeometricAngleViewModel(limiter: makeLimiter())
        let cases: [(Double, GeometricAngleViewModel.ErrorRating)] = [
            (0, .accurate), (2.9, .accurate), (3, .accurate),
            (3.1, .close), (9.9, .close), (10, .close), (10.1, .off), (30, .off)
        ]
        for (error, expected) in cases {
            for direction in [-1.0, 1.0] {
                vm.nextQuestion()
                vm.currentAngle = 45 + direction * error
                vm.userInput = "45"
                vm.submitAnswer()
                XCTAssertEqual(vm.lastErrorRating, expected, "error=\(error), direction=\(direction)")
                XCTAssertEqual(vm.sessionResults.last?.rating, expected)
            }
        }
    }

    func test_geometricAngle_saveFailure_setsErrorAndKeepsAnswer() async throws {
        let vm = GeometricAngleViewModel(limiter: makeLimiter())
        vm.configure(repository: AngleSaveFailureStub())
        vm.currentAngle = 42
        vm.userInput = "35"

        vm.submitAnswer()

        let message = try await waitForErrorState { vm.saveErrorMessage }
        XCTAssertEqual(message, "成绩未能保存。本题答案已保留，请重试。")
        XCTAssertFalse(message.contains("注入的落库失败"), "底层诊断不作为用户提示")
        XCTAssertEqual(vm.unsavedResults.count, 1, "失败成绩必须保留待重试，不得丢弃")
        XCTAssertEqual(vm.sessionResults.count, 1, "用户答案必须保留在本次会话统计里")
        XCTAssertEqual(vm.sessionResults.last?.userAngle, 35)
        XCTAssertEqual(vm.userInput, "35", "输入框内容不得被清空")
        XCTAssertTrue(vm.showResult, "结果面仍应展示")
    }

    // MARK: - 2. 2D/3D 角度训练（AimingQuizViewModel）

    func test_aimingQuiz_saveFailure_setsErrorAndKeepsAnswer() async throws {
        let vm = AimingQuizViewModel(limiter: makeLimiter())
        vm.configure(repository: AngleSaveFailureStub())
        let question = AngleCalculator.generateQuestion(angle: 30)
        vm.currentQuestion = question
        vm.run.current = .init(id: UUID(), geometry: question, side: 1, cueBand: .mixed, pocketBand: .mixed)
        vm.openAnswerInput()
        vm.userInput = "20"

        vm.submitAnswer()

        let message = try await waitForErrorState { vm.saveErrorMessage }
        XCTAssertEqual(message, "成绩未能保存。本题答案已保留，请重试。")
        XCTAssertFalse(message.contains("注入的落库失败"), "底层诊断不作为用户提示")
        XCTAssertEqual(vm.unsavedResults.count, 1, "失败成绩必须保留待重试，不得丢弃")
        XCTAssertEqual(vm.sessionResults.count, 1, "用户答案必须保留在本次会话统计里")
        XCTAssertEqual(vm.sessionResults.last?.userAngle, 20)
        XCTAssertEqual(try XCTUnwrap(vm.sessionResults.last).error,
                       abs(question.actualAngle - 20),
                       accuracy: 1e-9)
    }

    // MARK: - 3. 瞄准点训练（AimPointTrainingViewModel）

    func test_aimPointTraining_saveFailure_setsErrorAndKeepsAnswer() async throws {
        let vm = AimPointTrainingViewModel(limiter: makeLimiter())
        vm.configure(repository: AngleSaveFailureStub())
        vm.setQuestionForTesting(.init(angleDegrees: 30, cutsRight: true))
        vm.userPhi = -0.3

        let expectedOffset = vm.userOffsetMM
        vm.submit()

        let message = try await waitForErrorState { vm.saveErrorMessage }
        XCTAssertEqual(message, "成绩未能保存。本题答案已保留，请重试。")
        XCTAssertFalse(message.contains("注入的落库失败"), "底层诊断不作为用户提示")
        XCTAssertEqual(vm.unsavedResults.count, 1, "失败成绩必须保留待重试，不得丢弃")
        XCTAssertEqual(vm.sessionResults.count, 1, "用户答案必须保留在本次会话统计里")
        XCTAssertEqual(vm.userPhi, -0.3, accuracy: 1e-9, "用户瞄准输入不得被重置")
        XCTAssertEqual(vm.userOffsetMM, expectedOffset, accuracy: 1e-9)
    }

    // MARK: - 4. 2D/3D 瞄准点训练（AimPointSceneQuizViewModel）

    func test_aimPointSceneQuiz_saveFailure_setsErrorAndKeepsAnswer() async throws {
        let vm = AimPointSceneQuizViewModel(limiter: makeLimiter())
        vm.configure(repository: AngleSaveFailureStub())
        vm.setupScene(cameraMode: .topDown2D)
        XCTAssertNotNil(vm.question, "前置：场景应已出题")

        vm.submit()

        let message = try await waitForErrorState { vm.saveErrorMessage }
        XCTAssertEqual(message, "成绩未能保存。本题答案已保留，请重试。")
        XCTAssertFalse(message.contains("注入的落库失败"), "底层诊断不作为用户提示")
        XCTAssertEqual(vm.unsavedResults.count, 1, "失败成绩必须保留待重试，不得丢弃")
        XCTAssertEqual(vm.sessionResults.count, 1, "用户答案必须保留在本次会话统计里")
        XCTAssertNotNil(vm.lastErrorMM, "本题误差读数必须仍在")
    }

    // MARK: - 重试

    func test_retryFailedSaves_clearsErrorWhenRepositoryRecovers() async throws {
        let vm = GeometricAngleViewModel(limiter: makeLimiter())
        vm.configure(repository: AngleSaveFailureStub())
        vm.currentAngle = 42
        vm.userInput = "35"
        vm.submitAnswer()
        _ = try await waitForErrorState { vm.saveErrorMessage }

        let repository = AngleSaveRecoveryStub()
        vm.configure(repository: repository)
        vm.retryFailedSaves()

        for _ in 0..<250 where repository.saved.isEmpty || !vm.unsavedResults.isEmpty || vm.saveErrorMessage != nil {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertNil(vm.saveErrorMessage, "重试成功后错误态应清除")
        XCTAssertTrue(vm.unsavedResults.isEmpty, "重试成功后不应再有待保存成绩")
        XCTAssertEqual(vm.sessionResults.count, 1)
        XCTAssertEqual(repository.saved.count, 1, "Wait for the asynchronous write, not the synchronous queue reset")
    }
}


@MainActor
final class SceneCheckpointRecoveryTests: XCTestCase {
    private func limiter() -> AngleUsageLimiter {
        let value = AngleUsageLimiter(defaults: UserDefaults(suiteName: "SceneCheckpointRecovery-" + UUID().uuidString)!)
        value.isPremium = true
        return value
    }
    private func root() throws -> URL {
        let value = FileManager.default.temporaryDirectory.appendingPathComponent("checkpoint-recovery-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: value, withIntermediateDirectories: true)
        addTeardownBlock { if FileManager.default.fileExists(atPath: value.path) { try FileManager.default.removeItem(at: value) } }
        return value
    }
    private func fixture(_ project: TrainingProject, root: URL) throws -> (URL, Data, UUID) {
        let store = try SceneTrainingPersistence(project: project, owner: CurrentOwnerContext.shared.ownerKey, root: root)
        var run = SceneTrainingRun()
        _ = try run.next()
        try store.save(run: run, presentation: .init(is3D: false), targetNumber: 8, input: "23")
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
        let file = try XCTUnwrap(files.compactMap { $0 as? URL }.first { $0.pathExtension == "json" })
        return (file, try Data(contentsOf: file), run.id)
    }
    func testAngleReadFailureBlocksStartAndRetriesOriginalCheckpoint() throws {
        let root = try root(), (file, bytes, id) = try fixture(.angle, root: root)
        let broken = Data("broken checkpoint".utf8); try broken.write(to: file)
        let vm = AimingQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: AngleSaveRecoveryStub())
        vm.setupScene(initialCameraMode: .topDown2D, autoStart: false)
        vm.loadCheckpoint()
        XCTAssertFalse(vm.canAdvance); XCTAssertFalse(vm.startTest()); XCTAssertNil(vm.run.current)
        vm.retryFailedSaves(); XCTAssertFalse(vm.canAdvance)
        XCTAssertEqual(try Data(contentsOf: file), broken)
        try bytes.write(to: file)
        vm.retryFailedSaves(); XCTAssertTrue(vm.hasSavedSession)
        vm.restoreSession()
        XCTAssertEqual(vm.run.id, id); XCTAssertEqual(vm.userInput, "23")
        XCTAssertTrue(vm.canAdvance); XCTAssertNil(vm.saveErrorMessage)
        XCTAssertEqual(try Data(contentsOf: file), bytes)
    }
    func testAimPointReadFailureBlocksStartAndRetriesOriginalCheckpoint() throws {
        let root = try root(), (file, bytes, id) = try fixture(.aimPoint, root: root)
        let broken = Data("broken checkpoint".utf8); try broken.write(to: file)
        let vm = AimPointSceneQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: AngleSaveRecoveryStub())
        vm.setupScene(cameraMode: .topDown2D, autoStart: false); vm.loadCheckpoint()
        XCTAssertFalse(vm.canAdvance); XCTAssertFalse(vm.startTest()); XCTAssertNil(vm.run.current)
        vm.retryFailedSaves(); XCTAssertFalse(vm.canAdvance)
        XCTAssertEqual(try Data(contentsOf: file), broken)
        try bytes.write(to: file)
        vm.retryFailedSaves(); vm.restoreSession()
        XCTAssertEqual(vm.run.id, id); XCTAssertTrue(vm.canAdvance); XCTAssertNil(vm.saveErrorMessage)
        XCTAssertEqual(try Data(contentsOf: file), bytes)
    }
    private func block(_ root: URL) throws -> URL {
        // Move the scoped files aside, then use a file at the expected directory.
        let held = root.appendingPathExtension("held")
        try FileManager.default.moveItem(at: root, to: held)
        try Data("write blocker".utf8).write(to: root)
        addTeardownBlock { if FileManager.default.fileExists(atPath: held.path) { try FileManager.default.removeItem(at: held) } }
        return held
    }
    private func unblock(_ root: URL, _ held: URL) throws {
        try FileManager.default.removeItem(at: root)
        try FileManager.default.moveItem(at: held, to: root)
    }
    private func waitForSave(_ repository: AngleSaveRecoveryStub, ready: () -> Bool) async throws {
        for _ in 0..<250 {
            if repository.saved.count == 1 && ready() { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail("A successful retry must actually persist exactly one answer")
    }
    func testAngleCheckpointSubmitRetryPreservesAnswerAndCountsOnce() async throws {
        let root = try root(), repository = AngleSaveRecoveryStub()
        let vm = AimingQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: repository); vm.loadCheckpoint()
        vm.setupScene(initialCameraMode: .topDown2D)
        let id = vm.run.current?.id
        vm.openAnswerInput(); vm.userInput = "23"
        let held = try block(root)
        vm.submitAnswer()
        XCTAssertFalse(vm.canAdvance); XCTAssertFalse(vm.run.submitted)
        XCTAssertEqual(vm.userInput, "23"); XCTAssertTrue(repository.saved.isEmpty)
        vm.retryFailedSaves(); XCTAssertFalse(vm.canAdvance)
        try unblock(root, held)
        vm.retryFailedSaves()
        try await waitForSave(repository) { vm.canAdvance }
        XCTAssertEqual(vm.run.current?.id, id); XCTAssertEqual(vm.run.firstAnswers.count, 1)
        XCTAssertEqual(vm.sessionResults.last?.userAngle, 23); XCTAssertNil(vm.saveErrorMessage)
        vm.retryFailedSaves(); XCTAssertEqual(repository.saved.count, 1)
        let saved = try SceneTrainingPersistence(project: .angle, owner: CurrentOwnerContext.shared.ownerKey, root: root)
        XCTAssertEqual(saved.current?.answers.map(\.id), repository.saved.map(\.id))
        XCTAssertEqual(saved.current?.pending.count, 0)
    }
    func testAimPointCheckpointSubmitRetryPreservesAnswerAndCountsOnce() async throws {
        let root = try root(), repository = AngleSaveRecoveryStub()
        let vm = AimPointSceneQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: repository); vm.loadCheckpoint()
        vm.setupScene(cameraMode: .topDown2D)
        let id = vm.run.current?.id, aim = vm.currentPlayerAim
        let held = try block(root)
        vm.submit()
        XCTAssertFalse(vm.canAdvance); XCTAssertFalse(vm.run.submitted); XCTAssertTrue(repository.saved.isEmpty)
        vm.retryFailedSaves(); XCTAssertFalse(vm.canAdvance)
        try unblock(root, held)
        vm.retryFailedSaves()
        try await waitForSave(repository) { vm.canAdvance }
        XCTAssertEqual(vm.run.current?.id, id); XCTAssertEqual(vm.run.firstAnswers.count, 1)
        XCTAssertEqual(vm.currentPlayerAim?.x, aim?.x); XCTAssertEqual(vm.currentPlayerAim?.z, aim?.z)
        XCTAssertNil(vm.saveErrorMessage); vm.retryFailedSaves(); XCTAssertEqual(repository.saved.count, 1)
        let saved = try SceneTrainingPersistence(project: .aimPoint, owner: CurrentOwnerContext.shared.ownerKey, root: root)
        XCTAssertEqual(saved.current?.answers.map(\.id), repository.saved.map(\.id))
        XCTAssertEqual(saved.current?.pending.count, 0)
    }
}


extension SceneCheckpointRecoveryTests {
    func testExplicitNewAngleSessionPreservesRejectedFile() throws {
        let root = try root(), (file, _, oldID) = try fixture(.angle, root: root)
        let broken = Data("unreadable old angle".utf8); try broken.write(to: file)
        let vm = AimingQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: AngleSaveRecoveryStub()); vm.loadCheckpoint()
        vm.setupScene(initialCameraMode: .topDown2D, autoStart: false)
        XCTAssertFalse(vm.startTest()); XCTAssertTrue(vm.canStartFreshCheckpoint)
        vm.beginNewCheckpoint(); XCTAssertTrue(vm.startTest())
        XCTAssertNotEqual(vm.run.id, oldID); XCTAssertEqual(vm.run.firstAnswers.count, 0)
        XCTAssertEqual(try Data(contentsOf: file), broken)
        let saved = try SceneTrainingPersistence(project: .angle, owner: CurrentOwnerContext.shared.ownerKey, root: root)
        XCTAssertEqual(saved.current?.run.id, vm.run.id)
    }
    func testExplicitNewAimPointSessionPreservesRejectedFile() throws {
        let root = try root(), (file, _, oldID) = try fixture(.aimPoint, root: root)
        let broken = Data("unreadable old aim point".utf8); try broken.write(to: file)
        let vm = AimPointSceneQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: AngleSaveRecoveryStub()); vm.loadCheckpoint()
        vm.setupScene(cameraMode: .topDown2D, autoStart: false)
        XCTAssertFalse(vm.startTest()); XCTAssertTrue(vm.canStartFreshCheckpoint)
        vm.beginNewCheckpoint(); XCTAssertTrue(vm.startTest())
        XCTAssertNotEqual(vm.run.id, oldID); XCTAssertEqual(vm.run.firstAnswers.count, 0)
        XCTAssertEqual(try Data(contentsOf: file), broken)
        let saved = try SceneTrainingPersistence(project: .aimPoint, owner: CurrentOwnerContext.shared.ownerKey, root: root)
        XCTAssertEqual(saved.current?.run.id, vm.run.id)
    }
}


extension SceneCheckpointRecoveryTests {
    func testAngleDraftRetryAlsoDrainsPendingResult() async throws {
        let root = try root(), repository = AngleSaveRecoveryStub()
        let vm = AimingQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: AngleSaveFailureStub()); vm.loadCheckpoint()
        vm.setupScene(initialCameraMode: .topDown2D); vm.openAnswerInput(); vm.userInput = "23"; vm.submitAnswer()
        for _ in 0..<250 where vm.unsavedResults.isEmpty { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertEqual(vm.unsavedResults.count, 1)
        let held = try block(root); vm.saveDraft(); XCTAssertFalse(vm.canAdvance)
        vm.configure(repository: repository); try unblock(root, held); vm.retryFailedSaves()
        try await waitForSave(repository) { vm.canAdvance }
        XCTAssertNil(vm.saveErrorMessage); XCTAssertEqual(vm.run.firstAnswers.count, 1)
        XCTAssertEqual(repository.saved.first?.userAngle, 23)
    }
    func testAimPointDraftRetryAlsoDrainsPendingResult() async throws {
        let root = try root(), repository = AngleSaveRecoveryStub()
        let vm = AimPointSceneQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: AngleSaveFailureStub()); vm.loadCheckpoint()
        vm.setupScene(cameraMode: .topDown2D); vm.submit()
        for _ in 0..<250 where vm.unsavedResults.isEmpty { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertEqual(vm.unsavedResults.count, 1)
        let resultID = vm.unsavedResults.first?.id
        let held = try block(root); vm.saveDraft(); XCTAssertFalse(vm.canAdvance)
        vm.configure(repository: repository); try unblock(root, held); vm.retryFailedSaves()
        try await waitForSave(repository) { vm.canAdvance }
        XCTAssertNil(vm.saveErrorMessage); XCTAssertEqual(vm.run.firstAnswers.count, 1)
        XCTAssertEqual(repository.saved.first?.id, resultID)
    }
}

extension AngleResultSaveFailureTests {
    func testPredictionReadingKeepsPrecisionAndErrorBands() {
        for language in CueLanguage.allCases {
            for actual in [45.0, 45.05, 44.6, 47.6, 48, 48.1, 55, 55.1] {
                let error = abs(45 - actual)
                let record = GeometricAngleViewModel.AnswerRecord(actualAngle: actual, userAngle: 45, error: error)
                let key: CueLanguage.Key = error <= 3 ? .quizAccurate : (error <= 10 ? .quizClose : .quizOff)
                XCTAssertEqual(language.quizRating(record.rating), language.text(key))
                let review = language.quizReviewText(record, number: 12)
                XCTAssertTrue(review.contains(String(format: "%.1f", actual)))
                XCTAssertTrue(review.contains("12"))
                XCTAssertFalse(review.contains("{"))
                if error == 0 { XCTAssertEqual(language.quizDeviation(record), language.text(.quizExact)) }
                if error > 0 && error < 0.1 { XCTAssertTrue(review.contains("<0.1°")) }
                let card = String(language.quizResultText(record).characters)
                XCTAssertTrue(card.contains("45°"))
                XCTAssertTrue(card.contains("\(Int(actual.rounded()))°"))
            }
        }
    }
}

#if DEBUG
extension SceneCheckpointRecoveryTests {
    func testSceneAngleLanguageRetryRestoresOriginalEntryWithoutDoubleCounting() async throws {
        let root = try root()
        let (file, bytes, id) = try fixture(.angle, root: root)
        let damaged = Data("bad checkpoint".utf8)
        try damaged.write(to: file)
        let vm = AimingQuizViewModel(limiter: limiter(), checkpointRoot: root)
        let repository = AngleSaveRecoveryStub()
        vm.configure(repository: repository)
        vm.setupScene(initialCameraMode: .topDown2D, autoStart: false)
        vm.loadCheckpoint()
        XCTAssertTrue(vm.canStartFreshCheckpoint)
        for language in CueLanguage.allCases {
            XCTAssertEqual(language.angleSaveMessage(try XCTUnwrap(vm.saveErrorMessage)), language.text(.practiceRetryOrReset))
            XCTAssertFalse(vm.canAdvance)
            XCTAssertEqual(try Data(contentsOf: file), damaged)
        }
        try bytes.write(to: file)
        vm.retryFailedSaves()
        vm.restoreSession()
        XCTAssertEqual(vm.run.id, id)
        XCTAssertEqual(vm.userInput, "23")
        let questionID = vm.run.current?.id
        if vm.phase == .observing { vm.openAnswerInput() }
        let held = try block(root)
        vm.submitAnswer()
        for language in CueLanguage.allCases {
            XCTAssertEqual(language.angleSaveMessage(try XCTUnwrap(vm.saveErrorMessage)), language.text(.angleActionUnsaved))
            XCTAssertEqual(vm.userInput, "23")
            XCTAssertFalse(vm.run.submitted)
            XCTAssertTrue(repository.saved.isEmpty)
        }
        try unblock(root, held)
        vm.retryFailedSaves()
        try await waitForSave(repository) { vm.canAdvance }
        let record = try XCTUnwrap(vm.lastRecord)
        XCTAssertEqual(vm.run.current?.id, questionID)
        XCTAssertEqual(vm.run.firstAnswers.count, 1)
        XCTAssertEqual(record.userAngle, 23)
        for language in CueLanguage.allCases {
            let text = record.readout(in: language)
            XCTAssertTrue(text.contains("23°"))
            XCTAssertTrue(text.contains("\(Int(record.question.actualAngle.rounded()))°"))
            XCTAssertTrue(text.contains(String(format: "%.1f°", record.error)))
        }
        vm.retryFailedSaves()
        XCTAssertNil(vm.saveErrorMessage)
        XCTAssertEqual(repository.saved.count, 1)
    }

    func testSceneAimLanguageRetryPreservesPendingResultAndFirstScore() async throws {
        let root = try root()
        let vm = AimPointSceneQuizViewModel(limiter: limiter(), checkpointRoot: root)
        vm.configure(repository: AngleSaveFailureStub())
        vm.loadCheckpoint()
        vm.setupScene(cameraMode: .topDown2D)
        vm.submit()
        for _ in 0..<250 where vm.unsavedResults.isEmpty { try await Task.sleep(nanoseconds: 20_000_000) }
        let pending = try XCTUnwrap(vm.unsavedResults.first?.id)
        let score = try XCTUnwrap(vm.lastScore)
        for language in CueLanguage.allCases {
            XCTAssertEqual(language.angleSaveMessage(try XCTUnwrap(vm.saveErrorMessage)), language.text(.angleAnswerUnsaved))
            XCTAssertFalse(score.resultMessage(in: language).isEmpty)
            XCTAssertEqual(vm.lastScore, score)
            XCTAssertFalse(vm.canAdvance)
            XCTAssertEqual(vm.run.firstAnswers.count, 1)
        }
        let repository = AngleSaveRecoveryStub()
        vm.configure(repository: repository)
        vm.retryFailedSaves()
        try await waitForSave(repository) { vm.canAdvance }
        XCTAssertEqual(repository.saved.map(\.id), [pending])
        XCTAssertTrue(vm.unsavedResults.isEmpty)
        XCTAssertNil(vm.saveErrorMessage)
        XCTAssertEqual(vm.lastScore, score)
        XCTAssertEqual(vm.run.firstAnswers.count, 1)
    }
}
#endif
