import CoreGraphics
import Foundation
import SceneKit
import Combine

/// A scene-owned bridge, driven by frames already rendered by SceneKit. It has
/// no timer and does not publish to the scene's ObservableObject subscribers.
final class AimCloseupRenderUpdates {
    private let lock = NSLock()
    private var observers: [UUID: @MainActor () -> Void] = [:]
    private var pending = false

    func observe(_ action: @escaping @MainActor () -> Void) -> UUID {
        let id = UUID()
        lock.lock(); observers[id] = action; lock.unlock()
        return id
    }

    func remove(_ id: UUID) {
        lock.lock(); observers.removeValue(forKey: id); lock.unlock()
    }

    var observerCount: Int {
        lock.lock(); defer { lock.unlock() }; return observers.count
    }

    /// Called from a renderer queue or a scene mutation. Coalesce before
    /// touching UIKit; a hidden/disconnected loupe schedules no main-thread work.
    func requestUpdate() {
        lock.lock()
        guard !observers.isEmpty, !pending else { lock.unlock(); return }
        pending = true
        lock.unlock()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            self.pending = false
            let callbacks = Array(self.observers.values)
            self.lock.unlock()
            for callback in callbacks { callback() }
        }
    }
}

/// Observe only a visible loupe. Rendering a frame is not itself a SwiftUI
/// invalidation: publish only when projection or scene-side placement inputs change.
@MainActor
final class AimCloseupProjectionObserver: ObservableObject {
    @Published private(set) var revision: UInt64 = 0
    private weak var scene: AngleTrainingScene?
    private var registration: (source: AimCloseupRenderUpdates, id: UUID)?
    private var protectsSight = false
    private var lastInputs: Inputs?

    func connect(scene: AngleTrainingScene?, active: Bool, protectsSight: Bool) {
        let nextScene = active ? scene : nil
        guard self.scene !== nextScene || self.protectsSight != protectsSight else { return }
        disconnect()
        self.protectsSight = protectsSight
        guard let nextScene else { return }
        self.scene = nextScene
        let source = nextScene.closeupRenderUpdates
        registration = (source, source.observe { [weak self] in self?.refresh() })
        // Initial content is computed by SwiftUI. Record the current state, then
        // sample after the next completed frame to catch deferred renderer projection.
        lastInputs = Inputs(scene: nextScene, protectsSight: protectsSight)
        source.requestUpdate()
    }

    func disconnect() {
        if let registration { registration.source.remove(registration.id) }
        registration = nil
        scene = nil
        lastInputs = nil
    }

    deinit {
        if let registration { registration.source.remove(registration.id) }
    }

    func refresh() {
        guard let scene else { return }
        #if DEBUG
        if AimCloseupWorkCounts.enabled { AimCloseupWorkCounts.inputChecks += 1 }
        #endif
        let inputs = Inputs(scene: scene, protectsSight: protectsSight)
        guard inputs != lastInputs else { return }
        lastInputs = inputs
        #if DEBUG
        if AimCloseupWorkCounts.enabled { AimCloseupWorkCounts.publications += 1 }
        #endif
        revision &+= 1
    }

    private struct NodeInput: Equatable {
        let id: ObjectIdentifier
        let hidden: Bool
        let opacity: CGFloat
        let transform: [SIMD4<Float>]
        let position: SIMD3<Float>
        let low: SIMD3<Float>
        let high: SIMD3<Float>

        init(_ node: SCNNode) {
            id = ObjectIdentifier(node)
            hidden = node.isHidden
            opacity = node.presentation.opacity
            let m = node.presentation.simdWorldTransform.columns
            transform = [m.0, m.1, m.2, m.3]
            position = node.simdPosition
            let bounds = node.boundingBox
            low = SIMD3(bounds.min.x, bounds.min.y, bounds.min.z)
            high = SIMD3(bounds.max.x, bounds.max.y, bounds.max.z)
        }
    }

