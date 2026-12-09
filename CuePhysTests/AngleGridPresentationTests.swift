import XCTest
import SceneKit
@testable import CuePhys

@MainActor
final class AngleGridPresentationTests: XCTestCase {
    private func defaults() throws -> UserDefaults {
        let name = "AngleGridPresentationTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    func testPageDefaultsRoundTripAndGlobalDisplayIndependence() throws {
        let defaults = try defaults()
        let store = TablePreferencesStore(defaults: defaults)
        store.apply(.grid, value: 1, to: .angleDynamic)
        XCTAssertEqual(store.angleGridConfiguration, AngleGridConfiguration())
        XCTAssertNil(defaults.data(forKey: TablePreferencesStore.angleGridStorageKey))
        let configuration = AngleGridConfiguration(density: .fine, snapping: true)
        store.setAngleGridConfiguration(configuration)
        let restored = TablePreferencesStore(defaults: defaults)
        XCTAssertEqual(restored.angleGridConfiguration, configuration)
        XCTAssertTrue(restored.snapshot(for: .angleDynamic).enabled(.grid))
        restored.apply(.grid, value: 0)
        restored.reapply(.grid)
        XCTAssertEqual(restored.angleGridConfiguration, configuration)
        XCTAssertFalse(restored.snapshot(for: .angleDynamic).enabled(.grid))
        XCTAssertFalse(TablePreferenceField.allCases.map(\.rawValue).contains("snapping"))
        restored.setAngleGridConfiguration(.init(density: .fine, snapping: false))
        XCTAssertEqual(TablePreferencesStore(defaults: defaults).angleGridConfiguration,
                       .init(density: .fine, snapping: false))
    }

    func testMalformedPageSettingsPreserveOtherPreferencesAndBytes() throws {
        let defaults = try defaults()
        let store = TablePreferencesStore(defaults: defaults)
        store.apply(.grid, value: 1, to: .angleDynamic)
        store.apply(.transparency, value: 0.7)
        let archive = defaults.data(forKey: TablePreferencesStore.storageKey)
        for text in ["broken", "{\"density\":32,\"snapping\":true}", "{\"density\":16}"] {
            let damaged = Data(text.utf8)
            defaults.set(damaged, forKey: TablePreferencesStore.angleGridStorageKey)
            let recovered = TablePreferencesStore(defaults: defaults)
            XCTAssertEqual(recovered.angleGridConfiguration, AngleGridConfiguration())
            XCTAssertTrue(recovered.snapshot(for: .angleDynamic).enabled(.grid))
            XCTAssertEqual(recovered.general[.transparency], 0.7)
            XCTAssertEqual(defaults.data(forKey: TablePreferencesStore.storageKey), archive)
            XCTAssertEqual(defaults.data(forKey: TablePreferencesStore.angleGridStorageKey), damaged)
        }
        defaults.set(Data("{\"density\":16,\"snapping\":true,\"future\":1}".utf8),
                     forKey: TablePreferencesStore.angleGridStorageKey)
        XCTAssertEqual(TablePreferencesStore(defaults: defaults).angleGridConfiguration,
                       .init(density: .fine, snapping: true))
    }

    func testRenderingCountsStylesAndHiddenDensityReplay() throws {
        let scene = AngleTrainingScene()
        scene.setTableGridVisible(true)
        let coarse = try XCTUnwrap(scene.rootNode.childNode(withName: "tableGrid", recursively: false))
        XCTAssertEqual(coarse.childNodes.count, 10)
        XCTAssertTrue(coarse.childNodes.allSatisfy { $0.name?.contains("major") == true })
        scene.setTableGridVisible(false)
        scene.setTableGridDensity(.fine)
        XCTAssertNil(scene.rootNode.childNode(withName: "tableGrid", recursively: false))
        scene.setTableGridVisible(true)
        let fine = try XCTUnwrap(scene.rootNode.childNode(withName: "tableGrid", recursively: false))
        XCTAssertEqual(fine.childNodes.count, 22)
        XCTAssertEqual(fine.childNodes.filter { $0.name?.contains("major") == true }.count, 10)
        XCTAssertEqual(fine.childNodes.filter { $0.name?.contains("minor") == true }.count, 12)
        XCTAssertEqual(Set(fine.childNodes.compactMap(\.name)).count, 22)
        for line in fine.childNodes {
            XCTAssertNil(line.physicsBody)
            let color = try XCTUnwrap(line.geometry?.firstMaterial?.diffuse.contents as? UIColor)
            XCTAssertEqual(color.cgColor.alpha, line.name!.contains("major") ? 0.55 : 0.45, accuracy: 0.001)
        }
        // The old make/update callers only set visibility, and must retain the density.
        scene.setTableGridVisible(false); scene.setTableGridVisible(true)
        XCTAssertTrue(scene.rootNode.childNode(withName: "tableGrid", recursively: false) === fine)
        XCTAssertEqual(scene.tableGridDensity, .fine)
        let ordinary = AngleTrainingScene()
        ordinary.setTableGridVisible(true)
        XCTAssertEqual(ordinary.tableGridDensity, .coarse)
        XCTAssertEqual(ordinary.rootNode.childNode(withName: "tableGrid", recursively: false)?.childNodes.count, 10)
    }

    func testRebuiltSceneRetainsDensityAndClearsIndependentCandidate() throws {
        let scene = AngleTrainingScene()
        scene.setTableGridDensity(.fine)
        scene.setTableGridVisible(true)
        let initial = try XCTUnwrap(scene.rootNode.childNode(withName: "tableGrid", recursively: false))
        let p = AngleGrid(density: .fine, surfaceY: scene.surfaceY).nodes.first!.position
        scene.setTableGridVisible(false)
        scene.showGridCandidate(at: p)
        let marker = try XCTUnwrap(scene.rootNode.childNode(withName: "angleGridCandidate", recursively: false))
        XCTAssertFalse(marker.isHidden)
        XCTAssertNil(marker.physicsBody)
        XCTAssertEqual(scene.gridCandidatePosition?.x, p.x)
        XCTAssertEqual(scene.gridCandidatePosition?.z, p.z)
        scene.setTableGridVisible(true)
        scene.setupScene()
        let rebuilt = try XCTUnwrap(scene.rootNode.childNode(withName: "tableGrid", recursively: false))
        XCTAssertFalse(rebuilt === initial)
        XCTAssertEqual(rebuilt.childNodes.count, 22)
        XCTAssertEqual(scene.tableGridDensity, .fine)
        XCTAssertNil(scene.gridCandidatePosition)
        XCTAssertNil(scene.rootNode.childNode(withName: "angleGridCandidate", recursively: false))
        XCTAssertEqual(scene.rootNode.childNodes.filter { $0.name == "tableGrid" }.count, 1)
    }
}
