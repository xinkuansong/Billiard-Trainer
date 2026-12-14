import Foundation
import SwiftData
import CryptoKit

@MainActor enum NoticeFixture {
    static func install(in container: ModelContainer) {
        guard ProcessInfo.processInfo.arguments.contains("-v77.noticeFixture") else { return }
        precondition(ProcessInfo.processInfo.arguments.contains("-v50.inMemoryStore"))
        let context = container.mainContext
        let owner = ProcessInfo.processInfo.arguments.contains("-v53.authenticatedProfileFixture")
            ? "account:v53-server-user" : CurrentOwnerContext.shared.ownerKey
        if let index=ProcessInfo.processInfo.arguments.firstIndex(of:"-v77.boardMemory") {
            let page=ProcessInfo.processInfo.arguments[index+1]
            let domain=ProcessInfo.processInfo.environment["BOARD_MEMORY_TEST_DOMAIN"]!
            let hash=SHA256.hash(data:Data(owner.utf8)).map { String(format:"%02x",$0) }.joined()
            let directory=FileManager.default.temporaryDirectory.appendingPathComponent("BoardMemory-"+domain).appendingPathComponent(hash)
            do {
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                try Data("broken isolated board".utf8).write(to:directory.appendingPathComponent(page+".json"))
            } catch { preconditionFailure("Isolated board fixture failed") }
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-v77.multiBallReadFailure") {
            do { try TrainingCheckpointStore<String>(project: .multiBall, owner: owner).save("unreadable isolated multiball", id: UUID()) }
            catch { preconditionFailure("Isolated multiBall fixture failed") }
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-v77.formationWriteFailure") {
            let testOwner = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("-customFormation.owner=") })!.replacingOccurrences(of: "-customFormation.owner=", with: "")
            let store = CustomFormationProgressStore(repository: CustomFormationRepository(ownerKey: testOwner))
            installFileBlocker(store.directory)
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-v77.layoutReadFailure") {
            installFileBlocker(ControlLayoutFileStorage.application.url.deletingLastPathComponent().appendingPathComponent("layouts-v2.json"))
            return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-v77.sceneCheckpoint") {
            let project: TrainingProject = ProcessInfo.processInfo.arguments[index + 1] == "angle" ? .angle : .aimPoint
            do { try TrainingCheckpointStore<String>(project: project, owner: owner).save("incompatible isolated checkpoint", id: UUID()) }
            catch { preconditionFailure("Isolated checkpoint fixture failed") }
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-v77.dailyRestore") {
            let store=DailyClearanceStore()
            store.saveDraft(store.makeDraft(game:.chineseEightBall,seed:31))
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-v77.recoveryFixture") {
            if ProcessInfo.processInfo.arguments.contains("-v77.spatialRecovery") {
                installSpatialRecovery(in:context,owner:owner)
                return
            }
            if ProcessInfo.processInfo.arguments.contains("-v77.otherRecovery") {
                installOtherRecovery(in: context, owner: owner)
                return
            }
            if ProcessInfo.processInfo.arguments.contains("-v77.positionRecovery") {
                installPositionRecovery(in: context, owner: owner)
                return
            }
            installRecovery(in: context, owner: owner)
            return
        }
        let now = Date(), calendar = Calendar.current
        let old = calendar.date(byAdding: .month, value: -1, to: now)!
        let previousOnly = ProcessInfo.processInfo.arguments.contains("-v77.previousOnly")
        let counts = ["simulatedAccuracy": 15, "separationPractice": 16, "twoBallPractice": 18,
            "threeBallPractice": 6, "kBallPractice": 11, "kickPractice": 9, "bankPractice": 4,
            "defensePractice": 14, "massePractice": 1, "jumpPractice": 1]
        for (kind, count) in counts {
            for index in 0..<count {
                let row = TrainingSession(kind: kind, ownerKey: owner)
                row.date = index == 0 && !previousOnly ? now : old
                row.sourceKind = kind; row.sourcePayloadVersion = 1
                // Empty and malformed are separate real decoder inputs.
                row.sourcePayloadSnapshot = index.isMultiple(of: 2) ? nil : Data("invalid fixture".utf8)
                context.insert(row)
            }
        }
        let valid = TrainingSession(kind: "drill", ownerKey: owner)
        valid.date = now; valid.totalDurationMinutes = 12
        context.insert(valid)
        let entry = DrillEntry(drillId: "drill_001", drillNameZh: "正常训练记录")
        let set = DrillSet(setNumber: 1, targetBalls: 10); set.madeBalls = 7
        context.insert(entry); context.insert(set)
        entry.session = valid; valid.drillEntries = [entry]; set.entry = entry; entry.sets = [set]
        do { try context.saveTrainingChanges() }
        catch { preconditionFailure("Isolated fixture could not be saved") }
    }
    private static func installFileBlocker(_ url: URL) {
        do {
            let fm = FileManager.default
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let saved = url.appendingPathExtension("v77-preserved-" + UUID().uuidString)
            let existed = fm.fileExists(atPath: url.path)
            if existed { try fm.moveItem(at: url, to: saved) }
            try Data("v77 isolated failure".utf8).write(to: url)
            let record = ["path": url.path, "preserved": existed ? saved.path : ""]
            let manifest = fm.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("v77-file-injection.json")
            var records: [[String: String]] = []
            if fm.fileExists(atPath: manifest.path) { records = try JSONSerialization.jsonObject(with: Data(contentsOf: manifest)) as! [[String: String]] }
            records.append(record)
            try JSONSerialization.data(withJSONObject: records).write(to: manifest)
        } catch { preconditionFailure("Isolated file fixture failed") }
    }
    private static func installSpatialRecovery(in context:ModelContext,owner:String) {
        do {
            for mode in SpatialQuizMode.allCases {
                let bank=try SpatialQuizBank.load(mode)
                var record=SpatialQuizRecord(owner:owner,mode:mode,configuration:.init(),bank:bank,questions:Array(bank.questions.prefix(15)))
                if !ProcessInfo.processInfo.arguments.contains("-v77.compatibleRecovery") {
                    var payload=try JSONSerialization.jsonObject(with:JSONEncoder().encode(record)) as! [String:Any]
                    payload["bankFingerprint"]="previous-bank"
                    record=try JSONDecoder().decode(SpatialQuizRecord.self,from:JSONSerialization.data(withJSONObject:payload))
                }
                try LocalSpatialQuizRepository(context:context,enqueue:{_,_ in}).save(record)
                let bad=TrainingSession(kind:mode.kind,ownerKey:owner);bad.sourceId=mode.kind
                bad.sourcePayloadSnapshot=Data("unrelated broken history".utf8);context.insert(bad)
            }
            try context.saveTrainingChanges()
        } catch { preconditionFailure("Isolated spatial recovery fixture failed: \(error)") }
    }
    private static func installOtherRecovery(in context: ModelContext, owner: String) {
        do {
            let args = ProcessInfo.processInfo.arguments
            let is3D = args.contains("-v77.recovery3D")
            let family = args[args.firstIndex(of: "-v77.otherRecovery")! + 1]
            switch family {
            case "kBall":
                var configuration = KBallConfiguration()
                configuration.playsStroke = false
                let prepared = try KBallQuestionPreparer.prepare(configuration, seed: 31)
                var record = KBallPracticeRecord(ownerKey: owner, is3D: is3D, configuration: configuration, prepared: prepared)
                record.judgementVersion = nil
                try LocalKBallPracticeRepository(context: context, enqueue: { _, _ in }).save(record)
            case "kick":
                var configuration = KickConfiguration()
                configuration.playsStroke = false
                let prepared = try KickQuestionPreparer.prepare(configuration, seed: 31)
                var record = KickPracticeRecord(ownerKey: owner, is3D: is3D, configuration: configuration, prepared: prepared)
                record.judgementVersion = nil
                try LocalKickPracticeRepository(context: context, enqueue: { _, _ in }).save(record)
            case "bank":
                var configuration = BankConfiguration()
                configuration.playsStroke = false
                let prepared = try BankQuestionPreparer.prepare(configuration, seed: 31)
                var record = BankPracticeRecord(ownerKey: owner, is3D: is3D, configuration: configuration, prepared: prepared)
                record.judgementVersion = nil
                try LocalBankPracticeRepository(context: context, enqueue: { _, _ in }).save(record)
            case "defense":
                var configuration = DefenseConfiguration()
                configuration.playsStroke = false
                configuration.mode = is3D ? .free : .trajectory
                let prepared = try DefenseQuestionPreparer.prepare(configuration, seed: 31)
                var record = DefensePracticeRecord(ownerKey: owner, is3D: is3D, configuration: configuration, prepared: prepared)
                record.judgementVersion = nil
                try LocalDefensePracticeRepository(context: context, enqueue: { _, _ in }).save(record)
            default: preconditionFailure("Unknown isolated recovery fixture")
            }
            let bad = TrainingSession(kind: family + "Practice", ownerKey: owner)
            bad.sourceId = family + "Practice2D"; bad.sourcePayloadSnapshot = Data("broken old history".utf8)
            context.insert(bad); try context.saveTrainingChanges()
        } catch { preconditionFailure("Isolated practice recovery fixture failed: \(error)") }
    }
    private static func installPositionRecovery(in context: ModelContext, owner: String) {
        do {
            let args = ProcessInfo.processInfo.arguments
            let is3D = args.contains("-v77.recovery3D"), compatible = args.contains("-v77.compatibleRecovery")
            var configuration = SceneTrainingConfiguration()
            configuration.allowsVerticalSpin = true; configuration.allowsSideSpin = true
            let prepared = try TwoBallQuestionPreparer.prepare(configuration, seed: 20261025)
            var two = TwoBallPracticeRecord(ownerKey: owner, is3D: is3D, configuration: configuration,
                mode: args.contains("-v77.freeMode") ? .free : .trajectory, prepared: prepared)
            if !compatible { two.trainingBankPolicyVersion = nil }
            try LocalTwoBallPracticeRepository(context: context, enqueue: { _, _ in }).save(two)
            let bank = try ThreeBallBank.load()
            let three = ThreeBallPracticeRecord(ownerKey: owner, is3D: is3D, configuration: .init(),
                prepared: .init(fingerprint: compatible ? bank.fingerprint : "previous-test-bank", question: bank.questions[0]))
            try LocalThreeBallPracticeRepository(context: context, enqueue: { _, _ in }).save(three)
            for kind in [TrainingSessionKind.twoBallPractice, TrainingSessionKind.threeBallPractice] {
                let bad = TrainingSession(kind: kind, ownerKey: owner); bad.sourceId = kind + "2D"
                bad.sourcePayloadSnapshot = Data("unrelated broken history".utf8); context.insert(bad)
            }
            try context.saveTrainingChanges()
        } catch { preconditionFailure("Isolated position recovery fixture could not be saved: \(error)") }
    }
    private static func installRecovery(in context: ModelContext, owner: String) {
        do {
            let is3D = ProcessInfo.processInfo.arguments.contains("-v77.recovery3D")
            let grid = try TrainingBankStore.load()
            let boards = try grid.draw(.init(), seed: 77, count: TrainingProject.ordinaryRoundCount).boards
            let accuracy = try AccuracyPracticeRecord(ownerKey: owner, is3D: is3D, configuration: .init(),
                bankFingerprint: "previous-test-bank", questions: boards.map { .init(board: $0, selectedTip: .center) })
            let accuracyRepo = LocalAccuracyPracticeRepository(context: context, enqueue: { _, _ in })
            try accuracyRepo.save(accuracy)
            let board = boards[0]
            let question = SeparationQuestion(id: UUID(), board: board, minimumCenterSpeed: 1, answer: .init(),
                answerDirection: .init(AccuracyTipSelector.referenceDirection(board)), target: [], audit: .init())
            let separation = SeparationPracticeRecord(ownerKey: owner, is3D: is3D, configuration: .init(),
                prepared: .init(fingerprint: "previous-test-bank", question: question))
            let separationRepo = LocalSeparationPracticeRepository(context: context, enqueue: { _, _ in })
            try separationRepo.save(separation)
            for kind in [TrainingSessionKind.simulatedAccuracy, TrainingSessionKind.separationPractice] {
                let bad = TrainingSession(kind: kind, ownerKey: owner)
                bad.sourceId = kind == TrainingSessionKind.simulatedAccuracy ? "accuracy2D" : "separationPractice2D"
                bad.sourcePayloadSnapshot = Data("unrelated broken history".utf8)
                context.insert(bad)
            }
            try context.saveTrainingChanges()
        } catch { preconditionFailure("Isolated recovery fixture could not be saved: \(error)") }
    }

}
