import SwiftUI
import SceneKit

#if DEBUG
/// Opt-in counters for the real overlay path. Flush only when a gesture closes;
/// no polling, publishing, or per-frame logging is added to normal app execution.
@MainActor
enum AimCloseupWorkCounts {
    static let enabled = ProcessInfo.processInfo.arguments.contains("-aimCloseup.workCounts")
    static var inputChecks = 0
    static var publications = 0
    static var projections = 0
    static var placements = 0
    private static var started: TimeInterval?
    private static var mode = "unknown"

    static func visibilityChanged(_ visible: Bool, mode: String = "unknown") {
        guard enabled else { return }
        if visible {
            guard started == nil else { return }
            self.mode = mode
            inputChecks = 0; publications = 0; projections = 0; placements = 0
            started = ProcessInfo.processInfo.systemUptime
        } else if let start = started {
            started = nil
            let record: [String: Any] = ["seconds": ProcessInfo.processInfo.systemUptime - start,
                "inputChecks": inputChecks, "publications": publications,
                "projections": projections, "placements": placements,
                "reference": ProcessInfo.processInfo.arguments.contains("-aimCloseup.referenceTimeline"),
                "mode": mode, "endedEpoch": Date().timeIntervalSince1970]
            guard var data = try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys]) else { return }
            data.append(0x0A)
            let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("AimCloseupWorkCounts.jsonl")
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd(); try? handle.write(contentsOf: data)
            } else { try? data.write(to: url) }
        }
    }
}
#endif

/// Aim closeup loupe: **same user geometry as the scene**, tighter framing
/// (问题集合 v23 / D-v23-2′ / D-v23-8).
///
/// Magnification = larger meters→points scale inside the circle, not a bitmap
/// crop. Layers are optional — pages only fill what the main scene already shows.
struct BTAimCloseupHUD: View {
    @Environment(\.cueLanguage) private var language
    static let defaultDiameter: CGFloat = 128
    let snapshot: AimCloseupSnapshot
    var diameter: CGFloat = BTAimCloseupHUD.defaultDiameter
    var feltImage: UIImage? = nil

    var body: some View {
        Group {
            if let feltImage {
                renderedContent(feltImage: feltImage)
            } else {
                // No legacy RGB placeholder while the current material is loading.
                Color.clear.frame(width: diameter, height: diameter)
            }
        }
    }

