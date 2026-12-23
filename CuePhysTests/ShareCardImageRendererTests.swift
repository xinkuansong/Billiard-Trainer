import XCTest
import SwiftUI
import CoreImage
import Photos
import CuePhysWeChat
@testable import CuePhys

/// W1 regression: off-screen share-card render contract (问题集合_v9 §四.5).
///
/// Long-image revision: height is no longer a constant. The contract is now
/// (a) width is exactly `cardWidth × scale`, (b) height grows with content, and
/// (c) the card's folding rules keep height under `maxCardHeight`.
@MainActor
final class ShareCardImageRendererTests: XCTestCase {

    private func session(
        drillCount: Int,
        setsPerDrill: Int,
        note: String = ""
    ) -> TrainingSessionSummary {
        let drills = (0..<drillCount).map { index in
            TrainingSessionSummary.DrillResult(
                name: "训练项目 \(index + 1)",
                setsCount: setsPerDrill,
                madeBalls: setsPerDrill * 7,
                targetBalls: setsPerDrill * 10,
                drillId: "drill_c\(String(format: "%03d", index + 1))",
                sets: (1...max(1, setsPerDrill)).map {
                    .init(id: $0, madeBalls: 7, targetBalls: 10)
                }
            )
        }
        return TrainingSessionSummary(
            date: Date(timeIntervalSince1970: 1_700_000_000),
            planName: "力量训练 Day 1",
            durationMinutes: 48,
            completedDrills: drillCount,
            totalSets: drillCount * setsPerDrill,
            overallSuccessRate: 0.7,
            drills: drills,
            note: note
        )
    }

    private var sampleSession: TrainingSessionSummary {
        session(drillCount: 3, setsPerDrill: 4)
    }

    func test_render_producesNonNilImage_withExactWidthAndBoundedHeight() throws {
        let scale: CGFloat = 2
        let started = CFAbsoluteTimeGetCurrent()
        let image = try XCTUnwrap(
            ShareCardImageRenderer.render(
                session: sampleSession,
                theme: .defaultGreen,
                fontChoice: .system,
                hideSuccessRate: false,
                scale: scale
            ),
            "ShareCardImageRenderer must produce a non-nil UIImage"
        )
        let elapsedMs = (CFAbsoluteTimeGetCurrent() - started) * 1000

        let pixelW = Int(image.size.width * image.scale)
        let pixelH = Int(image.size.height * image.scale)

        XCTAssertEqual(pixelW, Int(ShareCardImageRenderer.cardWidth * scale), "width must be cardWidth × scale")
        XCTAssertGreaterThan(pixelH, pixelW, "long image: height must exceed width for a normal session")
        XCTAssertLessThan(
            pixelH,
            Int(ShareCardImageRenderer.maxCardHeight * scale),
            "folding rules must keep height under maxCardHeight"
        )
        XCTAssertLessThan(elapsedMs, 5_000, "render should finish in reasonable time")
    }

    func test_render_at3xScale_keepsWidthContractAndBoundedHeight() throws {
        let scale: CGFloat = 3
        let image = try XCTUnwrap(
            ShareCardImageRenderer.render(
                session: sampleSession,
                theme: .nightBlue,
                fontChoice: .rounded,
                hideSuccessRate: true,
                scale: scale
            )
        )
        let pixelW = Int(image.size.width * image.scale)
        let pixelH = Int(image.size.height * image.scale)
        XCTAssertEqual(pixelW, Int(ShareCardImageRenderer.cardWidth * scale))
        XCTAssertLessThan(pixelH, Int(ShareCardImageRenderer.maxCardHeight * scale))
    }

    /// The whole point of the long image: more content ⇒ taller export.
    func test_height_growsWithDrillCount() throws {
        let small = try XCTUnwrap(renderHeight(session(drillCount: 1, setsPerDrill: 2)))
        let large = try XCTUnwrap(renderHeight(session(drillCount: 4, setsPerDrill: 2)))
        XCTAssertGreaterThan(large, small, "more drills must produce a taller image")
    }

