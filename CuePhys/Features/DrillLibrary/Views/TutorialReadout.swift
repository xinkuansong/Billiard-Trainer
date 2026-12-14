import SwiftUI
#if DEBUG
import CryptoKit

/// During the pilot each image ID has exactly one file in the app. Recognise the
/// published footer and the X1 scene by their audited digests, never height alone.
enum TutorialPilotArtwork {
    struct Entry: Decodable {
        let scene, original: String
        let shot: Bool
    }

    private static let entries: [String: Entry] = {
        do {
            guard let url = Bundle.main.url(forResource: "CueTutorialFigures", withExtension: "json")
            else { throw CocoaError(.fileNoSuchFile) }
            return try JSONDecoder().decode([String: Entry].self, from: Data(contentsOf: url))
        } catch {
            NSLog("CueTutorialFigures.json: %@", String(describing: error))
            return [:]
        }
    }()

    static func includes(_ name: String) -> Bool {
        name.hasPrefix("drill_c001_") || name.hasPrefix("drill_c010_")
    }

    static func scene(_ name: String, url: URL) -> UIImage? {
        do {
            let bytes = try Data(contentsOf: url)
            let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            guard let entry = entries[name], let image = UIImage(data: bytes),
                  image.imageOrientation == .up, let pixels = image.cgImage, pixels.width == 1440
            else { throw CocoaError(.fileReadCorruptFile) }
            if digest == entry.scene, pixels.height == 2560 { return image }
            guard entry.shot, digest == entry.original, pixels.height == 2720,
                  let scene = pixels.cropping(to: CGRect(x: 0, y: 0, width: 1440, height: 2560))
            else { throw CocoaError(.fileReadCorruptFile) }
            return UIImage(cgImage: scene)
        } catch {
            NSLog("TutorialPilotArtwork %@: %@", name, String(describing: error))
            return nil
        }
    }
}
#endif

/// Readouts describe the tip position and stroke speed, independent of ball outcome.
struct TutorialReadout: View {
    let params: TutorialShotParams
    let language: CueLanguage
    let identifier: String

    static func tip(_ p: TutorialShotParams, language: CueLanguage) -> String {
        let words = language == .english
            ? SpinDisplay.Words(center: "Center", high: "High ", low: "Low ", left: "Left ", right: "Right ")
            : SpinDisplay.Words()
        return SpinDisplay.readout(spinX: p.spinX, spinY: p.spinY, words: words)
    }

    static func speed(_ p: TutorialShotParams, language: CueLanguage) -> String {
        let words: PowerDisplay.Words
        switch language {
        case .simplified: words = .init()
        case .traditional: words = .init(tap: "輕推", soft: "輕")
        case .english: words = .init(tap: "Very soft", soft: "Soft", medium: "Medium",
                                     firm: "Firm", hard: "Hard")
        }
        let value = String(format: "%.1f", p.velocity)
        return "\(PowerDisplay.name(p.velocity, words: words)) · \(value) m/s"
    }

    var body: some View {
        let tip = Self.tip(params, language: language)
        let speed = Self.speed(params, language: language)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                icon
                chip(tip)
                chip(speed)
            }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: Spacing.sm) {
                icon
                chip(tip)
                chip(speed)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tip), \(speed)")
        .accessibilityIdentifier(identifier)
    }

    private var icon: some View {
        BTSpinMiniIcon(spinX: params.spinX, spinY: params.spinY, diameter: 40, trueScale: true)
    }

    private func chip(_ value: String) -> some View {
        Text(value)
            .font(.btCaption)
            .monospacedDigit()
            .foregroundStyle(.btText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 6)
            .background(.btBGTertiary, in: Capsule())
    }
}