    private func renderedContent(feltImage: UIImage) -> some View {
        let half = snapshot.halfWorld
        let scale = diameter / (2 * half)
        return ZStack {
            Image(uiImage: feltImage).resizable().scaledToFill()
                .frame(width: diameter, height: diameter)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.16), lineWidth: HUDStyle.hairlineWidth)
                )

            Canvas { ctx, size in
                if snapshot.showsTargetBall, let radius = snapshot.targetReferenceRadius {
                    let center = map(snapshot.focus, in: size, scale: scale)
                    let r = radius * scale
                    ctx.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r,
                                                     width: 2 * r, height: 2 * r)),
                               with: .color(Color(uiColor: TrajectoryStyle.TrainingAssist.centerReference)),
                               lineWidth: 1)
                }
                drawLines(ctx: &ctx, size: size, scale: scale)
            }
            .clipShape(Circle())

            // Balls / markers as SwiftUI (PoolBallFace fidelity).
            ZStack {
                if let cue = snapshot.cue, inFrame(cue) {
                    ballView(number: nil, at: cue, scale: scale, radiusScale: snapshot.cueRadiusScale)
                }
                if let ghost = snapshot.ghost, inFrame(ghost) {
                    BTGhostCircle(diameter: snapshot.ballRadius * 2 * scale * snapshot.ghostRadiusScale,
                                  showsAimPoint: snapshot.ghostShowsAimPoint)
                        .position(map(ghost, in: CGSize(width: diameter, height: diameter),
                                      scale: scale))
                }
                if snapshot.showsTargetBall, inFrame(snapshot.focus) {
                    ballView(number: snapshot.targetBallNumber, at: snapshot.focus, scale: scale)
                }
                if let p = snapshot.aimPointMarker, inFrame(p) {
                    BTAimPointDot(
                        diameter: snapshot.usesTrainingAssistStyle
                            ? 2 * TrajectoryStyle.TrainingAssist.aimPointRadius * scale
                            : max(4, snapshot.ballRadius * 0.36 * scale),
                        color: snapshot.usesTrainingAssistStyle
                            ? Color(uiColor: TrajectoryStyle.TrainingAssist.aimPoint) : FigureLine.aimPoint)
                        .position(map(p, in: CGSize(width: diameter, height: diameter),
                                      scale: scale))
                }
                if let p = snapshot.contactMarker, inFrame(p) {
                    BTContactDot(
                        diameter: snapshot.usesTrainingAssistStyle
                            ? 2 * TrajectoryStyle.TrainingAssist.aimPointRadius * scale
                            : max(3.5, snapshot.ballRadius * 0.30 * scale),
                        color: snapshot.usesTrainingAssistStyle
                            ? Color(uiColor: TrajectoryStyle.TrainingAssist.contactPoint) : FigureLine.contact)
                        .position(map(p, in: CGSize(width: diameter, height: diameter),
                                      scale: scale))
                }

            }
            .frame(width: diameter, height: diameter)
            .clipShape(Circle())

            if snapshot.showMissCaption {
                Text(language.text(.tableMiss))
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.45), in: Capsule())
            }
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: .black.opacity(0.16), radius: 3, y: 1)
        .accessibilityLabel(snapshot.showMissCaption ? language.text(.tableCloseupMiss) : language.text(.settingsCloseup))
    }

    @ViewBuilder
    private func ballView(number: Int?, at world: CGPoint, scale: CGFloat, radiusScale: CGFloat = 1) -> some View {
        let d = snapshot.ballRadius * 2 * scale * radiusScale
        BTFigureBall(number: number, diameter: d, showsShadow: false)
            .position(map(world, in: CGSize(width: diameter, height: diameter), scale: scale))
    }

    private func inFrame(_ p: CGPoint) -> Bool {
        let dx = p.x - snapshot.focus.x
        let dz = p.y - snapshot.focus.y
        return hypot(dx, dz) < snapshot.halfWorld * 1.35
    }

    private func map(_ world: CGPoint, in size: CGSize, scale: CGFloat) -> CGPoint {
        AimCloseupCoords.mapRotated(
            world: world,
            focus: snapshot.focus,
            origin: CGPoint(x: size.width / 2, y: size.height / 2),
            scale: scale
        )
    }

    private func drawLines(ctx: inout GraphicsContext, size: CGSize, scale: CGFloat) {
        for (points, dashed) in [(snapshot.cueSolidPath, false), (snapshot.cueDashedPath, true)] where points.count > 1 {
            var path = Path()
            path.move(to: map(points[0], in: size, scale: scale))
            for point in points.dropFirst() { path.addLine(to: map(point, in: size, scale: scale)) }
            ctx.stroke(path, with: .color(FigureLine.aim), style: StrokeStyle(lineWidth: 2.2, dash: dashed ? [5, 3.5] : []))
        }
        func stroke(_ a: CGPoint, _ b: CGPoint, color: Color, width: CGFloat, dashed: Bool) {
            var path = Path()
            path.move(to: map(a, in: size, scale: scale))
            path.addLine(to: map(b, in: size, scale: scale))
            if dashed {
                ctx.stroke(path, with: .color(color),
                           style: StrokeStyle(lineWidth: width, dash: [5, 3.5]))
            } else {
                ctx.stroke(path, with: .color(color), lineWidth: width)
            }
        }

        if let reference = snapshot.centerReferenceLine {
            stroke(reference.start, reference.end,
                   color: Color(uiColor: TrajectoryStyle.TrainingAssist.centerReference), width: 1, dashed: false)
        }
        if let ideal = snapshot.idealLine {
            stroke(ideal.start, ideal.end, color: Color(uiColor: IdealObjectDirection.color), width: 1.6, dashed: true)
        }
        if let pot = snapshot.potLine {
            stroke(pot.start, pot.end,
                   color: snapshot.usesTrainingAssistStyle
                       ? Color(uiColor: TrajectoryStyle.TrainingAssist.potColor(forNumber: snapshot.targetBallNumber))
                       : FigureLine.pot(number: snapshot.targetBallNumber),
                   width: 2.0, dashed: true)
        }
        if let aux = snapshot.auxLine {
            stroke(aux.start, aux.end, color: Color(uiColor: TrajectoryStyle.TrainingAssist.centerReference), width: 1, dashed: true)
        }
        if let standard = snapshot.standardAimLine {
            stroke(standard.start, standard.end,
                   color: Color(uiColor: TrajectoryStyle.TrainingAssist.standardAimLine), width: 2.2, dashed: false)
        }
        if let aim = snapshot.aimLine {
            stroke(aim.start, aim.end, color: snapshot.usesTrainingAssistStyle
                   ? Color(uiColor: TrajectoryStyle.TrainingAssist.aimLine) : FigureLine.aim, width: 2.2, dashed: false)
        }
    }
}