    private struct Inputs: Equatable {
        let viewport: ObjectIdentifier
        let bounds: CGRect
        let window: ObjectIdentifier?
        let frameInWindow: CGRect
        let camera: ObjectIdentifier?
        let cameraTransform: [SIMD4<Float>]
        let projection: [SIMD3<Float>]
        let surfaceY: Float
        let landscapeTopDown: Bool
        let idealLine: AimCloseupSegment?
        let pathsRevision: UInt64
        let nodes: [NodeInput]

        @MainActor init?(scene: AngleTrainingScene, protectsSight: Bool) {
            guard let view = scene.closeupViewport else { return nil }
            viewport = ObjectIdentifier(view)
            bounds = view.bounds
            window = view.window.map(ObjectIdentifier.init)
            frameInWindow = view.convert(view.bounds, to: view.window)
            surfaceY = scene.surfaceY
            landscapeTopDown = scene.currentCameraMode == .topDown2D
            idealLine = scene.idealObjectLine
            pathsRevision = protectsSight ? scene.closeupPathsRevision : 0
            // Read the presentation inputs used by the existing projection and
            // obstacle code. The actual projectPoint results also cover a camera
            // matrix that becomes visible to SCNView one frame after its model changes.
            SCNTransaction.lock()
            defer { SCNTransaction.unlock() }
            camera = view.pointOfView.map(ObjectIdentifier.init)
            if let m = view.pointOfView?.presentation.simdWorldTransform.columns {
                cameraTransform = [m.0, m.1, m.2, m.3]
            } else { cameraTransform = [] }
            let x = AngleSceneCalculator.innerLength / 2
            let z = AngleSceneCalculator.innerWidth / 2
            projection = [SCNVector3(-x, surfaceY, -z), SCNVector3(x, surfaceY, -z),
                          SCNVector3(-x, surfaceY, z), SCNVector3(x, surfaceY, z),
                          SCNVector3(0, surfaceY + AngleSceneCalculator.ballRadius, 0)].map {
                let p = view.projectPoint($0)
                return SIMD3(p.x, p.y, p.z)
            }
            if protectsSight {
                var watched = scene.closeupPocketNodes
                watched += scene.allBallNodes.sorted { $0.key < $1.key }.map(\.value)
                if let cue = scene.cueStick?.rootNode { watched.append(cue) }
                if let ghost = scene.ghostBallNode { watched.append(ghost) }
                nodes = watched.map(NodeInput.init)
            } else { nodes = [] }
        }
    }
}

/// Final mapping from the selected viewing frame into the loupe.
///
/// **Coordinate contract** (same as `AngleSceneCalculator.bearingDeg` / flat labels):
/// - Planar input: `CGPoint(x: screenUp, y: screenRight)`, in meters after alignment.
/// - 2D uses the main table's screen axes.
/// - 3D uses shot forward as screen-up and the shooter's right as screen-right.
///
/// The raw +X/+Z mapping also remains useful for standalone rotated-table figures.
/// App overlays align to the top-down table in 2D and to the shot in 3D.
enum AimCloseupCoords {

    /// Map a world XZ point into loupe/view space (origin = top-leading of `size`
    /// when used for a full view; for the circular loupe, pass the loupe size and
    /// center via `focus` + uniform `scale`).
    static func mapRotated(
        world: CGPoint,
        focus: CGPoint,
        origin: CGPoint,
        scale: CGFloat
    ) -> CGPoint {
        let dX = world.x - focus.x
        let dZ = world.y - focus.y
        return CGPoint(
            x: origin.x + dZ * scale,
            y: origin.y - dX * scale
        )
    }
}

// Both viewing frames are orthonormal: 2D preserves the table's screen heading,
// while 3D keeps the incoming direction below. Neither compresses or mirrors balls.
extension AimCloseupSnapshot {
    private var unitShotDirection: CGPoint? {
        // Legacy standalone figures may supply only a direction segment. Never
        // infer heading from an answer ray, target-center line or curved route.
        let direction = shotDirection ?? aimLine.map {
            CGPoint(x: $0.end.x - $0.start.x, y: $0.end.y - $0.start.y)
        }
        guard let direction else { return nil }
        let length = hypot(direction.x, direction.y)
        guard direction.x.isFinite, direction.y.isFinite, length.isFinite, length > 1e-9 else { return nil }
        return CGPoint(x: direction.x / length, y: direction.y / length)
    }

