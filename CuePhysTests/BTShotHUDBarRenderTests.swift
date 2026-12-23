import XCTest
import SwiftUI
@testable import CuePhys

/// `BTShotHUDBar` 导出路径回归（ADR-P11-13）。
///
/// 该组件由 `SequenceVideoExporter.makeHUDImage`（离屏 `ImageRenderer`）与 App 内
/// `DrillSceneView` 共用。导出档必须保持「固定宽度力度条 + `fixedSize` 展开」的
/// 像素契约：条高恰为 `80 * k`，且文本不被压窄竖排折行（宽度须远大于高度）。
@MainActor
final class BTShotHUDBarRenderTests: XCTestCase {

    /// 教学视频档：`hudStripHeight = 120` ⇒ `k = 1.5`，与 `Options.teachingVideo()` 同参。
    func test_exportPreset_rendersExpectedStripGeometry() throws {
        let k: CGFloat = 120 / 80
        let renderer = ImageRenderer(content: BTShotHUDBar(
            spinX: -0.2, spinY: 0.3, velocity: 3.4,
            k: k, powerBarWidth: 220 * k, fixedWidth: true
        ))
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage, "导出档 HUD 条应能离屏渲染")

        XCTAssertEqual(image.height, 120, "条高须恰为 80·k，否则 composeWithHUD 会错位")
        XCTAssertGreaterThan(image.width, 600, "文本被压窄竖排折行时宽度会塌陷")