/// Shared stage overlay for the loupe (问题集合 v23 W3): three-dot preference gate,
/// focus-relative placement, and center hysteresis in one place so host pages add
/// a single line instead of re-deriving placement.
///
/// Size the overlay to the **scene area** (same rect the `ShotStageProxy` uses),
/// since placement is expressed in scene points.
struct BTAimCloseupOverlay: View {
    @Environment(\.cueLanguage) private var language
    let snapshot: AimCloseupSnapshot?
    let sceneSize: CGSize
    var scene: AngleTrainingScene? = nil
    var diameter: CGFloat = BTAimCloseupHUD.defaultDiameter
    var safeInsets: AimCloseupPlacement.SafeInsets = .aimWheelPage
    /// Column occupied by the aim wheel / thumb (loupe is pushed to the far side).
    var blockedSide: AimCloseupPlacement.Side? = .leading

    var protectsDailySight = false
    var frameInWindow: CGRect? = nil
    var placementBounds: CGRect? = nil
    var protectedFramesInWindow: [CGRect] = []
    var includesSceneIdealLine = true
    /// Submitted answers can reveal their loupe even when the live aiming aid is disabled.
    var ignoresPreference = false
    @State private var protectedPlacement: AimCloseupPlacement.ProtectedPlacement?
    @State private var feltFrame: AimCloseupFeltFrame?
    @StateObject private var projectionObserver = AimCloseupProjectionObserver()
    @Environment(\.scenePhase) private var scenePhase

    @ObservedObject private var prefs = UserPreferences.shared
    /// Placement hysteresis (scene pts); cleared when the loupe hides.
    @State private var center: CGPoint?

    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    private var closeupEnabled: Bool { ignoresPreference || (scene?.tablePreferences?.enabled(.closeup) ?? prefs.showAimCloseup) }
    private var isVisible: Bool { closeupEnabled && snapshot != nil }
    // Same-binary performance control; absent from release builds and off by default.
    private static let usesReferenceTimeline: Bool = {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-aimCloseup.referenceTimeline")
        #else
        false
        #endif
    }()

    private struct ProjectionObservation: Equatable {
        let scene: ObjectIdentifier?
        let active: Bool
        let protectsSight: Bool
    }

    private var projectionObservation: ProjectionObservation {
        .init(scene: scene.map(ObjectIdentifier.init),
              active: isVisible && scenePhase == .active && !Self.usesReferenceTimeline,
              protectsSight: protectsDailySight)
    }