    func test_height_growsWhenNoteIsPresent() throws {
        let without = try XCTUnwrap(renderHeight(session(drillCount: 2, setsPerDrill: 2)))
        let with = try XCTUnwrap(
            renderHeight(session(drillCount: 2, setsPerDrill: 2, note: "今天长台准度掉得厉害，后半段调整站位后稳定了一些。"))
        )
        XCTAssertGreaterThan(with, without, "note section must add height")
    }

    /// Worst case must still be bounded — this is what replaces the old magic 480pt.
    func test_height_staysBounded_forOversizedSession() throws {
        let huge = session(drillCount: 30, setsPerDrill: 20, note: String(repeating: "复盘要点。", count: 60))
        let height = try XCTUnwrap(renderHeight(huge))
        XCTAssertLessThan(
            height,
            ShareCardImageRenderer.maxCardHeight,
            "folding rules (maxDrillCards / setGridBudget) must cap the export height"
        )
    }

    func testPhotoExportCancellationBeforeAndAfterWrite() async {
        for cancelOnAuthorization in [true, false] {
            let task = Task { @MainActor in
                var writes = 0
                do {
                    try await TrainingShareView.exportPhoto(authorize: {
                        if cancelOnAuthorization { withUnsafeCurrentTask { $0?.cancel() } }
                        return .authorized
                    }, write: {
                        writes += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                    })
                    XCTFail("Cancelled export reported success")
                } catch is CancellationError {
                    XCTAssertEqual(writes, cancelOnAuthorization ? 0 : 1)
                } catch {
                    XCTFail("Unexpected export error: \(error)")
                }
            }
            await task.value
        }
        do {
            try await TrainingShareView.exportPhoto(authorize: { .authorized }, write: { throw CancellationError() })
            XCTFail("A cancelled writer must not report success")
        } catch is CancellationError {
            XCTAssertFalse(Task.isCancelled)
        } catch {
            XCTFail("A cancelled writer was reported as a failure")
        }
    }

    func testPhotoExportDenialAndFailedWriteCanRetry() async throws {
        var writes = 0
        for (status, expected) in [(PHAuthorizationStatus.denied, PhotoExportError.denied),
                                   (.restricted, .restricted), (.notDetermined, .failed), (.authorized, .failed)] {
            do {
                try await TrainingShareView.exportPhoto(authorize: { status }, write: {
                    writes += 1
                    throw CocoaError(.fileWriteUnknown)
                })
                XCTFail("Unexpected export success")
            } catch let error as PhotoExportError {
                XCTAssertEqual(error, expected)
            }
            XCTAssertEqual(writes, status == .authorized ? 1 : 0)
        }
        try await TrainingShareView.exportPhoto(authorize: { .limited }, write: { writes += 1 })
        XCTAssertEqual(writes, 2)
    }

    func testPhotoExportOnlySuggestsSettingsForDeniedAccess() throws {
        XCTAssertNil(PhotoExportError.authorizationFailure(.authorized))
        XCTAssertNil(PhotoExportError.authorizationFailure(.limited))
        let statuses: [(PHAuthorizationStatus, PhotoExportError, CueLanguage.Key)] = [
            (.denied, .denied, .sharePhotoDenied),
            (.restricted, .restricted, .sharePhotoRestricted),
            (.notDetermined, .failed, .sharePhotoFailed)
        ]
        for (status, failure, key) in statuses {
            let actual = try XCTUnwrap(PhotoExportError.authorizationFailure(status))
            XCTAssertEqual(actual, failure)
            XCTAssertEqual(TrainingShareView.message(for: actual, savingPhoto: true), key)
        }
        for language in CueLanguage.available {
            let restricted = language.text(.sharePhotoRestricted)
            XCTAssertFalse(restricted.isEmpty)
            XCTAssertFalse(restricted.contains("{app}"))
            XCTAssertNotEqual(restricted, language.text(.sharePhotoDenied))
            XCTAssertNotEqual(restricted, language.text(.sharePhotoFailed))
        }
    }