        try write(image, name: "export-k1.5")
    }

    /// App 内窄容器档：力度条自适应剩余宽度，整条宽度受外部约束。
    func test_appPreset_adaptivePowerBarFitsNarrowContainer() throws {
        let k: CGFloat = 0.62
        let renderer = ImageRenderer(content: BTShotHUDBar(
            spinX: 0, spinY: 0, velocity: 1.5,
            k: k, powerBarWidth: nil, fixedWidth: false
        ).frame(width: 359))
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage, "App 档 HUD 条应能渲染")

        XCTAssertEqual(image.width, 359, "自适应档须完全贴合给定容器宽度，不得溢出")
        XCTAssertEqual(image.height, Int((80 * k).rounded()), accuracy: 1, "条高须为 80·k")

        try write(image, name: "app-k0.62-w359")
    }

    #if DEBUG
    func testExportCompoundTipUsesSelectedLanguageWithinVideoWidth() throws {
        let formation = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c071").first { $0.token == "manual01" })
        let shot = try XCTUnwrap(formation.steps.dropFirst(7).first?.shot)
        var options = SequenceVideoExporter.Options.teachingVideo()
        XCTAssertEqual(options.language, .simplified)
        XCTAssertEqual(options.outputSize, CGSize(width: 1080, height: 2040))
        let baseline = try XCTUnwrap(SequenceVideoExporter.makeHUDImage(shot: shot, options: options))
        let cases: [(CueLanguage, String, String)] = [
            (.simplified, "高45% · 右50%", "轻推"),
            (.traditional, "高45% · 右50%", "輕推"),
            (.english, "High 45% · Right 50%", "Very soft")
        ]
        var images = Set<Data>()
        for (language, tip, power) in cases {
            options.language = language
            XCTAssertEqual(SpinDisplay.readout(spinX: shot.spinX, spinY: shot.spinY, words: language.tipWords), tip)
            XCTAssertEqual(PowerDisplay.name(shot.velocity, words: language.powerWords), power)
            let hud = try XCTUnwrap(SequenceVideoExporter.makeHUDImage(shot: shot, options: options))
            XCTAssertEqual(hud.height, 120)
            XCTAssertGreaterThan(hud.width, 600)
            XCTAssertLessThanOrEqual(hud.width, 1080)
            let pixels = try luminance(hud)
            if language == .simplified { XCTAssertEqual(pixels, try luminance(baseline)) }
            XCTAssertTrue(images.insert(pixels).inserted, language.rawValue)
            try write(hud, name: "compound-tip-" + language.rawValue)
            let panel = try XCTUnwrap(SequenceVideoExporter.makeAimingHUDImage(
                shot: shot, scale: 1, language: options.captionLanguage))
            XCTAssertEqual(panel.width, 280)
            try write(panel, name: "compound-aim-" + language.rawValue)
        }
        options.showShotHUD = false
        XCTAssertNil(SequenceVideoExporter.makeHUDImage(shot: shot, options: options))
        XCTAssertEqual(options.outputSize, options.size)
    }

    func testTeachingVideoFramesKeepLocalizedHUDFromSetupThroughMotion() throws {
        let formation = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c042").first { $0.token == "manual01" })
        let step = try XCTUnwrap(formation.steps.first)
        let oneShot = PositionPlaySequence(name: "c042-1", initial: step.before, steps: [step])
        let phases: Set<String> = ["observe", "setup", "stroke", "motion", "settled"]
        var strips = Set<Data>()
        var headings = Set<Data>()
        for language in [CueLanguage.simplified, .traditional, .english] {
            var options = SequenceVideoExporter.Options.teachingVideo3D()
            options.language = language
            // Sample just one shot at low frame rate, without encoding a movie.
            options.fps = 2
            options.cueRehearsalEnabled = false
            var phase = ""
            options.phaseFrameObserver = { id, value in
                XCTAssertEqual(id, step.id)
                phase = value
            }
            var seen = Set<String>()
            var setup: Data?
            try SequenceVideoExporter.renderFrames(sequence: oneShot, options: options) { frame in
                XCTAssertEqual(frame.width, 1080)
                XCTAssertEqual(frame.height, 2106)
                let hud = try XCTUnwrap(frame.cropping(to: CGRect(x: 0, y: 1986, width: 1080, height: 120)))
                let pixels = try luminance(hud)
                if phase == "observe" {
                    XCTAssertFalse(pixels.contains { $0 != 0 })
                } else {
                    if phase == "setup", setup == nil { setup = pixels }
                    XCTAssertTrue(pixels.contains { $0 > 128 })
                    XCTAssertEqual(pixels, try XCTUnwrap(setup), phase)
                }
                if seen.insert(phase).inserted {
                    let heading = try XCTUnwrap(frame.cropping(to: CGRect(x: 0, y: 1920, width: 1080, height: 66)))
                    let text = try luminance(heading)
                    XCTAssertTrue(text.contains { $0 > 128 })
                    if phase == "observe" { XCTAssertTrue(headings.insert(text).inserted, language.rawValue) }
                    let rows = try XCTUnwrap(frame.cropping(to: CGRect(x: 0, y: 1920, width: 1080, height: 186)))
                    try write(phase == "setup" ? frame : rows, name: "c042-" + language.rawValue + "-" + phase)
                }
            }
            XCTAssertEqual(seen, phases)
            XCTAssertTrue(strips.insert(try XCTUnwrap(setup)).inserted, language.rawValue)
        }
    }

    func testOneShotMovieExportsEachLanguageWithoutChangingSequence() async throws {
        let formation = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c042").first { $0.token == "manual01" })
        let step = try XCTUnwrap(formation.steps.first)
        let sequence = PositionPlaySequence(name: "c042-movie", initial: step.before, steps: [step])
        for language in [CueLanguage.simplified, .traditional, .english] {
            var options = SequenceVideoExporter.Options.teachingVideo3D()
            options.language = language
            options.cueRehearsalEnabled = false
            options.size = CGSize(width: 402, height: 716)
            options.fps = 12
            XCTAssertEqual(options.outputSize, CGSize(width: 402, height: 786))
            var phases: [String] = []
            options.phaseFrameObserver = { id, phase in
                XCTAssertEqual(id, step.id)
                phases.append(phase)
            }
            let file = try await SequenceVideoExporter.exportVideo(sequence: sequence, options: options)
            defer { try? FileManager.default.removeItem(at: file) }
            let movie = try Data(contentsOf: file)
            XCTAssertGreaterThan(movie.count, 1024)
            XCTAssertEqual(phases.prefix { $0 == "observe" }.count, 18)
            XCTAssertEqual(phases.last, "settled")
            XCTAssertTrue(phases.contains("motion"))
            let attachment = XCTAttachment(data: movie, uniformTypeIdentifier: "public.mpeg-4")
            attachment.name = "c042-movie-" + language.rawValue
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    private func luminance(_ image: CGImage) throws -> Data {
        let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue))
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(bounds)
        context.draw(image, in: bounds)
        return Data(bytes: try XCTUnwrap(context.data), count: image.width * image.height)
    }
    #endif

    private func write(_ image: CGImage, name: String) throws {
        let data = try XCTUnwrap(UIImage(cgImage: image).pngData())
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