    var body: some View {
        let _ = projectionObserver.revision
        updatedContent
        .onAppear {
            projectionObserver.connect(scene: scene, active: projectionObservation.active,
                                       protectsSight: protectsDailySight)
            #if DEBUG
            AimCloseupWorkCounts.visibilityChanged(isVisible,
                mode: scene?.currentCameraMode == .perspective3D ? "3d" : "2d")
            #endif
        }
        // Keep visibility/placement lifetime outside the scheduling subtree.
        // Timeline pause/resume must not recreate the observer of this transition.
        .onChange(of: isVisible) { _, visible in
            if !visible { center = nil; protectedPlacement = nil }
            #if DEBUG
            AimCloseupWorkCounts.visibilityChanged(visible,
                mode: scene?.currentCameraMode == .perspective3D ? "3d" : "2d")
            #endif
        }
        .onChange(of: projectionObservation, initial: true) { _, observation in
            projectionObserver.connect(scene: scene, active: observation.active,
                                       protectsSight: observation.protectsSight)
        }
        .onDisappear {
            projectionObserver.disconnect()
            #if DEBUG
            AimCloseupWorkCounts.visibilityChanged(false)
            #endif
        }
        // Prepare on preference changes, before the first aiming gesture.
        // No extra live SCNView or independent display loop is retained.
        .task(id: "\(scenePhase == .active)-\(closeupEnabled)-\(prefs.clothColor.rawValue)-\(prefs.roomStyle.rawValue)") {
            guard scenePhase == .active, closeupEnabled, !Task.isCancelled else { return }
            let cloth = prefs.clothColor, room = prefs.roomStyle
            let image = await TableFigureRenderer.prepareCloseupFelt(clothColor: cloth, roomStyle: room)
            guard !Task.isCancelled else { return }
            feltFrame = image.map { AimCloseupFeltFrame(clothColor: cloth, roomStyle: room, image: $0) }
        }
    }

    @ViewBuilder
    private var updatedContent: some View {
        if Self.usesReferenceTimeline {
            TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !isVisible)) { _ in
                content
            }
        } else {
            content
        }
    }

    private var displaySnapshot: AimCloseupSnapshot? {
        guard let snapshot else { return nil }
        guard let scene else { return snapshot.alignedToShot() } // Standalone 2D figures/tests.
        guard let view = scene.closeupViewport else { return nil }
        #if DEBUG
        if AimCloseupWorkCounts.enabled { AimCloseupWorkCounts.projections += 1 }
        #endif
        let current = snapshot.applyingSceneGuides(from: scene, includesIdealLine: includesSceneIdealLine)
        return current.projected(in: view, surfaceY: scene.surfaceY, destinationRect: protectsDailySight
            ? DailyCloseupProjection.destinationRect(in: view, frameInWindow: frameInWindow) : nil)
    }

    private var content: some View {
        ZStack(alignment: .topLeading) {
            if closeupEnabled, let feltImage = feltFrame?.image(matching: prefs.clothColor, room: prefs.roomStyle),
               let snap = displaySnapshot, sceneSize.height > 1 {
                if protectsDailySight {
                    if let placement = dailyPlacement(snap) {
                        BTAimCloseupHUD(snapshot: snap, diameter: placement.diameter, feltImage: feltImage)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(snap.standardAimLine == nil ? language.text(.settingsCloseup) : language.text(.tableCloseupLines))
                            .accessibilityIdentifier("aimCloseup.hud")
                            .position(placement.center)
                            .onAppear { protectedPlacement = placement }
                            .onChange(of: placement) { _, value in protectedPlacement = value }
                    }
                } else {
                let c = AimCloseupPlacement.center(
                    focusNorm: snap.focusNorm ?? CGPoint(x: 0.5, y: 0.5),
                    sceneSize: sceneSize,
                    diameter: diameter,
                    safeInsets: safeInsets,
                    blockedSide: blockedSide,
                    previous: center,
                    sightKeepout: snap.sightKeepout)
                BTAimCloseupHUD(snapshot: snap, diameter: diameter, feltImage: feltImage)
                    .position(c)
                    .onAppear { center = c }
                    .onChange(of: c) { _, new in center = new }
                    .transition(.opacity)
                }
            }
        }
        .frame(width: sceneSize.width, height: sceneSize.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .animation(BTMotion.easeInOutFast, value: isVisible)
    }
    private func dailyPlacement(_ projected: AimCloseupSnapshot) -> AimCloseupPlacement.ProtectedPlacement? {
        guard let snapshot, let scene, let view = scene.closeupViewport else { return nil }
        #if DEBUG
        if AimCloseupWorkCounts.enabled { AimCloseupWorkCounts.placements += 1 }
        #endif
        let rect = DailyCloseupProjection.destinationRect(in: view, frameInWindow: frameInWindow)
        var obstacles = DailyCloseupProjection.obstacles(snapshot: snapshot, scene: scene, view: view, destination: rect)
        if let frameInWindow {
            // Both frames are screen points; convert once to this overlay's local stage.
            obstacles.rectangles += protectedFramesInWindow.map {
                $0.offsetBy(dx: -frameInWindow.minX, dy: -frameInWindow.minY)
            }
        }
        let norm = projected.focusNorm ?? CGPoint(x: 0.5,y: 0.5)
        let tableBounds = scene.currentCameraMode == .topDown2D
            ? DailyCloseupProjection.topDownPlayingRect(scene:scene,view:view,destination:rect) : placementBounds
        return AimCloseupPlacement.protectedPlacement(focus:CGPoint(x:norm.x*sceneSize.width,y:norm.y*sceneSize.height),
            size:sceneSize,obstacles:obstacles,previous:protectedPlacement,diameter:diameter,placementBounds:tableBounds)
    }

}