    func test_sizeConstants_matchPreviewContract() {
        XCTAssertEqual(ShareCardImageRenderer.cardWidth, 375)
        XCTAssertEqual(ShareCardImageRenderer.maxCardHeight, 3_000)
    }

    #if DEBUG
    func testSharePercentMatchesLessonSummaryAndHistory() {
        for (made, total, label) in [(2, 15, "13%"), (2, 105, "2%"), (2, 155, "1%"),
                                     (4, 15, "27%"), (4, 105, "4%"), (4, 155, "3%"),
                                     (0, 10, "0%"), (10, 10, "100%")] {
            XCTAssertEqual(BTShareCard.percentLabel(made: made, target: total), label)
        }
    }

    func testShareErrorsUseTheOperationAndKeepSDKTextPrivate() {
        let cases: [(Error, CueLanguage.Key)] = [
            (WeChatShareError.notInstalled, .shareWeChatMissing),
            (WeChatShareError.unavailable, .shareWeChatUnavailable),
            (WeChatShareError.busy, .shareWeChatBusy),
            (WeChatShareError.invalidImage, .shareInvalidImage),
            (WeChatShareError.imageTooLarge, .shareLargeImage),
            (WeChatShareError.unconfirmed, .shareWeChatUnconfirmed),
            (PhotoExportError.denied, .sharePhotoDenied),
            (PhotoExportError.failed, .sharePhotoFailed)
        ]
        for (error, key) in cases {
            XCTAssertEqual(TrainingShareView.message(for: error, savingPhoto: error is PhotoExportError), key)
        }
        let unknown = NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "未处理原文"])
        XCTAssertEqual(TrainingShareView.message(for: unknown, savingPhoto: true), .sharePhotoFailed)
        XCTAssertEqual(TrainingShareView.message(for: unknown, savingPhoto: false), .shareWeChatUnavailable)
    }

    func test_render_longHistoryNames_preservesSnapshotOrderAcrossLanguages() throws {
        // Start at the card boundary. The old labels differ from today's drill catalog.
        // Keep the two result identities and order fixed, even though c025 sorts before c029.
        let firstName = "定杆分离角精确控制 · Stop shots"
        let secondName = "薄球分离角感知 · Thin cuts"
        let first = TrainingSessionSummary.DrillResult(
            name: firstName, setsCount: 2, madeBalls: 16, targetBalls: 20, drillId: "drill_c029",
            sets: [.init(id: 1, madeBalls: 9, targetBalls: 10), .init(id: 2, madeBalls: 7, targetBalls: 10)])
        let second = TrainingSessionSummary.DrillResult(
            name: secondName, setsCount: 1, madeBalls: 5, targetBalls: 10, drillId: "drill_c025",
            sets: [.init(id: 1, madeBalls: 5, targetBalls: 10)])
        XCTAssertNotEqual(first.id, second.id)
        let note = "第一项 16/20，第二组有点急。\n薄球 5/10 · Slow down，記得停頓。"
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        var exports = Set<Data>()
        for (language, title, overview, details, notes) in [
            (CueLanguage.simplified, "分离角训练", "成绩概览", "训练明细", "训练心得"),
            (.traditional, "分離角訓練", "成績概覽", "訓練明細", "訓練心得"),
            (.english, "Separation angles", "Results", "Drill breakdown", "Training notes")
        ] {
            let input = TrainingSessionSummary(
                date: date, planName: language.historyCategory(.separation), durationMinutes: 24,
                completedDrills: 2, totalSets: 3, overallSuccessRate: 21.0 / 30.0,
                drills: [first, second], note: note)
            XCTAssertEqual(input.planName, title)
            XCTAssertEqual(language.text(.shareOverview), overview)
            XCTAssertEqual(language.text(.summaryDetails), details)
            XCTAssertEqual(language.text(.trainingNotes), notes)
            let image = try XCTUnwrap(ShareCardImageRenderer.render(
                session: input, theme: .paper, language: language, scale: 3))
            let png = try XCTUnwrap(image.pngData())
            let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
            attachment.name = "share-history-long-\(language.rawValue)"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTAssertTrue(exports.insert(png).inserted, language.rawValue)
            let decoded = try XCTUnwrap(UIImage(data: png)?.cgImage)
            XCTAssertEqual(decoded.width, 1125)
            XCTAssertGreaterThan(decoded.height, decoded.width)
            XCTAssertLessThanOrEqual(decoded.height, Int(ShareCardImageRenderer.maxCardHeight * 3))
            let footer = try XCTUnwrap(decoded.cropping(to: CGRect(
                x: 0, y: decoded.height - 450, width: decoded.width, height: 450)))
            XCTAssertEqual(try decodedQRCode(footer), ShareCardProductQRCode.destination)

            XCTAssertEqual(input.date, date)
            XCTAssertEqual(input.drills.map(\.id), [first.id, second.id])
            XCTAssertEqual(input.drills.map(\.drillId), ["drill_c029", "drill_c025"])
            XCTAssertEqual(input.drills.map(\.name), [firstName, secondName])
            XCTAssertEqual(input.drills.map(\.setsCount), [2, 1])
            XCTAssertEqual(input.drills.flatMap(\.sets).map(\.id), [1, 2, 1])
            XCTAssertEqual(input.drills.flatMap(\.sets).map(\.madeBalls), [9, 7, 5])
            XCTAssertEqual(input.totalBallsMade, 21)
            XCTAssertEqual(input.totalBallsTarget, 30)
            XCTAssertEqual(BTShareCard.percentLabel(made: input.totalBallsMade, target: input.totalBallsTarget), "70%")
            XCTAssertEqual(input.note, note)
        }
    }

    func testShareScoreLabelDistinguishesRecordedUnits() throws {
        var input = sampleSession
        XCTAssertEqual(input.madeLabel(in: .simplified), "进球")
        let made = input.totalBallsMade
        input.includesNonBallScores = true
        XCTAssertEqual(input.madeLabel(in: .simplified), "成功数")
        XCTAssertEqual(input.madeLabel(in: .traditional), "成功數")
        XCTAssertEqual(input.madeLabel(in: .english), "Successes")
        XCTAssertEqual(input.totalBallsMade, made)
        let image = try XCTUnwrap(ShareCardImageRenderer.render(
            session: input, theme: .paper, fontChoice: .system, hideSuccessRate: false,
            language: .simplified, scale: 2))
        let file = XCTAttachment(image: image)
        file.name = "lesson-share-mixed-zh-Hans"
        file.lifetime = .keepAlways
        add(file)
    }

    func testShareExportPreservesSetUnitsAndUnknownRecords() throws {
        typealias Drill = TrainingSessionSummary.DrillResult
        let groups = [["球"], ["局"], ["次"], ["球", "次", "局", "旧单位", ""]]
        let names = ["A", "B", "C", "D"]
        let drills = groups.enumerated().map { index, units in
            Drill(name: names[index], setsCount: units.count, madeBalls: 3 * units.count,
                  targetBalls: 10 * units.count, sets: units.enumerated().map { offset, unit in
                Drill.SetResult(id: offset + 1, madeBalls: 3, targetBalls: 10, unitLabel: unit)
            })
        }
        let input = TrainingSessionSummary(date: Date(timeIntervalSince1970: 1_700_000_000),
                                           planName: "旧记录 · Mixed", durationMinutes: 48,
                                           completedDrills: drills.count, totalSets: 8,
                                           overallSuccessRate: 0.3, drills: drills, includesNonBallScores: true)
        for language in CueLanguage.allCases {
            for hidden in [false, true] {
                let image = try XCTUnwrap(ShareCardImageRenderer.render(
                    session: input, theme: .paper, fontChoice: .system, hideSuccessRate: hidden,
                    language: language, scale: 3))
                let cg = try XCTUnwrap(image.cgImage)
                XCTAssertEqual(cg.width, 1125)
                XCTAssertLessThanOrEqual(image.size.height, ShareCardImageRenderer.maxCardHeight)
                let footer = try XCTUnwrap(cg.cropping(to: CGRect(x: 0, y: cg.height - 450, width: cg.width, height: 450)))
                XCTAssertEqual(try decodedQRCode(footer), ShareCardProductQRCode.destination)
                let file = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
                file.name = "lesson-units-export-\(language.rawValue)-\(hidden ? "private" : "rates")"
                file.lifetime = .keepAlways
                add(file)
            }
        }
        XCTAssertEqual(input.drills.map { $0.sets.map(\.unitLabel) }, groups)
    }

    func testLongMixedShareKeepsFoldedSetsAndFooterInBounds() throws {
        typealias Drill = TrainingSessionSummary.DrillResult
        let units = ["次", "局", "球"]
        let drills: [Drill] = (0..<9).map { index in
            let sets = (1...20).map { number in
                Drill.SetResult(id: number, madeBalls: 12, targetBalls: 15,
                                unitLabel: units[index % units.count])
            }
            return Drill(name: "Practice \(index + 1) · Position play", setsCount: sets.count,
                         madeBalls: 240, targetBalls: 300, drillId: "drill_c010", sets: sets)
        }
        let input = TrainingSessionSummary(date: Date(timeIntervalSince1970: 1_700_000_000),
                                           planName: "练习 · Practice", durationMinutes: 90,
                                           completedDrills: drills.count, totalSets: 180, overallSuccessRate: 0.8,
                                           drills: drills, note: String(repeating: "复盘 · Slow stroke. ", count: 60),
                                           includesNonBallScores: true)
        for language in CueLanguage.allCases {
            let image = try XCTUnwrap(ShareCardImageRenderer.render(
                session: input, theme: .paper, fontChoice: .rounded, hideSuccessRate: false,
                language: language, scale: 3))
            let file = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
            file.name = "lesson-units-long-\(language.rawValue)"
            file.lifetime = .keepAlways
            add(file)
            let cg = try XCTUnwrap(image.cgImage)
            XCTAssertEqual(cg.width, 1125)
            XCTAssertLessThanOrEqual(image.size.height, ShareCardImageRenderer.maxCardHeight, language.rawValue)
            XCTAssertLessThanOrEqual(cg.height, 8192, language.rawValue)
            let footer = try XCTUnwrap(cg.cropping(to: CGRect(x: 0, y: cg.height - 450, width: cg.width, height: 450)))
            XCTAssertEqual(try decodedQRCode(footer), ShareCardProductQRCode.destination)
        }
    }

    func testShareExportUsesSelectedLanguageAndPreservesMixedSnapshots() throws {
        let input = session(drillCount: 9, setsPerDrill: 17, note: "原文 {count} · 慢 slow ⚪️")
        var hashes = Set<Data>()
        for language in CueLanguage.allCases {
            let date = BTShareCard.dateLabel(input.date, language: language)
            XCTAssertEqual(date.contains("年"), language != .english)
            for hidden in [false, true] {
                let image = try XCTUnwrap(ShareCardImageRenderer.render(
                    session: input, theme: .paper, fontChoice: .rounded, hideSuccessRate: hidden,
                    language: language, scale: 3))
                let cg = try XCTUnwrap(image.cgImage)
                XCTAssertEqual(cg.width, 1125)
                XCTAssertLessThanOrEqual(image.size.height, ShareCardImageRenderer.maxCardHeight)
                let footer = try XCTUnwrap(cg.cropping(to: CGRect(x: 0, y: cg.height - 450, width: cg.width, height: 450)))
                XCTAssertEqual(try decodedQRCode(footer), ShareCardProductQRCode.destination)
                let file = XCTAttachment(image: image)
                file.name = "share-export-\(language.rawValue)-\(hidden ? "private" : "rates")"
                file.lifetime = .keepAlways
                add(file)
                XCTAssertTrue(hashes.insert(try XCTUnwrap(image.pngData())).inserted)
            }
        }
        XCTAssertEqual(input.planName, "力量训练 Day 1")
        XCTAssertEqual(input.note, "原文 {count} · 慢 slow ⚪️")
    }
    #endif

    func test_productQRCode_decodesToVerifiedProductPage() throws {
        let image = try XCTUnwrap(ShareCardProductQRCode.image)
        XCTAssertEqual(try decodedQRCode(image), "https://youbilliards.com/products/cuephys/")
    }

    func test_allThemesAndFonts_keepLongImageAndReadableQRCodeAfterWeChatEncoding() throws {
        let long = session(drillCount: 12, setsPerDrill: 18, note: String(repeating: "保持出杆稳定，复盘节奏。", count: 30))
        for theme in ShareCardTheme.allCases {
            for font in ShareCardFont.allCases {
                let image = try XCTUnwrap(ShareCardImageRenderer.render(session: long, theme: theme,
                    fontChoice: font, hideSuccessRate: font == .rounded, scale: 3))
                let encoded = try WeChatShareImage(image: image)
                let decoded = try XCTUnwrap(UIImage(data: encoded.data)?.cgImage)
                XCTAssertEqual(decoded.width, 1125)
                XCTAssertEqual(decoded.height, image.cgImage?.height)
                XCTAssertLessThan(image.size.height, ShareCardImageRenderer.maxCardHeight)
                // Scan the full footer at its original pixels, as when zooming
                // the long image in WeChat. No resampling or QR substitution.
                let footer = try XCTUnwrap(decoded.cropping(to: CGRect(x: 0,
                    y: max(0, decoded.height - 450), width: decoded.width, height: min(450, decoded.height))))
                XCTAssertEqual(try decodedQRCode(footer), ShareCardProductQRCode.destination,
                               "\(theme.rawValue) / \(font.rawValue)")
                let attachment = XCTAttachment(image: UIImage(cgImage: decoded))
                attachment.name = "share-\(theme.rawValue)-\(font.rawValue)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
    }

    private func decodedQRCode(_ image: CGImage) throws -> String? {
        // Vision's inference context is unavailable on this simulator Runtime.
        // Decode the actual QR pixels with the software QR reader instead.
        let detector = try XCTUnwrap(CIDetector(ofType: CIDetectorTypeQRCode,
            context: CIContext(options: [.useSoftwareRenderer: true]),
            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
        return (detector.features(in: CIImage(cgImage: image)).first as? CIQRCodeFeature)?.messageString
    }

    func test_paperTheme_isLightAndRenders() throws {
        XCTAssertTrue(ShareCardTheme.paper.isLight)
        XCTAssertFalse(ShareCardTheme.defaultGreen.isLight)
        XCTAssertEqual(ShareCardTheme.allCases.first, .paper, "浅色 must be the default / first swatch")

        let image = try XCTUnwrap(
            ShareCardImageRenderer.render(
                session: sampleSession,
                theme: .paper,
                fontChoice: .system,
                hideSuccessRate: false,
                scale: 2
            )
        )
        XCTAssertEqual(Int(image.size.width * image.scale), Int(ShareCardImageRenderer.cardWidth * 2))
    }

    /// Points, not pixels — comparisons are scale-independent.
    private func renderHeight(_ session: TrainingSessionSummary) -> CGFloat? {
        ShareCardImageRenderer.render(
            session: session,
            theme: .defaultGreen,
            fontChoice: .system,
            hideSuccessRate: false,
            scale: 1
        )?.size.height
    }
}

/// Derived share-card statistics. These feed user-visible numbers, so
/// "no target recorded" must stay distinguishable from "0% success".
final class TrainingSessionSummaryStatsTests: XCTestCase {

    private func summary(sets: [(made: Int, target: Int)]) -> TrainingSessionSummary {
        let results = sets.enumerated().map { index, value in
            TrainingSessionSummary.DrillResult.SetResult(
                id: index + 1, madeBalls: value.made, targetBalls: value.target
            )
        }
        let drill = TrainingSessionSummary.DrillResult(
            name: "测试项目",
            setsCount: results.count,
            madeBalls: sets.reduce(0) { $0 + $1.made },
            targetBalls: sets.reduce(0) { $0 + $1.target },
            drillId: "drill_c001",
            sets: results
        )
        return TrainingSessionSummary(
            date: Date(timeIntervalSince1970: 1_700_000_000),
            planName: "测试",
            durationMinutes: 10,
            completedDrills: 1,
            totalSets: results.count,
            overallSuccessRate: 0,
            drills: [drill]
        )
    }

    func test_unscoredSets_areNotTreatedAsZeroPercent() {
        let s = summary(sets: [(0, 0), (0, 0), (0, 0)])
        XCTAssertFalse(s.hasScoredBalls, "no target balls at all ⇒ success rate is undefined, not 0%")
        XCTAssertTrue(s.scoredSetRates.isEmpty)
        XCTAssertNil(s.bestSet, "an unscored set must not be reported as the best set")
        XCTAssertNil(s.setRateStdDev)
    }

    func test_setGrid_isSuppressedWhenNothingWasRecorded() {
        let blank = try? XCTUnwrap(summary(sets: [(0, 0), (0, 0), (0, 0)]).drills.first)
        XCTAssertEqual(blank?.hasRecordedSetData, false, "all-zero sets carry no information")

        let partial = try? XCTUnwrap(summary(sets: [(0, 0), (3, 0)]).drills.first)
        XCTAssertEqual(partial?.hasRecordedSetData, true, "made balls without a target are still data")
    }

    func test_bestSet_picksHighestRate_notHighestMadeCount() {
        let s = summary(sets: [(9, 20), (5, 5), (7, 10)])
        XCTAssertEqual(s.bestSet?.madeBalls, 5)
        XCTAssertEqual(s.bestSet?.targetBalls, 5)
    }

    func test_stdDev_isZeroForIdenticalSets_andNilForSingleSet() {
        XCTAssertNil(summary(sets: [(7, 10)]).setRateStdDev, "one scored set has no spread")
        let flat = try? XCTUnwrap(summary(sets: [(7, 10), (7, 10), (7, 10)]).setRateStdDev)
        XCTAssertEqual(flat ?? -1, 0, accuracy: 1e-9)
    }

    func test_stdDev_matchesPopulationFormula() throws {
        // rates 0.2 / 0.8 → mean 0.5, population σ = 0.3
        let spread = try XCTUnwrap(summary(sets: [(2, 10), (8, 10)]).setRateStdDev)
        XCTAssertEqual(spread, 0.3, accuracy: 1e-9)
    }
}

extension ShareCardImageRendererTests {
    func testHandbookExactScoreRoundingAcrossStatsAndShare() {
        let samples = [(4, 155, 3), (4, 105, 4), (4, 15, 27), (2, 105, 2), (2, 155, 1),
                       (1, 8, 13), (23, 40, 58), (29, 100, 29), (1, 200, 1), (1, 201, 0),
                       (199, 200, 100), (0, 10, 0), (10, 10, 100), (Int.max, Int.max, 100)]
        for (made, target, expected) in samples {
            let score = StatisticsInsights.Score(made: made, target: target)
            XCTAssertEqual(score.percent, expected, "\(made)/\(target)")
            XCTAssertEqual(BTShareCard.percentLabel(made: made, target: target), "\(expected)%")
        }
        XCTAssertNil(StatisticsInsights.Score().percent)
        XCTAssertEqual(BTShareCard.percentLabel(made: 0, target: 0), "—")
        XCTAssertNil(TrainingSuccessRate.percent(made: -1, target: 10))
        XCTAssertNil(TrainingSuccessRate.percent(made: Int.max, target: 1))
    }
}
