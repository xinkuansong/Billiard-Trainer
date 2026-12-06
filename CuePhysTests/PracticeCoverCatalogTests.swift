import XCTest
@testable import CuePhys

/// v28 W1：route → PracticeCoverVisual 全覆盖，禁止 generic fallback。
final class PracticeCoverCatalogTests: XCTestCase {

    func testOfficialRoutesIncludeBothAccuracyModes() {
        XCTAssertEqual(PracticeCoverCatalog.officialRoutes.count, 32)
        for route in [AngleRoute.accuracy2D, .accuracy3D] {
            XCTAssertTrue(PracticeCoverCatalog.officialRoutes.contains(route))
            let layout = PracticeCoverCatalog.visual(for: route).layout
            XCTAssertTrue(layout.ghosts.isEmpty)
            XCTAssertEqual(layout.segments.count, 1)
            XCTAssertEqual(layout.segments.first?.style, .aim)
        }
    }

    func testEveryOfficialRouteHasExplicitVisualWithoutFallback() {
        for route in PracticeCoverCatalog.officialRoutes {
            let visual = PracticeCoverCatalog.visual(for: route)
            let layout = visual.layout
            XCTAssertFalse(layout.balls.isEmpty, "\(route) cover must place at least one ball")
            XCTAssertFalse(layout.tintTopKey.isEmpty)
            // palette(for:) preconditions on unknown keys — exercising it is the fallback guard.
            _ = PracticeCoverCatalog.palette(for: layout.tintTopKey)
        }
    }

    func testLearnRoutesUseGeometricKind() {
        let learn: [AngleRoute] = [
            .aimingPrinciple, .aimingMethods, .aimingCorrection, .spinAndEnglish,
            .angleDynamic, .pocketTolerance, .separationAngleAtlas, .cushionEnglishAtlas, .ballFeel, .contactPointTable,
        ]
        for route in learn {
            XCTAssertTrue(
                PracticeCoverCatalog.visual(for: route).isGeometric,
                "\(route) must be geometric (学区)"
            )
        }
    }

    func testTrainPlaySolveUseTablePreview() {
        let routes: [AngleRoute] = [
            .geometricQuiz, .sceneAiming2D, .sceneAiming3D, .aimPointTraining,
            .aimPointScene2D, .aimPointScene3D,
            .shotSimulation, .positionPlayComposer, .freePlay, .ballExtraction,
            .positionPlaySolver, .planThree, .bankShot, .diamondSystem,
        ]
        for route in routes {
            XCTAssertFalse(
                PracticeCoverCatalog.visual(for: route).isGeometric,
                "\(route) must be tablePreview"
            )
        }
    }

    func testSimulatorBatchStudioHasDedicatedVisual() {
        let visual = PracticeCoverCatalog.visual(for: .batchDrillStudio)
        XCTAssertFalse(visual.isGeometric)
        XCTAssertEqual(visual.layout.tintTopKey, "batchDrillStudio")
    }

    func testOfficialLayoutsAreVisuallyDistinctByBallFingerprint() {
        var seen = Set<String>()
        for route in PracticeCoverCatalog.officialRoutes {
            let key = fingerprint(PracticeCoverCatalog.visual(for: route).layout)
            XCTAssertFalse(seen.contains(key), "duplicate cover layout for \(route): \(key)")
            seen.insert(key)
        }
        XCTAssertEqual(seen.count, PracticeCoverCatalog.officialRoutes.count)
    }

    func testDeferredFeaturesDoNotShipWhileBankToolsRemainAvailable() {
        let retired = Set(["snookerTactics", "oneCushionBankLesson"])
        XCTAssertTrue(retired.isDisjoint(with: PracticeCoverCatalog.officialRoutes.map { String(describing: $0) }))
        XCTAssertNil(TablePreferencePage(rawValue: "snookerTactics"))
        let benefits = ProBenefits.premium
        XCTAssertFalse(benefits.contains { $0.id == "safety" })
        XCTAssertEqual(ProBenefits.groups.map(\.id), ["training", "library", "accuracy", "control", "position", "advanced", "records"])
        XCTAssertEqual(Set(benefits.map(\.id)).count, benefits.count)
        for route in [AngleRoute.bankShot, .diamondSystem, .positionPlaySolver, .planThree] {
            XCTAssertTrue(PracticeCoverCatalog.officialRoutes.contains(route))
            _ = PracticeCoverCatalog.visual(for: route)
        }
        XCTAssertTrue(AngleRoute.bankShot.requiresPremium)
        XCTAssertTrue(AngleRoute.diamondSystem.requiresPremium)
        XCTAssertFalse(AngleRoute.bankPractice2D.requiresPremium)
    }

    private func fingerprint(_ layout: PracticeCoverLayout) -> String {
        let balls = layout.balls
            .map { "\($0.number.map(String.init) ?? "cue"):\($0.x),\($0.z)" }
            .joined(separator: "|")
        let segs = layout.segments
            .map { "\($0.style.rawValue):\($0.x0),\($0.z0)->\($0.x1),\($0.z1)" }
            .joined(separator: ";")
        return "\(layout.tintTopKey)#\(balls)#\(segs)#geo=\(layout.closeup != nil)"
    }
}
