import XCTest
@testable import CuePhys

final class TrainingSummaryBuilderTests: XCTestCase {
    private let id = UUID()
    private let owner = "account:a"
    private let start = Date(timeIntervalSince1970: 1_795_795_200)

    private func source(kind: String, payload: Data? = nil, note: String = "快照",
                        sourceKind: String? = nil, sourceID: String? = nil, payloadVersion: Int? = nil,
                        answers: [TrainingCognitiveAnswer] = []) -> TrainingSummarySource {
        .init(key: .init(ownerKey: owner, id: id), revision: UUID(), kind: kind,
              date: start, durationMinutes: 12, note: note,
              payloadVersion: payloadVersion, payload: payload, cognitiveAnswers: answers,
              origin: .init(sourceKind: sourceKind, sourceID: sourceID), drills: [])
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

    func testEmptyToolNoteLocalizesOnlyTheGeneratedTitleAcrossCacheRoundTrip() throws {
        let input = source(kind: "tool", note: "")
        let row = TrainingSummaryBuilder.build(input)
        let data = try JSONEncoder().encode(row)
        let cached = try JSONDecoder().decode(TrainingRecordSummary.self, from: data)
        XCTAssertEqual(cached, row)
        XCTAssertEqual(cached.usesToolTitleFallback, true)
        XCTAssertEqual(cached.title, "工具使用")
        XCTAssertEqual(cached.displayedToolTitle(language: .simplified), "工具使用")
        #if DEBUG
        XCTAssertEqual(cached.displayedToolTitle(language: .traditional), "工具使用")
        XCTAssertEqual(cached.displayedToolTitle(language: .english), "Tool use")
        #endif
        XCTAssertEqual(input.note, "")
        XCTAssertTrue(cached.appearsInHistory)
        XCTAssertTrue(cached.countsInMonthlyOverview)
        XCTAssertFalse(cached.countsTowardGoal)
        let monthly = try JSONDecoder().decode(TrainingMonthlyRecord.self, from: data)
        let statistics = try JSONDecoder().decode(TrainingStatisticsRecord.self, from: data)
        XCTAssertEqual(monthly.state, .recorded)
        XCTAssertEqual(monthly.reportingDate, .instant(start))
        XCTAssertEqual(monthly.durationMinutes, input.durationMinutes)
        XCTAssertEqual(statistics.key, input.key)
        XCTAssertEqual(statistics.kind, input.kind)
        XCTAssertEqual(statistics.reportingDate, monthly.reportingDate)
        XCTAssertEqual(statistics.durationMinutes, monthly.durationMinutes)
        XCTAssertFalse(statistics.countsTowardGoal)
    }

    #if DEBUG
    func testOnlyMarkedToolsWithUnchangedTitlesFollowLanguage() throws {
        for entry in ToolUsageEntry.allCases {
            for name in [entry.displayNameZh, entry.displayNameZh + " ②"] {
                let row = TrainingSummaryBuilder.build(source(kind: "tool", note: name,
                    sourceKind: ToolUsageEntry.sourceKind, sourceID: entry.rawValue))
                let cached = try JSONDecoder().decode(TrainingRecordSummary.self, from: JSONEncoder().encode(row))
                XCTAssertEqual(cached.title, name)
                for language in CueLanguage.allCases {
                    XCTAssertEqual(cached.displayedToolTitle(language: language),
                                   name == entry.displayNameZh ? entry.title(in: language) : name)
                }
            }
        }
    }

    func testHistoryPracticeTitlesRequireMatchingKindAndExactViewSuffix() {
        let projects: [(TrainingReadKind, TrainingProject)] = [
            (.simulatedAccuracy, .accuracy), (.separationPractice, .separation),
            (.twoBallPractice, .twoBall), (.threeBallPractice, .threeBall), (.kBallPractice, .kBall),
            (.kickPractice, .kick), (.bankPractice, .bank), (.defensePractice, .defense),
            (.massePractice, .masse), (.jumpPractice, .jump)
        ]
        for language in CueLanguage.allCases {
            for (kind, project) in projects {
                for suffix in ["", " · 2D", " · 3D", " · 2D+3D", " · 混合视图"] {
                    let name = project.title + suffix
                    let expected = language == .simplified ? project.title : project.displayTitle(language: language)
                    XCTAssertEqual(language.practiceRecordTitle(name, kind: kind),
                                   expected + (suffix == " · 混合视图" ? " · 2D+3D" : suffix))
                    XCTAssertEqual(language.practiceRecordTitle(name, kind: .tool), name)
                }
            }
            XCTAssertEqual(language.practiceRecordTitle("分离角练习 · 旧版", kind: .separationPractice), "分离角练习 · 旧版")
            XCTAssertEqual(language.practiceRecordTitle("角度练习 · 2D", kind: .cognitive, quiz: "aimPoint2D"), "角度练习 · 2D")
            XCTAssertEqual(language.practiceRecordTitle("账号数据隔离夹具", kind: .cognitive, quiz: "scene2D"), "账号数据隔离夹具")
        }
        XCTAssertEqual(CueLanguage.english.practiceRecordTitle("角度练习 · 混合视图", kind: .cognitive, quiz: "scene2D"),
                       CueLanguage.english.text(.sceneAngle) + " · 2D+3D")
        XCTAssertEqual(CueLanguage.traditional.practiceRecordTitle("角度预测", kind: .cognitive, quiz: "geometric"),
                       CueLanguage.traditional.text(.historyCognitivePrediction))
    }
    #endif

    func testToolTitlesKeepLiteralNotesAndUnmarkedLegacySnapshots() throws {
        for note in ["工具使用", " ", "自由击球", "  My tool  "] {
            let row = TrainingSummaryBuilder.build(source(kind: "tool", note: note))
            let data = try JSONEncoder().encode(row)
            let cached = try JSONDecoder().decode(TrainingRecordSummary.self, from: data)
            XCTAssertNil(cached.usesToolTitleFallback)
            XCTAssertEqual(cached.title, note)
            for language in CueLanguage.allCases {
                XCTAssertEqual(cached.displayedToolTitle(language: language), note)
            }
        }

        let empty = TrainingSummaryBuilder.build(source(kind: "tool", note: ""))
        let data = try JSONEncoder().encode(empty)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNotNil(object.removeValue(forKey: "usesToolTitleFallback"))
        for title in ["工具使用", ""] {
            object["title"] = title
            let old = try JSONSerialization.data(withJSONObject: object)
            let legacy = try JSONDecoder().decode(TrainingRecordSummary.self, from: old)
            XCTAssertNil(legacy.usesToolTitleFallback)
            for language in CueLanguage.allCases {
                XCTAssertEqual(legacy.displayedToolTitle(language: language), title)
            }
        }
        let other = TrainingSummaryBuilder.build(source(kind: "drill", note: ""))
        XCTAssertNil(other.usesToolTitleFallback)
        XCTAssertEqual(other.title, "")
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

extension TrainingSummaryBuilderTests {
    func testLegacySimulationDetailsRemainOpaque() throws {
        let data = Data(#"{"detail":"1题 · 进球 1","activeMinutes":9,"facts":{"future":42}}"#.utf8)
        let legacy = try JSONDecoder().decode(TrainingSimulationSummary.self, from: data)
        XCTAssertNil(legacy.facts)
        XCTAssertEqual(legacy.activeMinutes, 9)
        for language in CueLanguage.allCases {
            XCTAssertEqual(legacy.displayedDetail(kind: "simulatedAccuracy", language: language), "1题 · 进球 1")
        }
        XCTAssertThrowsError(try JSONDecoder().decode(TrainingSimulationSummary.self, from: Data(#"{"detail":7}"#.utf8)))
    }

    #if DEBUG
    func testSimulationNumbersRoundTripWithoutReplacingSnapshots() throws {
        struct OldSummary: Decodable { let detail: String; let activeMinutes: Int? }
        let examples: [(String, TrainingSimulationFacts, String, String)] = [
            ("simulatedAccuracy", .accuracy(3, made: 2), "3题 · 进球 2", "2 made"),
            ("separationPractice", .separation(3, scored: 2, mean: 75.01), "已练 3 题 · 首杆均分 75.0 · 已评分 2题", "Questions scored 2"),
            ("separationPractice", .separation(1, scored: 0, mean: nil), "已练 1 题 · 未评分 · 已评分 0题", "Not scored"),
            ("twoBallPractice", .trajectory(1, skipped: 2, mean: 33.900000000000006),
             "轨迹走位 · 已练1题 · 首答均分 33.9 · 跳过2条", "Paths skipped 2"),
            ("twoBallPractice", .comfort(4, mean: 32), "自由走位 · 已评分4题 · 首答均分 32.0", "Play position · Questions scored 4 · Avg. first-attempt score 32.0"),
            ("twoBallPractice", .difficulty(3, valid: 2, mean: 0.4123),
             "自由走位 · 有效2/3题 · 旧版难度 0.412（越低越好）", "0.412"),
            ("threeBallPractice", .threeBall(2, mean: nil), "已练2题 · 首答均分 —", "—"),
            ("defensePractice", .defense(8, mean: 80.1), "已练8题 · 防守均分 80.1", "80.1"),
            ("kBallPractice", .rate(0, successful: 0), "已练0题 · 成功率 —", "—"),
            ("kickPractice", .rate(2, successful: 1), "已练2题 · 成功率 50.0%", "50.0%"),
            ("bankPractice", .rate(3, successful: 2), "已练3题 · 成功率 66.7%", "66.7%"),
            ("massePractice", .spatial(4, successful: 1), "已练4题 · 成功1题 · 成功率 25.0%", "25.0%"),
            ("jumpPractice", .spatial(2, successful: 0), "已练2题 · 成功0题 · 成功率 0.0%", "0.0%")
        ]
        for (kind, facts, raw, english) in examples {
            let input = TrainingSimulationReadInput(key: .init(ownerKey: owner, id: id), kind: kind,
                compatible: true, hasAnswers: true, startedAt: start, title: "旧标题",
                detail: raw, activeMinutes: 5, facts: facts)
            let row = TrainingSummaryBuilder.build(source(kind: kind), simulation: input)
            let snapshot = try XCTUnwrap(row.simulation)
            XCTAssertEqual(row.title, "旧标题")
            XCTAssertNotNil(snapshot.facts, kind)
            XCTAssertEqual(snapshot.displayedDetail(kind: kind, language: .simplified), raw)
            let en = snapshot.displayedDetail(kind: kind, language: .english)
            XCTAssertNotEqual(en, raw, kind)
            XCTAssertTrue(en.contains(english), en)
            XCTAssertFalse(en.contains("{"), en)
            XCTAssertNotEqual(snapshot.displayedDetail(kind: kind, language: .traditional), raw)
            XCTAssertEqual(snapshot.displayedDetail(kind: "unknown", language: .english), raw)
            let bytes = try JSONEncoder().encode(snapshot)
            XCTAssertEqual(try JSONDecoder().decode(TrainingSimulationSummary.self, from: bytes), snapshot)
            let old = try JSONDecoder().decode(OldSummary.self, from: bytes)
            XCTAssertEqual(old.detail, raw)
            XCTAssertEqual(old.activeMinutes, 5)
        }
    }

    func testSimulationFactsRejectInvalidInputsAndKeepDisplayPrecision() {
        let detail = "轨迹走位 · 已练1题 · 首答均分 33.9 · 跳过2条"
        let facts = TrainingSimulationFacts.trajectory(1, skipped: 2, mean: 33.900000000000006)
        XCTAssertEqual(facts.validated(against: detail, kind: "twoBallPractice"), .trajectory(1, skipped: 2, mean: 33.9))
        XCTAssertNil(facts.validated(against: detail + "·用户原文", kind: "twoBallPractice"))
        XCTAssertNil(TrainingSimulationFacts.accuracy(2, made: 3).validated(against: "2题 · 进球 3", kind: "simulatedAccuracy"))
        XCTAssertNil(TrainingSimulationFacts.threeBall(2, mean: .infinity).validated(against: "已练2题 · 首答均分 inf", kind: "threeBallPractice"))
    }
    #endif
}
