import SwiftUI
import SceneKit

/// One independent, on-demand viewport. Changes never touch a training scene.
struct AppearanceCombinationPreview: UIViewRepresentable {
    @Environment(\.cueLanguage) private var language
    @ObservedObject private var prefs = UserPreferences.shared
    let label: String
    let identifier: String
    var showsRoomOverview = false

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        let scene = context.coordinator.scene
        scene.applySceneDisplayLanguage(language)
        scene.setupScene(recipe: .liveReference)
        scene.hideAllBalls()
        scene.setCameraMode(.perspective3D, animated: false)
        // The 1:0.64 viewport needs its whole orthographic image plane inside
        // the room, not just the camera centre. Move 30% toward the same target
        // and tighten the scale: the nearest corner now stays below Z = 2.84 m
        // (the near wall is at Z = 3 m), while keeping the complete table in view.
        scene.cameraNode.position = SCNVector3(1.1165, 1.45475, 1.3475)
        scene.cameraNode.look(at: SCNVector3(0, 0.55, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        scene.cameraNode.camera?.usesOrthographicProjection = true
        scene.cameraNode.camera?.orthographicScale = 1.10
        if showsRoomOverview {
            scene.cameraNode.position = SCNVector3(-3.2, 1.8, -1.2)
            scene.cameraNode.look(at: SCNVector3(0, 1.15, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
            scene.cameraNode.camera?.usesOrthographicProjection = false
            scene.cameraNode.camera?.fieldOfView = 60
        }
        scene.installReferenceRoom(style: prefs.roomStyle, mainLight: prefs.roomMainLight)
        view.scene = scene
        view.pointOfView = scene.cameraNode
        view.antialiasingMode = .multisampling4X
        view.isPlaying = false
        view.rendersContinuously = false
        view.allowsCameraControl = false
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = true
        view.accessibilityTraits = .image
        view.layer.cornerRadius = BTRadius.md
        view.clipsToBounds = true
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let scene = context.coordinator.scene
        scene.applySceneDisplayLanguage(language)
        scene.applyTableStyle(prefs.tableStyle, showsSights: prefs.showsTableSights)
        scene.applyClothColor(prefs.clothColor)
        scene.installReferenceRoom(style: prefs.roomStyle, mainLight: prefs.roomMainLight)
        view.accessibilityIdentifier = identifier
        view.accessibilityLabel = label
        // Report the installed materials, not just the preference values.
        view.accessibilityValue = language.stylePreviewValue(
            room: scene.installedReferenceRoomStyle,
            table: scene.installedTableStyle,
            cloth: scene.installedClothColor,
            showsSights: scene.showsTableSights
        )
        view.setNeedsDisplay()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SCNView, context: Context) -> CGSize? {
        let width = proposal.width ?? 320
        return CGSize(width: width, height: width * 0.64)
    }

    static func dismantleUIView(_ view: SCNView, coordinator: Coordinator) {
        view.isPlaying = false
        view.rendersContinuously = false
        view.delegate = nil
        view.pointOfView = nil
        view.scene = nil
    }

    final class Coordinator {
        let scene = AngleTrainingScene()
    }
}

#Preview("Light") {
    AppearanceCombinationPreview(label: "当前搭配预览", identifier: "appearance.preview")
        .padding().preferredColorScheme(.light)
}
#Preview("Dark") {
    AppearanceCombinationPreview(label: "当前搭配预览", identifier: "appearance.preview")
        .padding().preferredColorScheme(.dark)
}

// MARK: - Equipment display names (app only)

// Read the currently displayed language. Stored preferences and asset names stay unchanged.
extension CueLanguage {
    func styleCombination(room: RoomStyle, table: TableStyle, cloth: ClothColor) -> String {
        styleText(.styleCombination, ("room", room.styleKeys.name), ("table", table.styleKeys.name),
                  ("cloth", cloth.styleNameKey))
    }

    func stylePreviewValue(room: RoomStyle?, table: TableStyle, cloth: ClothColor, showsSights: Bool) -> String {
        styleText(.stylePreviewValue, ("room", room?.styleKeys.name ?? .styleDefaultRoom),
                  ("table", table.styleKeys.name), ("cloth", cloth.styleNameKey),
                  ("sights", showsSights ? .styleSightsVisible : .styleSightsHidden))
    }

    // Resolve every part of the spoken or displayed phrase in one language.
    fileprivate func styleText(_ key: Key, _ parts: (String, Key)...) -> String {
        #if DEBUG
        let language = presentationLanguage(requiring: [key] + parts.map { $0.1 })
        #else
        let language = self
        #endif
        return parts.reduce(language.text(key)) { phrase, part in
            phrase.replacingOccurrences(of: "{" + part.0 + "}", with: language.text(part.1))
        }
    }
}

extension RoomStyle {
    fileprivate var styleKeys: (name: CueLanguage.Key, detail: CueLanguage.Key) {
        switch self {
        case .tournament: (.styleRoomTournament, .styleRoomTournamentDetail)
        case .walnut: (.styleRoomWalnut, .styleRoomWalnutDetail)
        case .eastern: (.styleRoomEastern, .styleRoomEasternDetail)
        }
    }

