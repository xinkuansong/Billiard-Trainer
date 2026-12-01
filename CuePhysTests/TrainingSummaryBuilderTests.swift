import XCTest
@testable import CuePhys

final class TrainingSummaryBuilderTests: XCTestCase {
    private let id = UUID()
    private let owner = "account:a"
    private let start = Date(timeIntervalSince1970: 1_795_795_200)

    private func source(kind: String, payload: Data? = nil, note: String = "快照",
                        sourceKind: String? = nil, payloadVersion: Int? = nil,
                        answers: [TrainingCognitiveAnswer] = []) -> TrainingSummarySource {
        .init(key: .init(ownerKey: owner, id: id), revision: UUID(), kind: kind,
              date: start, durationMinutes: 12, note: note,
              payloadVersion: payloadVersion, payload: payload, cognitiveAnswers: answers,
              origin: .init(sourceKind: sourceKind), drills: [])
    }

    private func answer(offset: Double, first: Bool, error: Double?, owner: String = "account:a",
                        sessionID: UUID? = nil) -> TrainingCognitiveAnswer {
        .init(key: .init(ownerKey: owner, id: UUID()), sessionID: sessionID ?? id,
              date: start.addingTimeInterval(offset), quizType: "aimPoint2D", firstAnswer: first,
              measurementError: error, measurementUnit: "mm", measurementThreshold: 2,
              cohort: "test-v2", pocketType: "corner", angle: 30, hasMetadata: true,
              projectTitle: nil, observedViews: [])
    }

    func testTenSimulationKindsRejectMissingAndCorruptPayloadsWithoutCountingActivity() {
        let simulated = TrainingReadKind.allCases.filter(\.requiresPayloadValidation)
        XCTAssertEqual(simulated.count, 10)
        for kind in simulated {
            for payload in [nil, Data("not a record".utf8)] {
                let value = TrainingSummaryBuilder.build(source(kind: kind.rawValue, payload: payload))
                XCTAssertEqual(value.state, .unreadable, kind.rawValue)
                XCTAssertFalse(value.appearsInHistory)
                XCTAssertFalse(value.countsInMonthlyOverview)
                XCTAssertNil(value.measurement)
            }
        }
    }

    func testCognitiveOwnershipFirstAnswersAndCrossDayOrdering() {
        let nextDay = 25.0 * 3_600
        let answers = [answer(offset: nextDay, first: false, error: 0),
                       answer(offset: 1, first: true, error: 1),
                       answer(offset: 2, first: true, error: nil),
                       answer(offset: 3, first: true, error: 5),
                       answer(offset: nextDay * 2, first: true, error: 0, owner: "account:b"),
                       answer(offset: nextDay * 3, first: true, error: 0, sessionID: UUID())]
        let value = TrainingSummaryBuilder.build(source(kind: "cognitive", answers: answers))
        XCTAssertEqual(value.state, .recorded)
        XCTAssertEqual(value.historyDayDate, .instant(start))
        XCTAssertEqual(value.historySortDate, .instant(start.addingTimeInterval(nextDay)))
        XCTAssertEqual(value.measurement?.firstAnswerCount, 3)
        XCTAssertEqual(value.measurement?.measuredAnswerCount, 2)
        XCTAssertEqual(value.measurement?.averageError, 3)
        XCTAssertEqual(value.measurement?.accurateRate, 1.0 / 3.0)
        XCTAssertEqual(value.measurement?.quizType, "aimPoint2D")
        XCTAssertEqual(value.title, "快照")
    }

    func testEmptyCognitiveSessionAndUnknownKindPreserveExistingActivityRule() {
        for kind in ["drill", "cognitive", "tool", "futureKind"] {
            let value = TrainingSummaryBuilder.build(source(kind: kind, payload: Data([0xFF])))
            XCTAssertEqual(value.state, .recorded, kind)
            XCTAssertTrue(value.countsInMonthlyOverview, kind)
        }
        let cognitive = TrainingSummaryBuilder.build(source(kind: "cognitive"))
        XCTAssertNil(cognitive.measurement?.averageError)
        XCTAssertNil(cognitive.measurement?.accurateRate)
    }

    func testManualDateAndInvalidPayloadFallback() throws {
        let payload = try JSONEncoder().encode(ManualTrainingSource(year: 2026, month: 3, day: 4))
        let good = TrainingSummaryBuilder.build(source(kind: "drill", payload: payload,
            sourceKind: "manualTraining", payloadVersion: 1))
        XCTAssertEqual(good.reportingDate, .manual(year: 2026, month: 3, day: 4, fallback: start))
        XCTAssertEqual(good.historyDayDate, good.reportingDate)
        for version in [nil, 2] as [Int?] {
            let incompatible = TrainingSummaryBuilder.build(source(kind: "drill", payload: payload,
                sourceKind: "manualTraining", payloadVersion: version))
            XCTAssertEqual(incompatible.reportingDate, .instant(start))
            XCTAssertEqual(incompatible.state, .recorded)
        }
    }
}
