// Appended only to the isolated X1 simulator fixture. No new translated content.
#if DEBUG && targetEnvironment(simulator)
import UIKit

extension CueDrillTextTests {
    @MainActor
    func testX1SceneOnlyReaderAcrossEveryFormation() throws {
        var names = Set<String>()
        var initial = 0, shots = 0, lessons = 0, textOnly = 0, readouts = 0
        let registry = CueDrillText.reviewed.lessons
        XCTAssertEqual(registry.count, 74)
        XCTAssertEqual(registry.values.filter { !$0.tables.isEmpty }.count, 3)
        defer { DrillTutorialImageStore.resetCache() }
        for id in registry.keys.sorted() {
            let entry = try XCTUnwrap(registry[id])
            let data = try resource("Drills/\(entry.category)/\(id).json")
            let source = try JSONDecoder().decode(DrillContent.self, from: data)
            XCTAssertEqual(source.id, id)
            if entry.tables.isEmpty {
                for language in [CueLanguage.english, .traditional] {
                    try assertOriginal(CueDrillText.resolve(drill: source, language: language), source, fallback: true)
                }
            }
            let tutorial = try XCTUnwrap(source.tutorial)
            let groups = tutorial.formations?.map { $0.sections } ?? [tutorial.sections ?? []]
            XCTAssertTrue(CueDrillText.matchesBundledTutorial(source), id)
            let scope = TutorialArtworkScope(drill: source)
            let prior = names.count
            for group in groups {
                try autoreleasepool {
                    let expected = group.filter { $0.image != nil }
                    let gallery = TutorialReader.mediaItems(for: group, artwork: scope)
                    XCTAssertEqual(gallery.map { $0.id }, expected.compactMap { $0.image }, id)
                    for (offset, pair) in zip(expected, gallery).enumerated() {
                        let (section, item) = pair
                        let name = try XCTUnwrap(section.image)
                        XCTAssertTrue(names.insert(name).inserted, name)
                        XCTAssertTrue(TutorialPilotArtwork.includes(name), name)
                        XCTAssertEqual(item.caption, section.caption, name)
                        let inline = try XCTUnwrap(scope.image(named: name), name)
                        for image in [inline, item.poster] {
                            let pixels = try XCTUnwrap(image.cgImage, name)
                            XCTAssertEqual(pixels.width, 1440, name)
                            XCTAssertEqual(pixels.height, 2560, name)
                            XCTAssertEqual(image.imageOrientation, .up, name)
                        }
                        // Force an actual decode rather than inspecting the HEIC header only.
                        try autoreleasepool {
                            let rendered = try XCTUnwrap(item.poster.preparingForDisplay(), name)
                            XCTAssertEqual(rendered.cgImage?.height, 2560, name)
                        }
                        if offset == 0 {
                            XCTAssertTrue(name.hasSuffix("_initial"), name)
                            XCTAssertNil(section.params, name)
                            XCTAssertNil(item.params, name)
                            initial += 1
                        } else {
                            let input = try XCTUnwrap(section.params, name)
                            let params = try XCTUnwrap(item.params, name)
                            XCTAssertEqual(params.spinX, input.spinX, name)
                            XCTAssertEqual(params.spinY, input.spinY, name)
                            XCTAssertEqual(params.velocity, input.velocity, name)
                            for language in [CueLanguage.simplified, .traditional, .english] {
                                let tip = TutorialReadout.tip(params, language: language)
                                let speed = TutorialReadout.speed(params, language: language)
                                XCTAssertFalse(tip.isEmpty, name)
                                XCTAssertTrue(speed.hasSuffix(String(format: "%.1f m/s", input.velocity)), name)
                                XCTAssertEqual(tip, TutorialReadout.tip(input, language: language), name)
                                XCTAssertEqual(speed, TutorialReadout.speed(input, language: language), name)
                                readouts += 1
                            }
                            shots += 1
                        }
                    }
                }
            }
            if prior == names.count { textOnly += 1 } else { lessons += 1 }
            print("X1Reader", id, names.count - prior, initial, shots, readouts)
        }
        XCTAssertEqual(lessons, 71)
        XCTAssertEqual(textOnly, 3)
        XCTAssertEqual(initial, 92)
        XCTAssertEqual(shots, 612)
        XCTAssertEqual(names.count, 704)
        XCTAssertEqual(readouts, 1836)
    }
}
#endif