/// Layered closeup frame (planar meters: `CGPoint(x:X, y:Z)`).
/// Before drawing, rotate every layer into the main table's screen frame in 2D,
/// or the shot frame in 3D. Camera projection also determines overlay placement.
/// Omit a layer with `nil` / false.
struct AimCloseupSnapshot: Equatable {
    var band: AimProximityMath.Band
    /// Framing center (usually object-ball center).
    var focus: CGPoint
    var ballRadius: CGFloat
    /// Ortho half-height in meters (≈3.2R → object ball fills ~1/3 of loupe).
    var halfWorld: CGFloat

    var showsTargetBall: Bool = true
    var targetBallNumber: Int? = nil
    var cue: CGPoint? = nil
    var aimLine: AimCloseupSegment? = nil
    /// Actual cue/object centers only; independent of aim, pocket or predicted contact.
    var centerReferenceLine: AimCloseupSegment? = nil
    /// Optional loupe-only ring about the target center, in planar meters.
    var targetReferenceRadius: CGFloat? = nil
    var potLine: AimCloseupSegment? = nil
    var auxLine: AimCloseupSegment? = nil
    var ghost: CGPoint? = nil
    var ghostShowsAimPoint: Bool = true
    var aimPointMarker: CGPoint? = nil
    var contactMarker: CGPoint? = nil
    /// Optional official answer, revealed only after submission by the owning page.
    var standardAimLine: AimCloseupSegment? = nil
    var showMissCaption: Bool = false
    var usesTrainingAssistStyle: Bool = false

    /// Focus in scene view 0…1 (top-leading origin) for placement; nil → trailing.
    var focusNorm: CGPoint? = nil
    /// Full-scene pot corridor the loupe must not cover (D-v23-5⁗); nil → no sight filter.
    var sightKeepout: AimCloseupPlacement.SightKeepout? = nil
    /// Ideal initial direction; distinct from a prescribed pocket-answer line.
    var idealLine: AimCloseupSegment? = nil
    var cueRadiusScale: CGFloat = 1
    var ghostRadiusScale: CGFloat = 1
    /// Optional real prediction, supplied only by pages that already allow it.
    var cueSolidPath: [CGPoint] = []
    var cueDashedPath: [CGPoint] = []
    /// Actual shaft/shot direction in world XZ. Retained when a visible aim line
    /// is replaced by a curved prediction or accompanied by an answer line.
    var shotDirection: CGPoint? = nil

    func applyingSceneGuides(from scene: AngleTrainingScene, includesIdealLine: Bool) -> Self {
        var displayed = self
        if scene.tablePreferences?.ghostBallStyle?.ring == false {
            displayed.ghost = nil
            displayed.ghostShowsAimPoint = false
        }
        if scene.tablePreferences?.showsTargetContactPoint == false { displayed.contactMarker = nil }
        displayed.idealLine = includesIdealLine ? scene.idealObjectLine : nil
        return displayed
    }
}

struct AimCloseupSegment: Equatable {
    var start: CGPoint
    var end: CGPoint
}

/// Measured chrome rectangles, in global screen points, that a loupe must avoid.
struct BTCloseupProtectedFramesKey: PreferenceKey {
    static var defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) { value += nextValue() }
}

/// Material and its identity travel together: a preference change must never show an old frame.
struct AimCloseupFeltFrame {
    let clothColor: ClothColor
    let roomStyle: RoomStyle
    let image: UIImage

    func image(matching cloth: ClothColor, room: RoomStyle) -> UIImage? {
        cloth == clothColor && room == roomStyle ? image : nil
    }
}
