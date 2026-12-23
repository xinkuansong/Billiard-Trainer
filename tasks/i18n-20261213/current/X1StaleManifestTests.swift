// Negative packaging fixture. Old metadata plus new scene-only HEICs in a scratch app.
#if DEBUG && targetEnvironment(simulator)
extension CueDrillTextTests {
    @MainActor
    func testX1OldManifestDoesNotExposeUnverifiedScenes() throws {
        let old = try resource("CueTutorialFigures.json")
        XCTAssertFalse(CueDrillText.approvedPosterManifest(old))
        XCTAssertEqual(try JSONDecoder().decode([String: TutorialPilotArtwork.Entry].self, from: old).count, 44)
        XCTAssertEqual(CueDrillText.reviewed.lessons.count, 74)
        for id in [stop, sidespin, "drill_c011"] {
            let lesson = try XCTUnwrap(CueDrillText.reviewed.lessons[id])
            let raw = try resource("Drills/\(lesson.category)/\(id).json")
            let content = try JSONDecoder().decode(DrillContent.self, from: raw)
            let tutorial = try XCTUnwrap(content.tutorial)
            XCTAssertTrue(CueDrillText.matchesBundledTutorial(content))
            let scope = TutorialArtworkScope(drill: content)
            let groups = tutorial.formations?.map { $0.sections } ?? [tutorial.sections ?? []]
            for language in [CueLanguage.english, .traditional] {
                try assertOriginal(CueDrillText.resolve(drill: content, language: language), content, fallback: true)
            }
            for group in groups {
                let section = try XCTUnwrap(group.first { $0.params != nil })
                let name = try XCTUnwrap(section.image)
                XCTAssertFalse(TutorialPilotArtwork.includes(name))
                // Simulate an earlier cache fill. Neither the inline path nor gallery may trust it.
                let cached = DrillTutorialImageStore.image(named: name)
                if let cached { XCTAssertEqual(cached.cgImage?.height, 2560) }
                let inline = scope.image(named: name)
                let gallery = TutorialReader.mediaItems(for: group, artwork: scope)
                print("X1Stale", name, inline != nil, gallery.count, gallery.filter { $0.params != nil }.count)
                XCTAssertNil(inline, name)
                XCTAssertTrue(gallery.isEmpty, name)
            }
        }
    }
}
#endif