    func alignedToShot() -> AimCloseupSnapshot? {
        guard let forward = unitShotDirection else { return nil }
        return aligned(forward: forward, shot: forward)
    }

    private func aligned(forward: CGPoint, shot: CGPoint) -> AimCloseupSnapshot {
        // +Y is up in SceneKit: forward × up is the shooter's right.
        let right = CGPoint(x: -forward.y, y: forward.x)
        func local(_ p: CGPoint) -> CGPoint {
            let dx = p.x - focus.x, dz = p.y - focus.y
            return CGPoint(x: dx * forward.x + dz * forward.y,
                           y: dx * right.x + dz * right.y)
        }
        func segment(_ value: AimCloseupSegment?) -> AimCloseupSegment? {
            value.map { AimCloseupSegment(start: local($0.start), end: local($0.end)) }
        }
        var result = self
        result.focus = .zero
        result.cue = cue.map(local)
        result.ghost = ghost.map(local)
        result.aimPointMarker = aimPointMarker.map(local)
        result.contactMarker = contactMarker.map(local)
        result.standardAimLine = segment(standardAimLine)
        result.aimLine = segment(aimLine)
        result.cueSolidPath = cueSolidPath.map(local)
        result.cueDashedPath = cueDashedPath.map(local)
        result.centerReferenceLine = segment(centerReferenceLine)
        result.potLine = segment(potLine)
        result.auxLine = segment(auxLine)
        result.idealLine = segment(idealLine)
        result.cueRadiusScale = 1
        result.ghostRadiusScale = 1
        result.shotDirection = CGPoint(x: shot.x * forward.x + shot.y * forward.y,
                                       y: shot.x * right.x + shot.y * right.y)
        return result
    }

    @MainActor
    func projected(in view: SCNView, surfaceY: Float,
                   destinationRect: CGRect? = nil) -> AimCloseupSnapshot? {
        guard let camera = view.pointOfView, view.bounds.width > 1, view.bounds.height > 1,
              let shot = unitShotDirection else { return nil }
        var result: AimCloseupSnapshot
        if camera.camera?.usesOrthographicProjection == true {
            // Production 2D cameras look straight down. Read the actual screen-up
            // axis so landscape, rotated tables and camera transitions use the
            // same orientation as the main table; zoom/pan do not affect this axis.
            let up = camera.presentation.simdWorldTransform.columns.1
            let length = hypot(CGFloat(up.x), CGFloat(up.z))
            guard length.isFinite, length > 1e-9 else { return nil }
            result = aligned(forward: CGPoint(x: CGFloat(up.x) / length,
                                               y: CGFloat(up.z) / length), shot: shot)
        } else {
            result = aligned(forward: shot, shot: shot)
        }
        let destination = destinationRect ?? view.bounds
        guard destination.width > 1, destination.height > 1 else { return nil }
        let y = surfaceY + Float(ballRadius)
        func world(_ p: CGPoint) -> SCNVector3 { SCNVector3(Float(p.x), y, Float(p.y)) }
        let f3 = view.projectPoint(world(focus))
        guard f3.z > 0, f3.z < 1 else { return nil }
        func norm(_ p: CGPoint) -> CGPoint {
            let s = view.projectPoint(world(p))
            return CGPoint(x: (CGFloat(s.x)-destination.minX) / destination.width,
                           y: (CGFloat(s.y)-destination.minY) / destination.height)
        }
        result.focusNorm = norm(focus)
        if let pot = potLine {
            result.sightKeepout = .init(potStartNorm: norm(pot.start), potEndNorm: norm(pot.end),
                                       aimStartNorm: aimLine.map { norm($0.start) },
                                       aimEndNorm: aimLine.map { norm($0.end) })
        } else if let aim = aimLine {
            result.sightKeepout = .init(potStartNorm: norm(focus), potEndNorm: norm(focus),
                                       aimStartNorm: norm(aim.start), aimEndNorm: norm(aim.end),
                                       pocketRadius: 0)
        }
        return result
    }
}