    func displayName(in language: CueLanguage) -> String { language.text(styleKeys.name) }
    func subtitle(in language: CueLanguage) -> String { language.text(styleKeys.detail) }

    func previewLabel(in language: CueLanguage) -> String {
        language.styleText(.styleRoomPreview, ("name", styleKeys.name))
    }
}

extension TableStyle {
    fileprivate var styleKeys: (name: CueLanguage.Key, detail: CueLanguage.Key) {
        switch self {
        case .charcoal: (.styleTableCharcoal, .styleTableCharcoalDetail)
        case .standard: (.styleTableStandard, .styleTableStandardDetail)
        case .walnut: (.styleTableWalnut, .styleTableWalnutDetail)
        case .ivory: (.styleTableIvory, .styleTableIvoryDetail)
        case .blossom: (.styleTableBlossom, .styleTableBlossomDetail)
        }
    }

    func displayName(in language: CueLanguage) -> String { language.text(styleKeys.name) }
    func subtitle(in language: CueLanguage) -> String { language.text(styleKeys.detail) }

    func previewLabel(in language: CueLanguage) -> String {
        language.styleText(.styleTablePreview, ("name", styleKeys.name))
    }
}

extension ClothColor {
    fileprivate var styleNameKey: CueLanguage.Key {
        switch self {
        case .green: .styleClothGreen
        case .tournamentBlue: .styleClothTournamentBlue
        case .mistGray: .styleClothMistGray
        case .burgundy: .styleClothBurgundy
        case .blueGray: .styleClothBlueGray
        case .camel: .styleClothCamel
        }
    }

    func displayName(in language: CueLanguage) -> String { language.text(styleNameKey) }

    func previewLabel(in language: CueLanguage) -> String {
        language.styleText(.styleClothPreview, ("name", styleNameKey))
    }
}

extension BallStickerStyle {
    fileprivate var styleKeys: (name: CueLanguage.Key, detail: CueLanguage.Key) {
        switch self {
        case .modern: (.styleBallModern, .styleBallModernDetail)
        case .minimal: (.styleBallMinimal, .styleBallMinimalDetail)
        case .american: (.styleBallAmerican, .styleBallAmericanDetail)
        case .badge: (.styleBallBadge, .styleBallBadgeDetail)
        case .broadcast: (.styleBallBroadcast, .styleBallBroadcastDetail)
        case .vintage: (.styleBallVintage, .styleBallVintageDetail)
        }
    }

    func displayName(in language: CueLanguage) -> String { language.text(styleKeys.name) }
    func subtitle(in language: CueLanguage) -> String { language.text(styleKeys.detail) }

    func accessibilityLabel(in language: CueLanguage) -> String {
        language.styleText(.styleBallLabel, ("name", styleKeys.name), ("subtitle", styleKeys.detail))
    }
}

extension CueKind {
    fileprivate var styleKeys: (name: CueLanguage.Key, detail: CueLanguage.Key) {
        switch self {
        case .small: (.styleKindSmall, .styleKindSmallDetail)
        case .large: (.styleKindLarge, .styleKindLargeDetail)
        }
    }

    func displayName(in language: CueLanguage) -> String { language.text(styleKeys.name) }
    func detail(in language: CueLanguage) -> String { language.text(styleKeys.detail) }
}

extension CueStyle {
    fileprivate var styleKeys: (name: CueLanguage.Key, detail: CueLanguage.Key) {
        switch self {
        case .original: (.styleCueOriginal, .styleCueOriginalDetail)
        case .inkDragon: (.styleCueInkDragon, .styleCueInkDragonDetail)
        case .porcelain: (.styleCuePorcelain, .styleCuePorcelainDetail)
        case .landscape: (.styleCueLandscape, .styleCueLandscapeDetail)
        case .blackGold: (.styleCueBlackGold, .styleCueBlackGoldDetail)
        case .heritage: (.styleCueHeritage, .styleCueHeritageDetail)
        case .wave: (.styleCueWave, .styleCueWaveDetail)
        case .orbit: (.styleCueOrbit, .styleCueOrbitDetail)
        case .racing: (.styleCueRacing, .styleCueRacingDetail)
        case .koi: (.styleCueKoi, .styleCueKoiDetail)
        case .circuit: (.styleCueCircuit, .styleCueCircuitDetail)
        }
    }

    func displayName(in language: CueLanguage) -> String { language.text(styleKeys.name) }
    func detail(in language: CueLanguage) -> String { language.text(styleKeys.detail) }

    func accessibilityLabel(in language: CueLanguage) -> String {
        guard let kind else { return displayName(in: language) }
        return language.styleText(.styleCueLabel, ("name", styleKeys.name), ("kind", kind.styleKeys.name))
    }
}