/// Live scene points converted to the actual SwiftUI overlay rect, including 3D's full-screen viewport.
@MainActor
enum DailyCloseupProjection {
    static func convexHull(_ points: [CGPoint]) -> [CGPoint] {
        let sorted = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard sorted.count >= 3 else { return sorted }
        func cross(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> CGFloat {
            (b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x)
        }
        func half(_ values: [CGPoint]) -> [CGPoint] {
            var hull: [CGPoint] = []
            for p in values {
                while hull.count >= 2 && cross(hull[hull.count-2],hull[hull.count-1],p) <= 0 { hull.removeLast() }
                hull.append(p)
            }
            return hull
        }
        return Array(half(sorted).dropLast()) + Array(half(Array(sorted.reversed())).dropLast())
    }

    /// Clip in camera depth before projecting: a visible trajectory may continue
    /// behind a low 3D camera, without invalidating its visible portion.
    static func clippedSegment(_ a: SCNVector3, _ b: SCNVector3, camera: SCNNode) -> (SCNVector3, SCNVector3)? {
        guard let optics = camera.camera else { return nil }
        let da = -camera.presentation.convertPosition(a, from: nil).z
        let db = -camera.presentation.convertPosition(b, from: nil).z
        let near = Float(optics.zNear) * 1.001, far = Float(optics.zFar) * 0.999
        var lower: Float = 0, upper: Float = 1
        let delta = db - da
        if abs(delta) < 1e-8 {
            guard da >= near, da <= far else { return nil }
        } else {
            let t0 = (near - da) / delta, t1 = (far - da) / delta
            lower = max(lower, min(t0, t1)); upper = min(upper, max(t0, t1))
            guard lower <= upper else { return nil }
        }
        func point(_ t: Float) -> SCNVector3 {
            SCNVector3(a.x + (b.x-a.x)*t, a.y + (b.y-a.y)*t, a.z + (b.z-a.z)*t)
        }
        return (point(lower), point(upper))
    }

    static func destinationRect(in view: SCNView, frameInWindow: CGRect?) -> CGRect {
        guard let frameInWindow, let window = view.window else { return view.bounds }
        return view.convert(frameInWindow, from: window)
    }

    static func topDownPlayingRect(scene: AngleTrainingScene, view: SCNView, destination: CGRect) -> CGRect {
        let x = AngleSceneCalculator.innerLength/2, z = AngleSceneCalculator.innerWidth/2
        let a = view.projectPoint(SCNVector3(-x,scene.surfaceY,-z))
        let b = view.projectPoint(SCNVector3(x,scene.surfaceY,z))
        return CGRect(x:CGFloat(min(a.x,b.x))-destination.minX,y:CGFloat(min(a.y,b.y))-destination.minY,
                      width:CGFloat(abs(b.x-a.x)),height:CGFloat(abs(b.y-a.y)))
    }

    static func obstacles(snapshot: AimCloseupSnapshot, scene: AngleTrainingScene,
                          view: SCNView, destination: CGRect) -> AimCloseupObstacles {
        var result = AimCloseupObstacles()
        func project(_ p: SCNVector3) -> CGPoint? {
            let value = view.projectPoint(p)
            guard value.x.isFinite, value.y.isFinite, value.z > 0, value.z < 1 else { return nil }
            return CGPoint(x: CGFloat(value.x)-destination.minX, y: CGFloat(value.y)-destination.minY)
        }
        func line(_ a: SCNVector3, _ b: SCNVector3) {
            if let camera = view.pointOfView,
               let (a, b) = clippedSegment(a, b, camera: camera),
               let start = project(a), let end = project(b) {
                result.segments.append(.init(start: start, end: end))
            }
        }
        func segment(_ s: AimCloseupSegment?) {
            guard let s else { return }
            // Assists are drawn on the cloth; sphere/ghost protection is separate.
            line(SCNVector3(Float(s.start.x),scene.surfaceY,Float(s.start.y)),
                 SCNVector3(Float(s.end.x),scene.surfaceY,Float(s.end.y)))
        }
        segment(snapshot.aimLine)
        segment(snapshot.centerReferenceLine)
        segment(snapshot.potLine)
        segment(scene.idealObjectLine)
        for (a,b) in zip(scene.closeupCuePath,scene.closeupCuePath.dropFirst()) {
            line(SCNVector3(a.x,scene.surfaceY,a.z),SCNVector3(b.x,scene.surfaceY,b.z))
        }
        if let number = snapshot.targetBallNumber, let path = scene.closeupObjectPaths["_\(number)"] {
            for (a,b) in zip(path,path.dropFirst()) {
                line(SCNVector3(a.x,scene.surfaceY,a.z),SCNVector3(b.x,scene.surfaceY,b.z))
            }
        }
        func bounds(_ node: SCNNode) -> CGRect? {
            let (lo,hi) = node.boundingBox
            var points: [CGPoint] = []
            for x in [lo.x,hi.x] { for y in [lo.y,hi.y] { for z in [lo.z,hi.z] {
                if let p = project(node.presentation.convertPosition(SCNVector3(x,y,z),to:nil)) { points.append(p) }
            } } }
            guard let first = points.first else { return nil }
            return points.dropFirst().reduce(CGRect(origin:first,size:.zero)) { rect,p in
                CGRect(x:min(rect.minX,p.x),y:min(rect.minY,p.y),
                       width:max(rect.maxX,p.x)-min(rect.minX,p.x),height:max(rect.maxY,p.y)-min(rect.minY,p.y))
            }
        }
        for node in scene.closeupPocketNodes {
            if let rect = bounds(node) { result.rectangles.append(rect.insetBy(dx:-6,dy:-6)) }
        }
        if let cue = scene.cueStick?.rootNode, !cue.isHidden, cue.presentation.opacity > 0.01,
           let camera = view.pointOfView {
            // Project the complete oriented mesh envelope, not a large axis-aligned
            // screen rectangle or a guessed direction-only shaft. Clip its edges
            // first so a butt extending behind the camera remains well defined.
            let (lo,hi) = cue.boundingBox
            let vertices = (0..<8).map { index in
                cue.presentation.convertPosition(SCNVector3(index & 4 == 0 ? lo.x : hi.x,
                    index & 2 == 0 ? lo.y : hi.y,index & 1 == 0 ? lo.z : hi.z),to:nil)
            }
            var projected: [CGPoint] = []
            for i in 0..<8 {
                for axis in [1,2,4] where i & axis == 0 {
                    if let (a,b) = clippedSegment(vertices[i],vertices[i|axis],camera:camera) {
                        if let p = project(a) { projected.append(p) }
                        if let p = project(b) { projected.append(p) }
                    }
                }
            }
            let hull = convexHull(projected)
            if hull.count >= 3 { result.polygons.append(.init(vertices:hull)) }
        }
        for (key,node) in scene.allBallNodes where !node.isHidden {
            guard let rect = bounds(node) else { continue }
            let disc = AimCloseupObstacles.Disc(center:CGPoint(x:rect.midX,y:rect.midY),radius:hypot(rect.width,rect.height)/2+4)
            let p = node.position
            if key == PositionPlayBall.cueKey || hypot(CGFloat(p.x)-snapshot.focus.x,CGFloat(p.z)-snapshot.focus.y) < snapshot.ballRadius {
                result.discs.append(disc)
            } else { result.otherBalls.append(disc) }
        }
        if let ghost = scene.ghostBallNode, !ghost.isHidden, let rect = bounds(ghost) {
            result.discs.append(.init(center:CGPoint(x:rect.midX,y:rect.midY),radius:hypot(rect.width,rect.height)/2+6))
        }
        return result
    }
}
