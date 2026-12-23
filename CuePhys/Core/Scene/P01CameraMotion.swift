import Foundation
import simd

/// Explicit host policy. Never infer the pilot from rendering style, title or saved preferences.
enum ShotCameraPolicy: String, Codable {
    case legacy
    case p01Replayable
}

/// SceneKit world convention: XZ metres, +Y up. No nodes, business mode or physics state.
/// Absolute-time evaluation makes the same input recording independent of render cadence.
struct P01CameraMotion {
    /// Vertical distance above the shaft, in metres (TP17).
    static let firstPersonEyeGap: Float = 0.05
    static let panRadiansPerPoint: Float = 0.00135
    private static let thirdPersonPresetDistance: Float = 1.65

    // Accepted Daily Clearance landscape lens, measured in its 874 × 402 pt scene.
    static let dailyAimLensAspect: Float = 874.0 / 402.0

    enum View: String, Codable { case firstPerson, thirdPerson, overview }
    struct Shot: Codable, Equatable {
        var cue: SIMD3<Float>
        var strike: SIMD3<Float>
        var aim: SIMD3<Float>
        var elevation: Float
        var addressButtOffset: Float? = nil
        // A pending selection can establish a camera bearing before a legal shaft exists.
        var observationOnlyAddress: Bool? = nil
        var bearing: Float { atan2(-aim.z, -aim.x) }
        var valid: Bool {
            [cue.x, cue.y, cue.z, strike.x, strike.y, strike.z, aim.x, aim.y, aim.z, elevation].allSatisfy(\.isFinite)
                && hypot(aim.x, aim.z) > 0.0001
        }
    }
    struct Layout: Codable, Equatable {
        var viewport: SIMD2<Float>
        var insets: SIMD4<Float> // left, top, right, bottom, in logical points
        var surfaceY: Float
        var tableHalfExtents: SIMD2<Float>
        var roomHalfExtents: SIMD2<Float>
        var ceilingY: Float
        var ballRadius: Float
        // Older recordings can carry the former card-only lens. New live layouts
        // carry a shared aim lens while projection and picking use the real viewport.
        var thirdPersonLensAspect: Float? = nil
        var aimLensAspect: Float? = nil
        var aspect: Float { viewport.x / viewport.y }
        var valid: Bool {
            [viewport.x, viewport.y, insets.x, insets.y, insets.z, insets.w, surfaceY,
             tableHalfExtents.x, tableHalfExtents.y, roomHalfExtents.x, roomHalfExtents.y, ceilingY, ballRadius].allSatisfy(\.isFinite)
                && viewport.x > 1 && viewport.y > 1 && tableHalfExtents.x > 0 && tableHalfExtents.y > 0
                && roomHalfExtents.x > tableHalfExtents.x && roomHalfExtents.y > tableHalfExtents.y
                && ballRadius > 0 && ceilingY > surfaceY + 0.4
        }
        // Flat/low contact first-person poses can sit below the former 12 cm floor.
        // Table occlusion is still checked independently by the host clearance callback.
        func legalEye(_ eye: SIMD3<Float>) -> Bool {
            eye.x.isFinite && eye.y.isFinite && eye.z.isFinite
                && abs(eye.x) <= roomHalfExtents.x && abs(eye.z) <= roomHalfExtents.y
                && eye.y >= surfaceY + P01CameraMotion.firstPersonEyeGap && eye.y <= ceilingY - 0.2
        }

        func orbitClearance(around point: SIMD2<Float>) -> Float {
            min(roomHalfExtents.x - abs(point.x), roomHalfExtents.y - abs(point.y)) - 0.001
        }
    }
    struct Pose: Codable, Equatable {
        var eye: SIMD3<Float>
        var rotation: SIMD4<Float>
        var verticalFOV: Float
        var orientation: simd_quatf { simd_quatf(vector: rotation) }
        var forward: SIMD3<Float> { orientation.act(.init(0, 0, -1)) }
        var yaw: Float { atan2(-forward.z, -forward.x) }
        var pitch: Float { asin(min(1, max(-1, forward.y))) }
        var transform: simd_float4x4 {
            var m = simd_float4x4(orientation); m.columns.3 = .init(eye, 1); return m
        }
        static func looking(eye: SIMD3<Float>, yaw: Float, pitch: Float, verticalFOV: Float) -> Pose {
            let forward = SIMD3<Float>(-cos(yaw)*cos(pitch), sin(pitch), -sin(yaw)*cos(pitch))
            let right = SIMD3<Float>(sin(yaw), 0, -cos(yaw))
            let up = simd_cross(right, forward)
            return .init(eye: eye, rotation: simd_quatf(simd_float3x3(columns: (right, up, -forward))).vector,
                         verticalFOV: verticalFOV)
        }
        func project(_ point: SIMD3<Float>, layout: Layout) -> SIMD2<Float>? {
            let local = orientation.inverse.act(point-eye), depth = -local.z
            guard depth > 0.001 else { return nil }
            let t = tan(verticalFOV * .pi / 360)
            return .init((1 + local.x / (depth*t*layout.aspect))/2,
                         (1 - local.y / (depth*t))/2)
        }
    }
    enum GeneralTiming: String, Codable { case selectionMatchedV1 }
    struct State: Codable, Equatable {
        // nil decodes old recordings with their original timing.
        var generalTiming: GeneralTiming? = nil
        // Missing from first-generation Codable snapshots. Keep their recorded geometry and gains.
        var fixedAxisOrbit: Bool? = true
        // Missing from snapshots made before transitions were composed around an anchor.
        var anchoredTransitions: Bool? = nil
        var view: View = .thirdPerson
        var watchingBreak: Bool? = nil
        var lastAimView: View = .thirdPerson
        var distance: Float = P01CameraMotion.thirdPersonPresetDistance
        var height: Float = 0.65
        // Missing in older recordings: preserve their original third-person eye.
        var followsCueElevation: Bool? = nil
        var observationYaw: Float = 0
        var headYaw: Float = 0
        var gazeYawOffset: Float = 0
        var gazePitchOffset: Float = 0
        var thirdPersonZoomPitchOffset: Float? = nil
        // Older recordings retain their recorded pitch accumulation and zoom behavior.
        var boundedThirdPersonZoom: Bool? = nil
        var observationHorizontalFOV: Float? = nil
        var overviewYaw: Float = .pi
        var overviewHeight: Float = 1.8
        var overviewFramingLift: Float = 0
        var overviewScale: Float = 1
        var overviewHorizontalFOV: Float = 80
        var overviewInitialized = false
        // Stored with the camera so older trajectories keep their original eye position.
        var firstPersonSetback: Float? = nil
        // Positive values move the eye forward along the current shaft. The base
        // setback remains derived from the shot or the camera preset.
        var firstPersonDolly: Float? = nil
        func baseShaftSetback(for shot: Shot) -> Float { shot.addressButtOffset ?? firstPersonSetback ?? 0.90 }
        func shaftSetback(for shot: Shot) -> Float { baseShaftSetback(for: shot) - (firstPersonDolly ?? 0) }
        var firstPersonClearanceLift: Float = 0
        var focusPoint: SIMD3<Float>? = nil
        var cloth: ClothObservation? = nil

        func thirdPersonElevationLift(for shot: Shot) -> Float {
            guard followsCueElevation == true, view == .thirdPerson,
                  fixedAxisOrbit == true, watchingBreak != true,
                  shot.observationOnlyAddress != true else { return 0 }
            // Resting butt rise relative to a level shaft. Dolly and stroke travel
            // do not participate; height remains the user's independent offset.
            return max(0, baseShaftSetback(for: shot)) * max(0, sin(shot.elevation))
        }

    }

    /// A disposable presentation camera. Never replace the live shot, cloth reference,
    /// gesture owner or replay clock with the object ball.
    struct PocketPreview {
        private var camera: P01CameraMotion
        private let home: Pose
        private let homeAnchor: SIMD3<Float>
        private let destination: Pose
        private let target: SIMD3<Float>
        private(set) var held = true
        var pose: Pose { camera.pose }
        var moving: Bool { camera.hasPendingMotion }
        var finished: Bool { !held && !moving }

        init?(from source: P01CameraMotion, target: SIMD3<Float>, pocket: SIMD3<Float>, animated: Bool) {
            let layout = source.layout
            guard source.state.view != .overview, source.state.watchingBreak != true,
                  source.state.anchoredTransitions == true,
                  [target.x, target.y, target.z, pocket.x, pocket.y, pocket.z].allSatisfy(\.isFinite) else { return nil }
            let delta = SIMD2(target.x - pocket.x, target.z - pocket.z)
            guard simd_length(delta) > 0.0001 else { return nil }
            let back = simd_normalize(delta)
            let origin = source.pose
            let point = SIMD2(target.x, target.z)
            guard abs(point.x) < layout.tableHalfExtents.x, abs(point.y) < layout.tableHalfExtents.y,
                  let gaps = ClothObservation.limits(layout) else { return nil }
            // Continue the pot line beyond the ball to the standing track used
            // for cloth observation. Its rounded corners keep the rail gap stable.
            let track = RailTrack(half: layout.tableHalfExtents, gap: min(ClothObservation.defaultGap, gaps.upperBound))
            let yaw = atan2(back.y, back.x)
            let station = track.intersection(point, yaw: yaw)
            let wallX = back.x == 0 ? Float.infinity :
                (layout.roomHalfExtents.x - (back.x > 0 ? target.x : -target.x)) / abs(back.x)
            let wallZ = back.y == 0 ? Float.infinity :
                (layout.roomHalfExtents.y - (back.y > 0 ? target.z : -target.z)) / abs(back.y)
            let limit = min(wallX, wallZ) - 0.0001
            let stationRadius = min(simd_distance(point, station), limit)
            guard stationRadius > 0.001 else { return nil }
            let tangent = tan(origin.verticalFOV * .pi / 360)
            let length = simd_length(delta)
            let top = atan((1 - 2 * layout.insets.y / layout.viewport.y) * tangent)
            let bottom = atan((1 - 2 * layout.insets.w / layout.viewport.y) * tangent)
            // Keep the actual eye height, including any cue elevation lift.
            // A ball hanging over the pocket may naturally hide the entry point.
            let height = origin.eye.y
            // Adjust pitch first. Only increase setback if no pitch can show both.
            func pitchBounds(_ r: Float) -> (minimum: Float, maximum: Float) {
                let ball = atan2(target.y - height, r)
                let halfBall = asin(min(1, layout.ballRadius / hypot(height - target.y, r)))
                let mouth = atan2(pocket.y - height, r + length)
                return (mouth + atan2(layout.ballRadius, r + length) - top, ball - halfBall + bottom)
            }
            func fittedRadius(_ start: Float) -> Float {
                let initial = pitchBounds(start)
                guard initial.minimum > initial.maximum else { return start }
                var low = start, high = limit
                for _ in 0..<16 {
                    let mid = (low + high) / 2
                    let bounds = pitchBounds(mid)
                    if bounds.minimum > bounds.maximum { low = mid } else { high = mid }
                }
                return high
            }
            let radius = fittedRadius(stationRadius)
            let eye = SIMD3(target.x + back.x * radius, height, target.z + back.y * radius)
            guard layout.legalEye(eye) else { return nil }
            let standard = atan2(target.y - height, radius) + atan(0.34 * tangent)
            let bounds = pitchBounds(radius)
            let pitch = min(bounds.maximum, max(bounds.minimum, standard))
            destination = .looking(eye: eye, yaw: yaw, pitch: pitch, verticalFOV: origin.verticalFOV)
            // Orbit the visible object ball itself. When looking away, bring it
            // into frame from the current focus rather than projecting behind us.
            let visible = origin.project(target, layout: layout).map {
                (0...1).contains($0.x) && (0...1).contains($0.y)
            } ?? false
            let anchor = visible ? target : source.presentedAnchor
            self.target = target
            home = origin
            homeAnchor = anchor
            camera = source
            // Start from the presented frame, never inherit the live camera's motion.
            camera.transition = nil
            move(from: anchor, to: target, pose: destination, animated: animated)
        }

        private mutating func move(from start: SIMD3<Float>, to end: SIMD3<Float>, pose: Pose, animated: Bool) {
            if animated, glide(from: start, to: end, pose: pose) { return }
            camera.transition = nil
            // A straight pot may require a long radial move with almost no turn.
            let a = camera.pose.eye - start, b = pose.eye - end
            let radial = abs(hypot(a.x, a.z) - hypot(b.x, b.z))
            let turn = abs(P01CameraMotion.angleDelta(camera.pose.yaw, pose.yaw))
            let pace = TurnPace.selection120
            let travel = hypot(radial, a.y - b.y)
            let duration = max(Double(travel) / 3, Double(turn) / pace.radiansPerSecond) + pace.rampSeconds
            _ = camera.accept(camera.state, animated: animated, duration: duration, targetOverride: pose,
                              framing: .init(start: start, end: end), turnPace: .selection120)
        }

        // Use the stance clock on the existing level orbit. The visible anchor can
        // move when the object ball was initially out of view.
        private mutating func glide(from start: SIMD3<Float>, to end: SIMD3<Float>, pose: Pose) -> Bool {
            let brake = camera.transition?.braking(at: camera.time, layout: camera.layout)
            let lead = brake?.seconds ?? 0
            let origin = brake?.pose(after: lead, layout: camera.layout) ?? camera.pose
            let anchor = brake.map { $0.framing.point(at: $0.blend(after: lead)) } ?? start
            let path = FramingPath(start: anchor, end: end)
            guard let times = P01CameraMotion.channelTimes(from: origin, to: pose,
                        framing: path, layout: camera.layout), let cost = times.last else { return false }
            if lead == 0 && cost < 0.00001 {
                camera.transition = nil
                camera.pose = pose
                return true
            }
            // 60 degrees at the existing 120 degrees/s limit is the reference trip.
            // For longer trips keep a cruise instead of raising the peak speed.
            let base = Stance.referenceDuration(entering: held)
            let eased = max(0.16, base * sqrt(cost / 0.5))
            // Both asymmetric curves peak below 1.90 times the mean speed.
            let cruise = 1.90 * cost > eased + 0.00001
            // A partial press should visibly recover within the first moments
            // after release, even after the short brake on the incoming path.
            let quickReturn = !held && brake != nil
            let easedLeg = quickReturn ? max(0.16, 1.90 * cost, 0.8 * eased) : eased
            let seconds = cruise ? max(eased, cost + (held ? 0.35 : 0.30)) : easedLeg
            let ramp = cruise ? min(seconds / 2, seconds - cost) : nil
            camera.transition = Transition(origin: origin, start: camera.time, duration: lead + seconds,
                lift: 0, targetYaw: pose.yaw, previousTargetYaw: pose.yaw, fixedTarget: pose,
                framing: path, rampSeconds: ramp, channelTimes: times,
                stance: Stance(down: held, bend: 0, brake: brake))
            return true
        }

        mutating func setHeld(_ value: Bool, animated: Bool) {
            guard held != value else { return }
            let current = camera.transition.flatMap { $0.framing?.point(at: $0.blend(at: camera.time)) }
            held = value
            move(from: current ?? (value ? homeAnchor : target), to: value ? target : homeAnchor,
                 pose: value ? destination : home, animated: animated)
        }

        mutating func advance(_ delta: Float) {
            camera.advance(to: camera.time + Double(max(0, delta)))
        }
    }

    private var presentedAnchor: SIMD3<Float> {
        if let move = transition, let path = move.framing { return path.point(at: move.blend(at: time)) }
        if let cloth = state.cloth { return .init(cloth.point.x, layout.surfaceY + layout.ballRadius, cloth.point.y) }
        return state.focusPoint ?? shot.cue
    }

    struct Snapshot: Codable {
        var schema = 1
        var context: UUID
        var time: Double
        var state: State
        var shot: Shot
        var pose: Pose
        var headBase: Pose?
        var layout: Layout? = nil
        var motion: Transition? = nil
    }
    struct Sample: Codable { var time: Double; var pose: Pose }
    enum TurnPace: String, Codable {
        case selection120, original180

        var radiansPerSecond: Double { self == .selection120 ? 2 * .pi / 3 : .pi }
        var rampSeconds: Double { self == .selection120 ? 0.16 : 0.12 }
    }

    struct Input: Codable {
        enum Kind: String, Codable { case observeCloth, watchBreak, beginObservation, pan, pinch, view, aim, shot, release, layout, context, focus, restore, target }
        var time: Double
        var kind: Kind
        var breakPullbackSeconds: Double? = nil
        var delta: SIMD2<Float> = .zero
        var scale: Float = 1
        var animated = true
        var clearanceLift: Float? = nil
        var view: View? = nil
        var shot: Shot? = nil
        var layout: Layout? = nil
        var context: UUID? = nil
        var point: SIMD3<Float>? = nil
        var snapshot: Snapshot? = nil
        var restoringBoard = false
        var preservesVisiblePose: Bool? = nil
        var resetThirdPerson: Bool? = nil
        var preservePinchPitch: Bool? = nil
        var pacedTargetTurn: Bool? = nil // Earlier recordings used the original 180°/s pace.
        var turnPace: TurnPace? = nil
        // Absent from recordings that followed the table perimeter during a drag.
        var fixedClothOrbit: Bool? = true
        // Older recordings omit this field and retain their original view clock.
        var naturalStance: Bool? = nil
    }
    struct Recording: Codable {
        var schema = 1
        var policy = ShotCameraPolicy.p01Replayable
        var geometryID: String
        var initial: Snapshot
        var layout: Layout
        var inputs: [Input]
        var samples: [Sample] = []
    }
    struct Destination: Codable, Equatable {
        var context: UUID
        var state: State
        var shot: Shot
        var layout: Layout
        var target: Pose
        var resetThirdPerson: Bool?
    }
    // A reversal brakes on the previous legal path. Keep a single segment even
    // under rapid taps so snapshots never retain a chain of older transitions.
    struct StanceBrake: Codable {
        let origin: Pose
        let target: Pose
        let framing: FramingPath
        let bend: Float
        let startBlend: Double
        let speed: Double
        let seconds: Double

        func blend(after elapsed: Double) -> Float {
            let u = min(1, max(0, elapsed / seconds))
            let distance = (u + sin(.pi * u) / .pi) * 0.5 * seconds
            return Float(startBlend + speed * distance)
        }

        func pose(after elapsed: Double, layout: Layout) -> Pose? {
            P01CameraMotion.framedPose(from: origin, to: target, along: framing,
                at: blend(after: elapsed), layout: layout, bend: bend)
        }
    }

    struct Stance: Codable {
        static func referenceDuration(entering: Bool) -> Double { entering ? 1.025 : 0.95 }

        let down: Bool
        let bend: Float
        let brake: StanceBrake?
    }

    struct Transition: Codable {
        var origin: Pose
        var start: Double
        var duration: Double
        var lift: Float
        var targetYaw: Float
        var previousTargetYaw: Float
        var fixedTarget: Pose?
        var framing: FramingPath? = nil
        var walk: Walk? = nil

        var rampSeconds: Double? = nil
        // Cumulative channel time at uniformly sampled path parameters. Stored in
        // snapshots so restoration and replay never depend on render cadence.
        var channelTimes: [Double]? = nil
        var destination: Destination? = nil
        var stance: Stance? = nil

        func braking(at time: Double, layout: Layout) -> StanceBrake? {
            guard let stance, let framing else { return nil }
            let target: Pose
            if let fixedTarget {
                target = fixedTarget
            } else {
                guard framing.start == framing.end, let destination, destination.layout == layout else { return nil }
                target = destination.target
            }
            if let brake = stance.brake, time - start < brake.seconds {
                let u = max(0, (time - start) / brake.seconds)
                return StanceBrake(origin: brake.origin, target: brake.target, framing: brake.framing,
                    bend: brake.bend, startBlend: brake.startBlend + brake.speed * brake.seconds
                        * (u + sin(.pi * u) / .pi) * 0.5,
                    speed: brake.speed * (1 + cos(.pi * u)) * 0.5, seconds: brake.seconds * (1 - u))
            }
            let p = Double(blend(at: time))
            let speed = (Double(blend(at: time + 0.001)) - Double(blend(at: time - 0.001))) / 0.002
            guard p > 0, p < 1, speed > 0.001 else { return nil }
            return StanceBrake(origin: origin, target: target, framing: framing,
                bend: stance.bend, startBlend: p, speed: speed, seconds: min(fixedTarget == nil ? 0.075 : 0.016, (1 - p) / speed))
        }

        func blend(at time: Double) -> Float {
            let distance = timeBlend(at: time)
            guard let times = channelTimes, times.count > 1, let total = times.last,
                  total > 0, distance > 0, distance < 1 else { return distance }
            let wanted = Double(distance) * total
            var low = 0, high = times.count - 1
            while high - low > 1 {
                let mid = (low + high) / 2
                if times[mid] < wanted { low = mid } else { high = mid }
            }
            let span = times[high] - times[low]
            let local = span > 0 ? (wanted - times[low]) / span : 1
            return Float((Double(low) + local) / Double(times.count - 1))
        }
        func timeBlend(at time: Double) -> Float {
            let lead = stance?.brake?.seconds ?? 0
            let travelTime = duration - lead
            let elapsed = min(travelTime, max(0, time - start - lead))
            if let stance, rampSeconds == nil {
                let u = elapsed / travelTime
                let s = u * u * u * (10 + u * (-15 + 6 * u))
                return Float(s + (stance.down ? 0.16 : -0.12) * s * (1 - s))
            }
            if let ramp = rampSeconds, ramp > 0, travelTime >= 2 * ramp {
                let duration = travelTime
                // Integrate a half-cosine velocity ramp on each end of the cruise.
                func rampDistance(_ t: Double) -> Double {
                    (t - ramp / .pi * sin(.pi * t / ramp)) * 0.5 / (duration - ramp)
                }
                if elapsed <= ramp { return Float(rampDistance(elapsed)) }
                if elapsed >= duration - ramp { return Float(1 - rampDistance(duration - elapsed)) }
                return Float((elapsed - ramp / 2) / (duration - ramp))
            }
            let u = Float(min(1, max(0, (time - start) / duration)))
            return u * u * u * (u * (u * 6 - 15) + 10)
        }
    }
    struct FramingPath: Codable {
        var start: SIMD3<Float>
        var end: SIMD3<Float>

        func point(at blend: Float) -> SIMD3<Float> {
            simd_mix(start, end, SIMD3(repeating: blend))
        }
    }
    private(set) var state = State()
    private(set) var shot: Shot
    private(set) var layout: Layout
    private(set) var pose: Pose
    private(set) var context: UUID
    private(set) var time: Double = 0
    private(set) var diagnostic: String?
    private var transition: Transition?
    private var headBase: Pose?
    var hasPendingMotion: Bool { transition != nil }

    init?(shot: Shot, layout: Layout, context: UUID = UUID(), anchoredTransitions: Bool = false,
          firstPersonSetback: Float? = nil, generalTiming: GeneralTiming? = nil,
          followsCueElevation: Bool = false) {
        let initial = State(generalTiming: generalTiming, anchoredTransitions: anchoredTransitions ? true : nil,
                            followsCueElevation: followsCueElevation ? true : nil,
                            boundedThirdPersonZoom: anchoredTransitions ? true : nil,
                            firstPersonSetback: firstPersonSetback)
        guard let evaluated = Self.evaluate(state: initial, shot: shot, layout: layout) else { return nil }
        self.state = initial; self.shot = shot; self.layout = layout; self.context = context; self.pose = evaluated
    }
    init?(recording: Recording) {
        guard recording.schema == 1, recording.policy == .p01Replayable,
              recording.initial.schema == 1, recording.initial.time.isFinite,
              recording.initial.time >= 0 else { return nil }
        self.init(shot:recording.initial.shot,layout:recording.layout,context:recording.initial.context)
        guard restore(recording.initial) else { return nil }
        time=recording.initial.time
        state=recording.initial.state;headBase=recording.initial.headBase
        transition=recording.initial.motion
    }
    static func legacyRadius(_ yaw: Float) -> Float {
        let x = cos(yaw)/3.5, z = sin(yaw)/2.5
        return 1 / pow(x*x*x*x + z*z*z*z, 0.25)
    }
    private static func overviewBaseRadius(_ state: State, yaw: Float, layout: Layout) -> Float {
        if state.fixedAxisOrbit == true {
            return min(layout.roomHalfExtents.x, layout.roomHalfExtents.y) - 0.001
        }
        return legacyRadius(yaw)
    }

    private static func overviewPitch(_ state: State, radius: Float, layout: Layout) -> Float {
        let height = state.overviewHeight + state.overviewFramingLift
        guard state.fixedAxisOrbit == true else { return atan2(-height, radius) }
        // Frame the near rail and the far ball tops across the entire turn.
        let extent = simd_length(layout.tableHalfExtents)
        let near = atan2(-height, radius - extent)
        let far = atan2(layout.ballRadius * 2 - height, radius + extent)
        return (near + far) / 2
    }

    /// Components of the cue-to-strike offset in the shaft's horizontal frame.
    /// Rotate this offset with the eye so sidespin preserves the shaft framing during observation.
    private static func strikeOffset(_ shot: Shot) -> SIMD2<Float> {
        let back = SIMD2<Float>(cos(shot.bearing), sin(shot.bearing))
        let offset = SIMD2(shot.strike.x - shot.cue.x, shot.strike.z - shot.cue.z)
        return SIMD2(simd_dot(offset, back), simd_dot(offset, SIMD2(-back.y, back.x)))
    }

    static func verticalFOV(horizontal: Float, aspect: Float) -> Float {
        2 * atan(tan(horizontal * .pi / 360) / aspect) * 180 / .pi
    }
    static func observationSightlineTargets(shot: Shot, radius: Float) -> [SIMD3<Float>] {
        let towardTable = simd_normalize(SIMD3<Float>(shot.aim.x, 0, shot.aim.z))
        return [shot.cue + SIMD3<Float>(0, radius * 0.8, 0),
                shot.cue + towardTable * radius * 0.35 + SIMD3<Float>(0, radius * 0.55, 0)]
    }

    /// Setback limits are derived from the current shaft, room envelope and
    /// cue-ball clearance. They are intentionally independent of the page.
    private static func firstPersonSetbackBounds(shot: Shot, layout: Layout) -> ClosedRange<Float> {
        let axis = simd_normalize(SIMD3<Float>(shot.aim.x, 0, shot.aim.z))
        let horizontalStep = max(0.05, abs(cos(shot.elevation)))
        let minimum = max(CueClearance.tipOffset + CueStroke.addressPull,
                          layout.ballRadius * 2)
        var maximum = Float.infinity
        let xStep = abs(axis.x) * horizontalStep
        let zStep = abs(axis.z) * horizontalStep
        if xStep > 0.0001 {
            maximum = min(maximum, (layout.roomHalfExtents.x + abs(shot.strike.x)) / xStep)
        }
        if zStep > 0.0001 {
            maximum = min(maximum, (layout.roomHalfExtents.y + abs(shot.strike.z)) / zStep)
        }
        let verticalStep = sin(shot.elevation)
        if verticalStep > 0.0001 {
            maximum = min(maximum, (layout.ceilingY - 0.2 - shot.strike.y - firstPersonEyeGap) / verticalStep)
        } else if verticalStep < -0.0001 {
            maximum = min(maximum, (shot.strike.y + firstPersonEyeGap - (layout.surfaceY + P01CameraMotion.firstPersonEyeGap)) / -verticalStep)
        }
        if !maximum.isFinite {
            maximum = minimum + 2 * max(layout.roomHalfExtents.x, layout.roomHalfExtents.y)
        }
        return minimum...max(minimum, maximum)
    }

    private static func boundedFirstPersonDolly(state: State, shot: Shot, layout: Layout,
                                                desired: Float,
                                                clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)?) -> Float {
        let bounds = firstPersonSetbackBounds(shot: shot, layout: layout)
        let base = state.baseShaftSetback(for: shot)
        let minimumDolly = base - bounds.upperBound
        let maximumDolly = base - bounds.lowerBound
        let target = min(maximumDolly, max(minimumDolly, desired))
        let current = min(maximumDolly, max(minimumDolly, state.firstPersonDolly ?? 0))
        func isValid(_ offset: Float) -> Bool {
            var candidate = state
            candidate.firstPersonDolly = offset
            return evaluate(state: candidate, shot: shot, layout: layout, clear: clear) != nil
        }
        guard isValid(current) else { return current }
        guard !isValid(target) else { return target }
        var valid = current
        var invalid = target
        for _ in 0..<18 {
            let middle = (valid + invalid) * 0.5
            if isValid(middle) {
                valid = middle
            } else {
                invalid = middle
            }
        }
        return valid
    }

    static func evaluate(state: State, shot: Shot, layout: Layout,
                         clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) -> Pose? {
        guard shot.valid, layout.valid else { return nil }
        if let cloth = state.cloth { return cloth.camera(layout) }
        let axis = simd_normalize(SIMD3<Float>(shot.aim.x, 0, shot.aim.z))
        let yaw = shot.bearing + state.observationYaw
        var eye: SIMD3<Float>, fov: Float, anchor: Float, heading: Float
        var referenceDepth: Float?
        if state.watchingBreak == true {
            // Centre the two short rails on the opening end of the table. At the reference
            // landscape aspect the visible near rail spans about 84% of the frame width.
            let eye = SIMD3<Float>(layout.tableHalfExtents.x + 1.24, layout.surfaceY + 0.72, 0)
            guard layout.legalEye(eye) else { return nil }
            return .looking(eye: eye, yaw: 0, pitch: -0.281,
                            verticalFOV: max(32, verticalFOV(horizontal: 64, aspect: layout.aspect)))
        }
        if state.view == .overview {
            let r = overviewBaseRadius(state, yaw: state.overviewYaw, layout: layout) * state.overviewScale
            eye = .init(cos(state.overviewYaw)*r, layout.surfaceY+state.overviewHeight+state.overviewFramingLift, sin(state.overviewYaw)*r)
            fov = verticalFOV(horizontal: state.observationHorizontalFOV ?? state.overviewHorizontalFOV, aspect: layout.aspect)
            guard layout.legalEye(eye) else { return nil }
            return .looking(eye: eye, yaw: state.overviewYaw + state.gazeYawOffset,
                            pitch: overviewPitch(state, radius: r, layout: layout) + state.gazePitchOffset, verticalFOV: fov)
        } else if state.view == .firstPerson {
            eye = shot.strike - axis*(state.shaftSetback(for: shot)*cos(shot.elevation))
            eye.y = shot.strike.y + state.shaftSetback(for: shot)*sin(shot.elevation) + firstPersonEyeGap + (clear == nil ? state.firstPersonClearanceLift : 0)
            fov = min(40, verticalFOV(horizontal: 56, aspect: layout.aimLensAspect ?? layout.aspect)); anchor = 0.70; heading = shot.bearing
            if let clear {
                let right = SIMD3<Float>(-axis.z, 0, axis.x), r = layout.ballRadius
                let low = shot.cue - axis*(r*0.4) + SIMD3<Float>(0, -r*0.5, 0)
                let fullAddress = [shot.strike, shot.cue + SIMD3<Float>(0,-r*0.85,0), low+right*(r*0.7), low-right*(r*0.7)]
                func clearHeight(_ samples: [SIMD3<Float>], maximumLift: Float) -> Float? {
                    if clear(eye, samples) { return eye.y }
                    let high = min(eye.y + maximumLift, layout.ceilingY - 0.2)
                    guard high >= eye.y, clear(.init(eye.x, high, eye.z), samples) else { return nil }
                    var lo = eye.y, hi = high
                    for _ in 0..<16 {
                        let mid = (lo+hi)/2
                        if clear(.init(eye.x,mid,eye.z),samples) { hi=mid } else { lo=mid }
                    }
                    return min(high, hi+0.005)
                }
                // Prefer the full address. At a cushion its contact and lower
                // hemisphere can be hidden even with a valid physical shaft.
                // Keep that shaft's pivot, inclination and setback when checking
                // whether the exposed cue-ball crown remains readable.
                let fullHeight = shot.observationOnlyAddress == true ? nil : clearHeight(fullAddress, maximumLift: 0.20)
                let readableHeight = fullHeight ?? ((state.anchoredTransitions == true || shot.observationOnlyAddress == true)
                    ? clearHeight(observationSightlineTargets(shot: shot, radius: r), maximumLift: 0.65) : nil)
                guard let readableHeight else { return nil }
                eye.y = readableHeight
            }
        } else if state.fixedAxisOrbit == true {
            let offset = strikeOffset(shot)
            let back = SIMD2<Float>(cos(yaw), sin(yaw))
            let side = SIMD2(-back.y, back.x)
            var depthLimit = Float.infinity
            if state.observationHorizontalFOV == nil {
                // Limit the whole orbit once, independently of yaw. At the wall a horizontal
                // drag should never push the camera towards and away from the ball.
                let clearance = layout.orbitClearance(around: .init(shot.cue.x, shot.cue.z))
                guard clearance > abs(offset.y) else { return nil }
                depthLimit = sqrt(clearance * clearance - offset.y * offset.y)
            }
            let along = min(state.distance + offset.x, depthLimit)
            if state.boundedThirdPersonZoom == true {
                // Height changes tilt around the preset distance. Moving along the orbit's
                // radius does not add a pitch offset that could survive a gesture loop.
                referenceDepth = min(thirdPersonPresetDistance + offset.x, depthLimit)
            }
            let displacement = along * back + offset.y * side
            let requestedY = layout.surfaceY + state.height + state.thirdPersonElevationLift(for: shot)
            let eyeY = state.followsCueElevation == true ? min(layout.ceilingY - 0.2, requestedY) : requestedY
            eye = .init(shot.cue.x + displacement.x, eyeY,
                        shot.cue.z + displacement.y)
            let legacyAspect = state.observationHorizontalFOV == nil ? (layout.thirdPersonLensAspect ?? layout.aspect) : layout.aspect
            let lensAspect = layout.aimLensAspect ?? legacyAspect
            fov = verticalFOV(horizontal: state.observationHorizontalFOV ?? 64, aspect: lensAspect)
            anchor = 0.67
            heading = yaw
        } else {
            // Replay the original P01 direction-dependent orbit.
            let desired = state.distance * legacyRadius(yaw)/legacyRadius(shot.bearing)
            let back = SIMD3<Float>(cos(yaw),0,sin(yaw))
            let limitX = abs(back.x) > 0.00001 ? (layout.roomHalfExtents.x - (back.x > 0 ? shot.strike.x : -shot.strike.x)) / abs(back.x) : Float.infinity
            let limitZ = abs(back.z) > 0.00001 ? (layout.roomHalfExtents.y - (back.z > 0 ? shot.strike.z : -shot.strike.z)) / abs(back.z) : Float.infinity
            let d = min(desired, min(limitX,limitZ)-0.0001)
            guard d > 0.01 else { return nil }
            eye = shot.strike + back*d; eye.y = layout.surfaceY+state.height
            fov = verticalFOV(horizontal: state.observationHorizontalFOV ?? 64, aspect: layout.aspect); anchor = 0.67; heading = yaw
        }
        guard layout.legalEye(eye) else { return nil }
        if let point=state.focusPoint {
            let delta=point-eye, distance=hypot(delta.x,delta.z)
            guard distance > 0.01 else { return nil }
            return .looking(eye:eye,yaw:atan2(-delta.z,-delta.x),
                            pitch: atan2(delta.y,distance) + (state.view == .firstPerson ? state.gazePitchOffset : 0),
                            verticalFOV:fov)
        }
        // Use shaft-plane forward depth, not lateral distance, so sidespin keeps the shaft centred.
        let flatForward = SIMD3<Float>(-cos(heading),0,-sin(heading))
        let depth = simd_dot(shot.cue-eye,flatForward)
        guard depth > 0.01 else { return nil }
        let pitch = atan2(shot.cue.y-eye.y,referenceDepth ?? depth) + atan((2*anchor-1)*tan(fov * .pi/360))
        return .looking(eye: eye,
                        yaw: heading + (state.view == .firstPerson ? state.headYaw : state.gazeYawOffset),
                        pitch: pitch + state.gazePitchOffset + (state.view == .firstPerson ? 0 : (state.thirdPersonZoomPitchOffset ?? 0)),
                        verticalFOV: fov)
    }

    /// Fit the full heading envelope once for this H/scale/layout, never once per orbit frame.
    static func overviewLens(state: State, layout: Layout) -> Float? {
        guard layout.valid else { return nil }
        let left = 1-2*(layout.insets.x+8)/layout.viewport.x
        let right = 1-2*(layout.insets.z+8)/layout.viewport.x
        let top = 1-2*(layout.insets.y+8)/layout.viewport.y
        let bottom = 1-2*(layout.insets.w+8)/layout.viewport.y
        guard min(left,right,top,bottom) > 0 else { return nil }
        var tangent: Float = tan(64 * .pi/360)
        // One-degree sweep plus explicit optical margin. Eye safety is analytic over the envelope.
        for i in 0..<360 {
            let yaw = Float(i)*(.pi/180), r = overviewBaseRadius(state, yaw: yaw, layout: layout) * state.overviewScale
            let p = Pose.looking(eye: .init(cos(yaw)*r,layout.surfaceY+state.overviewHeight+state.overviewFramingLift,sin(yaw)*r),
                                 yaw: yaw,pitch: overviewPitch(state, radius: r, layout: layout),verticalFOV: 60)
            for x in [-layout.tableHalfExtents.x,layout.tableHalfExtents.x] {
                for z in [-layout.tableHalfExtents.y,layout.tableHalfExtents.y] {
                    for y in [layout.surfaceY,layout.surfaceY+layout.ballRadius*2] {
                        let v = p.orientation.inverse.act(SIMD3<Float>(x,y,z)-p.eye), depth = -v.z
                        guard depth > 0.01 else { return nil }
                        tangent=max(tangent,abs(v.x)/(depth*(v.x >= 0 ? right:left)),
                                    abs(v.y)*layout.aspect/(depth*(v.y >= 0 ? top:bottom)))
                    }
                }
            }
        }
        let result = 2*atan(tangent)*180 / .pi + 0.25
        if state.fixedAxisOrbit == true { return result < 120 ? result : nil }
        return result <= 84 ? result : nil
    }

    /// Preserve requested height; compact HUDs may need an explicit bounded framing lift.
    static func fittedOverview(_ state: State, layout: Layout) -> State? {
        var next=state;next.overviewFramingLift=0
        if state.fixedAxisOrbit == true {
            guard let lens = overviewLens(state: next, layout: layout) else { return nil }
            next.overviewHorizontalFOV = lens
            return next
        }
        for step in 0...40 {
            next.overviewFramingLift=Float(step)*0.05
            guard next.overviewHeight+next.overviewFramingLift <= 2.5001 else { return nil }
            if let lens=overviewLens(state:next,layout:layout) { next.overviewHorizontalFOV=lens;return next }
        }
        return nil
    }

    func snapshot() -> Snapshot { .init(context:context,time:time,state:state,shot:shot,pose:pose,headBase:headBase,layout:layout,motion:transition) }
    mutating func restore(_ snapshot: Snapshot, requireSameContext: Bool = true) -> Bool {
        guard snapshot.schema == 1, (!requireSameContext || snapshot.context == context),
              snapshot.shot.valid, layout.legalEye(snapshot.pose.eye),
              snapshot.pose.rotation.allFinite, snapshot.pose.verticalFOV.isFinite,
              snapshot.pose.verticalFOV > 1 && snapshot.pose.verticalFOV < 170 else { return false }
        if let cloth = snapshot.state.cloth, cloth.camera(layout) == nil { return false }
        state=snapshot.state; shot=snapshot.shot; pose=snapshot.pose; headBase=snapshot.headBase; transition=nil
        if state.view != .firstPerson && state.watchingBreak != true {
            let currentLayout=layout
            if let original=snapshot.layout, original.valid { layout=original }
            if state.cloth != nil { transition = snapshot.motion }
            beginObservation();layout=currentLayout
        }
        if let original=snapshot.layout, original != layout {
            var next=state
            if next.view == .overview, next.observationHorizontalFOV == nil, let fitted=Self.fittedOverview(next,layout:layout) { next=fitted }
            guard let adapted=Self.evaluate(state:next,shot:shot,layout:layout) else { diagnostic="restore-layout-unavailable"; return false }
            state=next;pose=adapted
            if headBase != nil { var base=state;base.headYaw=0;headBase=Self.evaluate(state:base,shot:shot,layout:layout) }
        }
        diagnostic=nil; return true
    }
    mutating func setContext(_ id: UUID) {
        guard context != id else { return }
        takeOverWalk()
        context=id; transition=nil; headBase=nil; state.watchingBreak=nil; state.observationYaw=0; state.headYaw=0
        state.firstPersonDolly = nil
        state.firstPersonClearanceLift = 0
    }
    mutating func setLayout(_ value: Layout) {
        guard value != layout, value.valid else { return }
        takeOverWalk()
        let previous=layout; layout=value
        var next=state
        if var observation = state.cloth {
            guard let limits = ClothObservation.limits(value) else {
                layout = previous
                diagnostic = "cloth-layout-unavailable"
                return
            }
            observation.gap = min(observation.gap, limits.upperBound)
            if let radius = observation.orbitRadius {
                observation.orbitRadius = min(radius, value.orbitClearance(around: observation.point))
            }
            guard let target = observation.camera(value) else {
                layout = previous
                diagnostic = "cloth-layout-unavailable"
                return
            }
            state.cloth = observation
            pose = target
            diagnostic = nil
            return
        }
        if state.view == .overview, state.observationHorizontalFOV == nil {
            guard let fitted=Self.fittedOverview(next,layout:value) else { layout=previous; diagnostic="overview-layout-unavailable"; return }
            next=fitted
        }
        _ = accept(next, animated:false)
        // A layout revision invalidates request identity even when a later resize
        // returns to the same dimensions. The visible motion may continue, but a
        // subsequent explicit reset must be rebuilt for that revised viewport.
        transition?.destination = nil
        if state.view == .firstPerson, headBase != nil {
            var base=state;base.headYaw=0
            headBase=Self.evaluate(state:base,shot:shot,layout:layout)
        }
    }
    mutating func updateShot(_ value: Shot, manuallyAimed: Bool,
                             clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        guard value.valid else { diagnostic="invalid-shot"; return }
        guard value != shot || manuallyAimed else { return }
        if state.cloth != nil {
            if manuallyAimed { _ = select(.thirdPerson, shot: value, resetThirdPerson: true) }
            else { shot = value }
            return
        }
        let old=shot
        // A live solver/board revision can retarget an existing transition without
        // restarting it. An earlier explicit request no longer owns that motion.
        if value != old { transition?.destination = nil }
        // The detached pose is only needed when no explicit observation state
        // already requires a return. Evaluate the old shot before replacing it.
        let needsReturn=manuallyAimed && (state.watchingBreak == true || state.view == .overview || abs(state.observationYaw)>0.0001 || headBase != nil || state.focusPoint != nil || abs(state.gazeYawOffset)>0.0001 || abs(state.gazePitchOffset)>0.0001 || state.observationHorizontalFOV != nil || (Self.evaluate(state:state,shot:old,layout:layout).map {
            simd_distance($0.eye,pose.eye)>0.001 || simd_distance($0.forward,pose.forward)>0.001
        } ?? true))
        shot=value
        var next=state
        if manuallyAimed {
            next.watchingBreak=nil
            if next.view == .overview { next.view=next.lastAimView }
            next.focusPoint=nil
            next.observationYaw=0; next.headYaw=0; next.gazeYawOffset=0; next.gazePitchOffset=0; next.observationHorizontalFOV=nil
        } else {
            next.firstPersonDolly = nil
            next.firstPersonClearanceLift = 0
        }
        if !accept(next, animated:needsReturn, duration:0.35, restart:false, clear:clear) { shot=old }
        if manuallyAimed { headBase=nil }
        else if headBase != nil {
            var base=state; base.headYaw=0
            headBase=Self.evaluate(state:base,shot:shot,layout:layout,clear:clear)
        }
    }
    mutating func watchBreak(animated: Bool, duration: Double?) {
        var next = state
        next.cloth = nil
        next.watchingBreak = true
        next.view = .thirdPerson
        next.lastAimView = .thirdPerson
        next.distance = Self.thirdPersonPresetDistance
        next.height = State().height
        next.thirdPersonZoomPitchOffset = nil
        next.observationHorizontalFOV = nil
        next.observationYaw = 0
        next.gazeYawOffset = 0
        next.gazePitchOffset = 0
        next.headYaw = 0
        next.focusPoint = nil
        if !animated { transition = nil }
        if accept(next, animated: animated, generalTimingAllowed: false) {
            headBase = nil
            // Older recordings use the original distance-based timing.
            if let duration, duration.isFinite, duration > 0 { transition?.duration = duration }
        }
    }

    @discardableResult
    /// Live cross-person requests use the manual switch's complete channel timing.
    /// Resolve before recording the input; historical recordings keep their explicit pace.
    func playerViewTurnPace(to view: View, requested: TurnPace?) -> TurnPace? {
        state.view == .firstPerson && view == .thirdPerson ? nil : requested
    }

    mutating func select(_ view: View, animated: Bool = true, shot newShot: Shot? = nil, turnPace: TurnPace? = nil, resetThirdPerson: Bool = false,
                         naturalStance: Bool = true, clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) -> Bool {
        let oldShot=shot
        if let newShot, !newShot.valid { diagnostic="invalid-shot";return false }
        let usesFraming = state.anchoredTransitions == true
        var framing: FramingPath?
        if usesFraming, animated {
            let tableCenter = SIMD3<Float>(0, layout.surfaceY, 0)
            let presentedAnchor = transition.flatMap { move in move.framing?.point(at: move.blend(at: time)) }
            let aimAnchor = pose.project(oldShot.cue, layout: layout) == nil ? (state.focusPoint ?? oldShot.cue) : oldShot.cue
            let observedCue = state.cloth.map { SIMD3($0.point.x, layout.surfaceY + layout.ballRadius, $0.point.y) }
            framing = .init(start: presentedAnchor ?? observedCue ?? (state.view == .overview || state.watchingBreak == true ? tableCenter : aimAnchor),
                            end: view == .overview ? tableCenter : (newShot ?? shot).cue)
        }
        var next=state; next.cloth=nil; next.watchingBreak=nil; next.view=view; next.headYaw=0; next.observationYaw=0
        next.gazeYawOffset=0; next.gazePitchOffset=0; next.focusPoint=nil;next.observationHorizontalFOV=nil
        if view == .firstPerson || (newShot != nil && newShot != oldShot) {
            next.firstPersonDolly = nil
            next.firstPersonClearanceLift = 0
        }
        if (resetThirdPerson || state.cloth != nil) && view == .thirdPerson {
            next.distance = State().distance
            next.height = State().height
            next.thirdPersonZoomPitchOffset = nil
        }
        if view != .overview { next.lastAimView=view }
        else {
            next.overviewHeight=min(2.5,max(0.65,next.overviewHeight))
            next.overviewScale=min(1,max(0.7,next.overviewScale))
            if !next.overviewInitialized { next.overviewYaw=pose.yaw; next.overviewInitialized=true }
            guard let fitted=Self.fittedOverview(next,layout:layout) else {
                diagnostic = "overview-fit-unavailable"
                if !usesFraming { transition = nil }
                return false
            }
            next=fitted
        }
        shot = newShot ?? shot
        let oldTransition = transition
        if !animated { transition=nil }
        let crosses = (state.view == .firstPerson && view == .thirdPerson)
            || (state.view == .thirdPerson && view == .firstPerson)
        let changesStance = naturalStance && crosses && state.cloth == nil && state.watchingBreak != true
        let result=accept(next,animated:animated,clear:clear,framing: framing, turnPace: turnPace,
                          resetThirdPerson: resetThirdPerson, changesStance: changesStance)
        if result { headBase=nil } else { transition=usesFraming ? oldTransition : nil;shot=oldShot }
        return result
    }
    @discardableResult
    mutating func selectTarget(shot newShot: Shot, preservesVisiblePose: Bool, animated: Bool = true, turnPace: TurnPace? = nil,
                               clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) -> Bool {
        guard newShot.valid else { diagnostic="invalid-shot"; return false }
        if preservesVisiblePose {
            shot = newShot
            if state.cloth == nil { beginObservation() }
            diagnostic = nil
            return true
        }
        let aimView = state.view == .overview ? state.lastAimView : state.view
        return select(aimView, animated: animated, shot: newShot, turnPace: turnPace, clear: clear)
    }
    mutating func focus(on point: SIMD3<Float>, animated: Bool = true) {
        guard point.x.isFinite, point.y.isFinite, point.z.isFinite else { return }
        if state.watchingBreak == true { beginObservation() }
        var next=state; next.cloth=nil; next.focusPoint=point
        if next.view == .overview { next.view=next.lastAimView; next.observationYaw=0 }
        if !animated { transition=nil }
        if accept(next,animated:animated) { headBase=nil }
    }
    mutating func beginObservation() {
        if state.cloth != nil { takeOverWalk(); return }
        let wasWatchingBreak = state.watchingBreak == true
        state.watchingBreak = nil
        let settled = !wasWatchingBreak && state.focusPoint == nil && Self.evaluate(state:state,shot:shot,layout:layout).map {
            simd_distance($0.eye,pose.eye) < 0.00001 && simd_distance($0.forward,pose.forward) < 0.00001
        } == true
        transition=nil; state.focusPoint=nil
        if state.view != .firstPerson && settled { return }
        if state.view == .firstPerson { headBase=pose; state.headYaw=0; return }
        let lensAspect = state.view == .thirdPerson && state.fixedAxisOrbit == true ? (layout.aimLensAspect ?? layout.aspect) : layout.aspect
        state.observationHorizontalFOV = 2*atan(tan(pose.verticalFOV * .pi/360)*lensAspect)*180 / .pi
        let center = state.view == .overview ? SIMD3<Float>(0,layout.surfaceY,0) : (state.fixedAxisOrbit == true ? shot.cue : shot.strike)
        let delta=pose.eye-center, yaw=atan2(delta.z,delta.x)
        if state.view == .overview {
            state.overviewYaw=yaw; state.overviewHeight=pose.eye.y-layout.surfaceY-state.overviewFramingLift
            state.overviewScale=hypot(delta.x,delta.z)/Self.overviewBaseRadius(state, yaw: yaw, layout: layout)
        } else if state.fixedAxisOrbit == true {
            let offset = Self.strikeOffset(shot)
            let radial = hypot(delta.x, delta.z)
            let along = sqrt(max(0, radial * radial - offset.y * offset.y))
            state.distance = along - offset.x
            state.observationYaw = Self.angleDelta(shot.bearing, yaw - atan2(offset.y, along))
            state.height = pose.eye.y - layout.surfaceY - state.thirdPersonElevationLift(for: shot)
        } else {
            state.observationYaw=Self.angleDelta(shot.bearing,yaw)
            state.distance=hypot(delta.x,delta.z)*Self.legacyRadius(shot.bearing)/Self.legacyRadius(yaw)
            state.height=pose.eye.y-layout.surfaceY
        }
        state.gazeYawOffset=0; state.gazePitchOffset=0
        if let reference=Self.evaluate(state:state,shot:shot,layout:layout) {
            state.gazeYawOffset=Self.angleDelta(reference.yaw,pose.yaw)
            state.gazePitchOffset=pose.pitch-reference.pitch
        }
    }
    private static func adjusted(_ value: Float, from current: Float, within range: ClosedRange<Float>) -> Float {
        // A connector may be interrupted outside a preset's preferred range. Allow
        // gradual travel back into that range without snapping the first input.
        min(max(range.upperBound,current),max(min(range.lowerBound,current),value))
    }
    mutating func pan(_ delta: SIMD2<Float>) {
        guard delta.x.isFinite && delta.y.isFinite else { return }
        if delta == .zero { return }
        if state.cloth != nil { moveCloth(delta: delta); return }
        if transition != nil || state.watchingBreak == true { beginObservation() }
        if state.view == .firstPerson {
            guard delta.x != 0 else { return }
            if headBase == nil { beginObservation() }
            guard let base=headBase else { return }
            state.headYaw=min(.pi/6,max(-.pi/6,state.headYaw+delta.x*0.0025))
            pose = .looking(eye:base.eye,yaw:base.yaw+state.headYaw,pitch:base.pitch,verticalFOV:base.verticalFOV)
            return
        }
        var next=state
        var evaluatedTarget: Pose?
        let yawGain: Float = next.fixedAxisOrbit == true ? Self.panRadiansPerPoint : 0.0025
        let heightGain: Float = next.fixedAxisOrbit == true ? 0.67 : 2
        if next.view == .overview {
            next.overviewYaw += delta.x*yawGain
            next.overviewHeight=Self.adjusted(next.overviewHeight+delta.y*heightGain/layout.viewport.y,from:next.overviewHeight,within:0.65...max(0.65,2.5-next.overviewFramingLift))
            // Lens is fixed during gesture, including vertical motion. Reject infeasible eye positions.
        } else {
            next.observationYaw += delta.x*yawGain
            let maximumHeight: Float = next.followsCueElevation == true ? min(1.8, max(0.18,
                layout.ceilingY - 0.2 - layout.surfaceY - next.thirdPersonElevationLift(for: shot))) : 1.8
            if delta.y != 0 {
                // A newly raised shaft can reach the ceiling before manual height
                // does. Start a reverse gesture at the visible eye, without a dead zone.
                let current = next.followsCueElevation == true ? min(next.height, maximumHeight) : next.height
                next.height=Self.adjusted(current+delta.y*heightGain/layout.viewport.y,from:current,within:0.18...maximumHeight)
            }
            if next.boundedThirdPersonZoom == true, state.focusPoint == nil,
               let target = Self.evaluate(state: next, shot: shot, layout: layout) {
                evaluatedTarget = target
                if visibleTravel(from: pose, to: pose, roundingTolerance: 0.00001) != nil,
                   visibleTravel(from: target, to: target) == nil {
                    // At a zoom stop keep the subject readable during vertical and diagonal pans.
                    // Solve from the last visible state, so an immediate reverse remains available.
                    var low: Float = 0
                    var high: Float = 1
                    var visible = state
                    var visiblePose: Pose?
                    for _ in 0..<16 {
                        let blend = (low + high) / 2
                        var candidate = next
                        candidate.height = state.height + (next.height - state.height) * blend
                        candidate.observationYaw = state.observationYaw + (next.observationYaw - state.observationYaw) * blend
                        if let evaluated = Self.evaluate(state: candidate, shot: shot, layout: layout),
                           visibleTravel(from: evaluated, to: evaluated) != nil {
                            low = blend
                            visible = candidate
                            visiblePose = evaluated
                        } else {
                            high = blend
                        }
                    }
                    next = visible
                    evaluatedTarget = visiblePose
                }
            }
        }
        _ = accept(next,animated:false,evaluatedTarget:evaluatedTarget)
    }
    mutating func pinch(_ scale: Float, preservingPitch: Bool = false,
                        clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        guard scale.isFinite, scale > 0 else { return }
        if state.cloth != nil { moveCloth(scale: scale); return }
        if state.view == .firstPerson {
            guard scale != 1 else { return }
            var next = state
            let desired = (state.firstPersonDolly ?? 0) + log(scale) * 0.45
            next.firstPersonDolly = Self.boundedFirstPersonDolly(state: state, shot: shot, layout: layout,
                                                                 desired: desired, clear: clear)
            guard (next.firstPersonDolly ?? 0) != (state.firstPersonDolly ?? 0) else { return }
            let previousPitch = pose.pitch
            next.gazePitchOffset = 0
            if let reprojected = Self.evaluate(state: next, shot: shot, layout: layout, clear: clear) {
                next.gazePitchOffset = previousPitch - reprojected.pitch
            }
            transition = nil
            if accept(next, animated: false, clear: clear), headBase != nil {
                headBase = .looking(eye: pose.eye, yaw: pose.yaw - state.headYaw,
                                    pitch: previousPitch, verticalFOV: pose.verticalFOV)
            }
            return
        }
        if transition != nil || state.watchingBreak == true || (preservingPitch && state.view == .thirdPerson && state.focusPoint != nil) { beginObservation() }
        var next=state
        if next.view == .overview { next.overviewScale=Self.adjusted(next.overviewScale/scale,from:next.overviewScale,within:0.7...1) }
        else {
            next.distance = Self.adjusted(next.distance / scale, from: next.distance, within: 0.9...3.5)
            if preservingPitch {
                guard let moved = Self.evaluate(state: next, shot: shot, layout: layout) else { return }
                if next.boundedThirdPersonZoom == true {
                    guard let blend = visibleTravel(from: pose, to: moved) else { return }
                    let travel = simd_distance(pose.eye, moved.eye)
                    next.distance = state.distance + (next.distance < state.distance ? -travel : travel) * blend
                } else {
                    next.thirdPersonZoomPitchOffset = (next.thirdPersonZoomPitchOffset ?? 0) + (pose.pitch - moved.pitch)
                }
            }
        }
        _ = accept(next,animated:false)
    }

    private func visibleTravel(from origin: Pose, to candidate: Pose, roundingTolerance: Float = 0) -> Float? {
        let tangent = tan(origin.verticalFOV * .pi / 360)
        let halfWidth = tangent * layout.aspect
        let insets = layout.insets / .init(layout.viewport.x, layout.viewport.y, layout.viewport.x, layout.viewport.y)
        guard insets.x + insets.z < 1, insets.y + insets.w < 1 else { return nil }
        let planes: [SIMD3<Float>] = [
            .init(1, 0, -(1 - 2 * insets.x) * halfWidth),
            .init(-1, 0, -(1 - 2 * insets.z) * halfWidth),
            .init(0, -1, -(1 - 2 * insets.y) * tangent),
            .init(0, 1, -(1 - 2 * insets.w) * tangent)
        ]
        let flatAim = simd_normalize(SIMD3<Float>(shot.aim.x, 0, shot.aim.z))
        let shaftBack = -flatAim * cos(shot.elevation) + SIMD3<Float>(0, sin(shot.elevation), 0)
        // The spin-dependent inset places the address tip between these endpoints.
        let nearTip = shot.strike + shaftBack * (CueStroke.addressPull + 0.0005)
        let farTip = shot.strike + shaftBack * (CueStroke.addressPull + CueClearance.tipOffset)
        let tipRadius = CueClearance.tipRadius + 0.001
        let subjects = [(shot.cue, layout.ballRadius), (nearTip, tipRadius), (farTip, tipRadius)]
        let localRotation = origin.orientation.inverse
        let localTravel = localRotation.act(candidate.eye - origin.eye)
        var lower: Float = 0
        var upper: Float = 1

        // At fixed pitch and heading the eye travels along a line. Each frustum plane
        // clips a linear interval; use the furthest visible point in the requested direction.
        for (center, radius) in subjects {
            let local = localRotation.act(center - origin.eye)
            for plane in planes {
                let clearance = simd_dot(plane, local) - (radius - roundingTolerance) * simd_length(plane)
                let loss = simd_dot(plane, localTravel)
                if loss > 0 {
                    upper = min(upper, clearance / loss)
                } else if loss < 0 {
                    lower = max(lower, clearance / loss)
                } else if clearance < 0 {
                    return nil
                }
            }
        }
        return lower <= upper ? upper : nil
    }
    mutating func release(clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        guard state.view == .firstPerson, headBase != nil else { return }
        var next=state; next.headYaw=0
        if accept(next,animated:true,duration:0.65,clear:clear,targetOverride:headBase) { headBase=nil }
    }
    private mutating func accept(_ next: State, animated: Bool, duration: Double? = nil, restart: Bool = true,
                                 clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil, targetOverride: Pose? = nil,
                                 evaluatedTarget: Pose? = nil, framing: FramingPath? = nil, turnPace: TurnPace? = nil,
                                 resetThirdPerson: Bool? = nil, generalTimingAllowed: Bool = true, changesStance: Bool = false) -> Bool {
        // A prepared target belongs only to this synchronous evaluation; unlike
        // targetOverride it must not freeze the target of a later transition.
        guard let target=targetOverride ?? evaluatedTarget ?? Self.evaluate(state:next,shot:shot,layout:layout,clear:clear) else { diagnostic="no-legal-pose"; return false }
        state=next; diagnostic=nil
        if next.view == .firstPerson, clear != nil, targetOverride == nil {
            state.firstPersonClearanceLift=max(0,target.eye.y-(shot.strike.y+next.shaftSetback(for: shot)*sin(shot.elevation)+Self.firstPersonEyeGap))
        }
        let usesGeneral = next.generalTiming == .selectionMatchedV1 && generalTimingAllowed
        let destination = Destination(context: context, state: state, shot: shot, layout: layout,
                                      target: target, resetThirdPerson: resetThirdPerson)
        if usesGeneral && animated && restart {
            if transition?.destination == destination { return true }
            if simd_distance(pose.eye, target.eye) < 0.00001,
               abs(Self.angleDelta(pose.yaw, target.yaw)) < 0.00001,
               abs(pose.pitch - target.pitch) < 0.00001,
               abs(pose.verticalFOV - target.verticalFOV) < 0.0001 {
                pose = target; transition = nil; return true
            }
        }
        if animated {
            if restart || transition == nil || (transition?.framing != nil && framing == nil) {
                let framedPath = next.anchoredTransitions == true ? framing : nil
                let canLift = next.anchoredTransitions != true && simd_distance(pose.eye, target.eye) >= 0.0001
                let lift: Float = canLift ? min(0.15,max(0,layout.ceilingY-0.2-max(pose.eye.y,target.eye.y))) : 0
                let length=simd_distance(pose.eye,target.eye)+4*lift
                let angle=abs(Self.angleDelta(pose.yaw,target.yaw))+abs(target.pitch-pose.pitch)+2*lift
                var seconds=max(0.25,1.875*Double(length)/1.8,1.875*Double(angle)/(.pi/2),
                                1.875*Double(abs(target.verticalFOV-pose.verticalFOV))/40)
                var channelTimes: [Double]?
                if let turnPace, let framedPath {
                    let from = pose.eye - framedPath.start
                    let to = target.eye - framedPath.end
                    let orbitAngle = abs(Self.angleDelta(atan2(from.z, from.x), atan2(to.z, to.x)))
                    // A moving cue also limits anchor translation to 3 m/s.
                    let cruiseTime = max(Double(orbitAngle) / turnPace.radiansPerSecond, Double(simd_distance(framedPath.start, framedPath.end)) / 3)
                    seconds = max(2 * turnPace.rampSeconds, cruiseTime + turnPace.rampSeconds)
                } else if usesGeneral {
                    channelTimes = Self.channelTimes(from: pose, to: target, framing: framedPath, layout: layout)
                    if let total = channelTimes?.last {
                        seconds = max(0.32, total + 0.16)
                    }
                } else if let framedPath {
                    seconds = max(seconds, Self.framedDuration(from: pose, to: target, along: framedPath, layout: layout))
                }
                var origin = pose
                var stance: Stance?
                var ramp = turnPace?.rampSeconds ?? (channelTimes == nil ? nil : 0.16)
                if changesStance, usesGeneral, turnPace == nil, let path = framedPath, channelTimes != nil {
                    let down = next.view == .firstPerson
                    let brake = path.start == path.end && transition?.framing?.end == path.start
                        ? transition?.braking(at: time, layout: layout) : nil
                    let from = brake?.pose(after: brake?.seconds ?? 0, layout: layout) ?? pose
                    let bend = Self.stanceBend(from: from, to: target, path: path, down: down,
                                               elevation: shot.elevation, lift: state.firstPersonClearanceLift)
                    if let times = Self.channelTimes(from: from, to: target, framing: path, layout: layout, bend: bend),
                       let cost = times.last {
                        origin = from
                        stance = Stance(down: down, bend: bend, brake: brake)
                        channelTimes = times
                        // Speed bounds follow the sampled path, including pitch and lens.
                        // Short strokes ease throughout. Long orbits keep their cruise.
                        let base = down ? 0.66 : 0.61
                        let nominal = (0.65 - Double(layout.ballRadius) - Double(Self.firstPersonEyeGap)) / 1.8
                        let eased = max(0.16, base * sqrt(cost / nominal), 1.92 * cost)
                        if eased <= 0.95 {
                            seconds = eased
                            ramp = nil
                        } else {
                            let edge = down ? 0.30 : 0.26
                            seconds = max(0.95, cost + edge)
                            ramp = edge
                        }
                        // Scale the chosen profile as a whole. The brake runs in real time.
                        let scale = Stance.referenceDuration(entering: down) / base
                        seconds = seconds * scale + (brake?.seconds ?? 0)
                        ramp = ramp.map { $0 * scale }
                    }
                }
                transition = .init(origin:origin,start:time,duration:max(duration ?? seconds,seconds),lift:lift,
                                   targetYaw:pose.yaw+Self.angleDelta(pose.yaw,target.yaw),previousTargetYaw:target.yaw,
                                   fixedTarget:targetOverride,framing:framedPath,
                                   rampSeconds: ramp, channelTimes: channelTimes,
                                   destination: usesGeneral ? destination : nil, stance: stance)
            }
        } else if transition == nil { pose=target }
        if var move=transition {
            move.fixedTarget=targetOverride
            move.targetYaw += Self.angleDelta(move.previousTargetYaw,target.yaw)
            move.previousTargetYaw=target.yaw; transition=move
        }
        if next.cloth != nil { return true }
        if next.view == .thirdPerson {
            if next.fixedAxisOrbit == true {
                let offset = Self.strikeOffset(shot)
                let requestedRadius = hypot(next.distance + offset.x, offset.y)
                if hypot(target.eye.x - shot.cue.x, target.eye.z - shot.cue.z) < requestedRadius - 0.001 {
                    diagnostic = "room-distance-clamped"
                }
            } else {
                let desired = next.distance * Self.legacyRadius(shot.bearing + next.observationYaw) / Self.legacyRadius(shot.bearing)
                if hypot(target.eye.x-shot.strike.x,target.eye.z-shot.strike.z) < desired-0.001 { diagnostic="room-distance-clamped" }
            }
        } else if next.view == .firstPerson, state.firstPersonClearanceLift > 0.001 { diagnostic="table-clearance-lift" }
        if next.view == .overview, next.overviewFramingLift > 0 { diagnostic="overview-framing-lift" }
        // During a continuing aim return, only update the destination, never restart its clock.
        return true
    }
    /// Pure endpoint terms reused only while constructing one sampled motion.
    /// No scene visibility, live pose, or recording state is retained here.
    private struct PreparedFraming {
        let start: SIMD2<Float>
        let end: SIMD2<Float>
        let fromYaw: Float
        let toYaw: Float
        let fromRadius: Float
        let toRadius: Float

        init?(from origin: Pose, to target: Pose, along framing: FramingPath, layout: Layout) {
            guard let start = origin.project(framing.start, layout: layout),
                  let end = target.project(framing.end, layout: layout) else { return nil }
            self.start = start
            self.end = end
            let from = origin.eye - framing.start, to = target.eye - framing.end
            fromYaw = atan2(from.z, from.x)
            toYaw = atan2(to.z, to.x)
            fromRadius = hypot(from.x, from.z)
            toRadius = hypot(to.x, to.z)
        }
    }
    private static func stanceBend(from origin: Pose, to target: Pose, path: FramingPath,
                                   down: Bool, elevation: Float, lift: Float) -> Float {
        let a = origin.eye - path.start, b = target.eye - path.end
        let delta = (hypot(a.x, a.z) - hypot(b.x, b.z)) * (down ? 1 : -1)
        let rise = (a.y - b.y) * (down ? 1 : -1)
        guard delta > 0, rise > 0 else { return 0 }
        // The peak of p²(1-p) is 4/27. Fade the lean for steep or obstructed shots.
        let strength = min(1, rise / 0.50) * max(0, min(1, (0.25 - abs(elevation)) / 0.13))
            * max(0, 1 - lift / 0.10)
        return min(0.65, 0.016 * 27 / (4 * delta)) * strength * (down ? 1 : -1)
    }

    private static func framedPose(from origin: Pose, to target: Pose, along framing: FramingPath,
                                   at blend: Float, layout: Layout, prepared: PreparedFraming? = nil, bend: Float = 0) -> Pose? {
        if blend <= 0 { return layout.legalEye(origin.eye) ? origin : nil }
        if blend >= 1 { return layout.legalEye(target.eye) ? target : nil }
        guard let prepared = prepared ?? PreparedFraming(from: origin, to: target, along: framing, layout: layout) else { return nil }
        let start = prepared.start, end = prepared.end

        // Interpolate around the framed subject so switching from the other side
        // of the table cannot send the eye through that point.
        let point = framing.point(at: blend)
        let fromYaw = prepared.fromYaw, toYaw = prepared.toYaw
        let bearing = fromYaw + angleDelta(fromYaw, toYaw) * blend
        let back = SIMD2<Float>(cos(bearing), sin(bearing))
        let fromRadius = prepared.fromRadius, toRadius = prepared.toRadius
        let lean = bend >= 0 ? blend : 1 - blend
        let radialBlend = blend + abs(bend) * blend * (1 - blend) * lean * (bend >= 0 ? 1 : -1)
        let preferredRadius = fromRadius + (toRadius - fromRadius) * radialBlend
        let wallX = abs(back.x) > 0.00001
            ? (layout.roomHalfExtents.x - (back.x > 0 ? point.x : -point.x)) / abs(back.x) : Float.infinity
        let wallZ = abs(back.y) > 0.00001
            ? (layout.roomHalfExtents.y - (back.y > 0 ? point.z : -point.z)) / abs(back.y) : Float.infinity
        let radius = min(preferredRadius, min(wallX, wallZ) - 0.0001)
        guard radius > 0.001 else { return nil }
        let eye = SIMD3<Float>(point.x + radius * back.x,
                               origin.eye.y + (target.eye.y - origin.eye.y) * blend,
                               point.z + radius * back.y)
        guard layout.legalEye(eye) else { return nil }

        let screen = start + (end - start) * blend
        let fov = origin.verticalFOV + (target.verticalFOV - origin.verticalFOV) * blend
        let tangent = tan(fov * .pi / 360)
        let ray = simd_normalize(SIMD3<Float>((2 * screen.x - 1) * tangent * layout.aspect,
                                              (1 - 2 * screen.y) * tangent, -1))
        let delta = point - eye
        // With zero roll the camera's right vector stays in XZ. Match that
        // component first, then solve pitch from the remaining forward depth.
        let rightRatio = simd_length(delta) * ray.x / radius
        let yaw = bearing - asin(min(0.999999, max(-0.999999, rightRatio)))
        let forwardDepth = -cos(yaw) * delta.x - sin(yaw) * delta.z
        let pitch = atan2(delta.y, forwardDepth) + atan((2 * screen.y - 1) * tangent)
        return .looking(eye: eye, yaw: yaw, pitch: pitch, verticalFOV: fov)
    }

    /// Independent channels preserve the accepted orbit speed. In particular,
    /// tangential eye travel is not subjected to the old 1.8 m/s chord limit.
    private static func channelTimes(from origin: Pose, to target: Pose, framing: FramingPath?,
                                     layout: Layout, bend: Float = 0) -> [Double]? {
        let steps = 96
        let prepared: PreparedFraming?
        if let framing {
            guard let endpoints = PreparedFraming(from: origin, to: target, along: framing, layout: layout) else { return nil }
            prepared = endpoints
        } else {
            prepared = nil
        }
        var times = [0.0]
        var previous = origin
        for step in 1...steps {
            let u = Float(step) / Float(steps)
            let current: Pose
            var travel: Double
            if let framing {
                guard let p = framedPose(from: origin, to: target, along: framing, at: u, layout: layout, prepared: prepared, bend: bend) else { return nil }
                current = p
                let a = previous.eye - framing.point(at: Float(step - 1) / Float(steps))
                let b = current.eye - framing.point(at: u)
                let orbit = abs(angleDelta(atan2(a.z, a.x), atan2(b.z, b.x)))
                let radial = abs(hypot(b.x, b.z) - hypot(a.x, a.z))
                let anchor = simd_distance(framing.start, framing.end) / Float(steps)
                travel = max(Double(orbit) / TurnPace.selection120.radiansPerSecond,
                             Double(radial) / 3, Double(anchor) / 3)
            } else {
                current = .looking(eye: simd_mix(origin.eye, target.eye, SIMD3(repeating: u)),
                    yaw: origin.yaw + angleDelta(origin.yaw, target.yaw) * u,
                    pitch: origin.pitch + (target.pitch - origin.pitch) * u,
                    verticalFOV: origin.verticalFOV + (target.verticalFOV - origin.verticalFOV) * u)
                travel = Double(simd_distance(current.eye, previous.eye)) / 1.8
            }
            travel = max(travel,
                Double(abs(angleDelta(previous.yaw, current.yaw))) / TurnPace.selection120.radiansPerSecond,
                Double(abs(current.eye.y - previous.eye.y)) / 1.8,
                Double(abs(current.pitch - previous.pitch)) / (.pi / 2),
                Double(abs(current.verticalFOV - previous.verticalFOV)) / 40)
            times.append(times.last! + travel)
            previous = current
        }
        return times
    }

    private static func framedDuration(from origin: Pose, to target: Pose, along framing: FramingPath,
                                       layout: Layout) -> Double {
        // The moving anchor and room boundary bend the path. Estimate the
        // largest local rate at construction time instead of treating it as a chord.
        let steps = 48
        guard let prepared = PreparedFraming(from: origin, to: target, along: framing, layout: layout) else { return 0 }
        var previous = origin
        var maximumSeconds: Float = 0
        for step in 1...steps {
            guard let current = framedPose(from: origin, to: target, along: framing,
                                           at: Float(step) / Float(steps), layout: layout, prepared: prepared) else { return 0 }
            let distance = simd_distance(previous.eye, current.eye)
            let a = previous.forward, b = current.forward
            let angle = atan2(simd_length(simd_cross(a, b)), simd_dot(a, b))
            maximumSeconds = max(maximumSeconds, distance / 1.8, angle / (.pi / 2))
            previous = current
        }
        // A small margin covers the difference between adjacent samples and
        // the continuous path. The quintic ease has a peak derivative of 1.875.
        return Double(maximumSeconds) * Double(steps) * 1.875 * 1.025
    }

    mutating func advance(to now: Double, clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        guard now.isFinite, now>=time else { return }; time=now
        let sightlines = state.anchoredTransitions == true && state.view == .firstPerson ? nil : clear
        guard let move=transition, let target=move.fixedTarget ?? Self.evaluate(state:state,shot:shot,layout:layout,clear:sightlines) else { return }
        let u=Float(min(1,max(0,(now-move.start)/move.duration)))
        if let brake = move.stance?.brake, now - move.start < brake.seconds,
           let braking = brake.pose(after: now - move.start, layout: layout) {
            pose = braking
            return
        }
        let t=move.blend(at: now)
        if let walk = move.walk {
            let xz = walk.eye(from: .init(move.origin.eye.x, move.origin.eye.z), blend: t)
            let eye = SIMD3(xz.x, move.origin.eye.y, xz.y)
            guard layout.legalEye(eye) else { takeOverWalk(); diagnostic = "path-outside-safe-volume"; return }
            pose = .looking(eye: eye, yaw: move.origin.yaw + (move.targetYaw - move.origin.yaw) * t,
                            pitch: move.origin.pitch + (target.pitch - move.origin.pitch) * move.timeBlend(at: now),
                            verticalFOV: target.verticalFOV)
            if u >= 1 { pose = target; transition = nil }
            return
        }
        if let framing = move.framing,
           let framed = Self.framedPose(from: move.origin, to: target, along: framing, at: t, layout: layout, bend: move.stance?.bend ?? 0) {
            pose = framed
            if u >= 1 { transition = nil }
            return
        }
        var eye=simd_mix(move.origin.eye,target.eye,SIMD3(repeating:t))
        eye.y += 4*t*(1-t)*move.lift
        guard layout.legalEye(eye) else { transition=nil; diagnostic="path-outside-safe-volume"; return }
        // Follow a quaternion arc, then solve the gaze from the lifted eye. This
        // avoids the zero-length gaze produced by blending opposite look vectors.
        let rotation=Pose.looking(eye:eye, yaw:move.origin.yaw+(move.targetYaw-move.origin.yaw)*t,
                                  pitch:move.origin.pitch+(target.pitch-move.origin.pitch)*t,verticalFOV:60).orientation
        let gaze=rotation.act(SIMD3<Float>(0,0,-2)) - SIMD3<Float>(0,4*t*(1-t)*move.lift,0)
        let d=simd_normalize(gaze)
        pose = .looking(eye:eye,yaw:atan2(-d.z,-d.x),pitch:asin(min(1,max(-1,d.y))),
                        verticalFOV:move.origin.verticalFOV+(target.verticalFOV-move.origin.verticalFOV)*t)
        if u>=1 { pose=target; transition=nil }
    }
    mutating func apply(_ input: Input,
                        clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        advance(to:input.time)
        let maximumLift: Float = state.anchoredTransitions == true || (input.shot ?? shot).observationOnlyAddress == true ? 0.65 : 0.20
        if let lift=input.clearanceLift, lift.isFinite, (0...(maximumLift + 0.0001)).contains(lift) {
            state.firstPersonClearanceLift=lift
        }
        switch input.kind {
        case .restore: if let value=input.snapshot { _=restore(value,requireSameContext: !input.restoringBoard) }
        case .focus: if let point=input.point {
            // Historical focus inputs ignored animated; preserve those recordings.
            focus(on:point, animated:state.generalTiming == .selectionMatchedV1 ? input.animated : true)
        }
        case .target: if let shot=input.shot {
            selectTarget(shot: shot, preservesVisiblePose: input.preservesVisiblePose == true, animated: input.animated,
                         turnPace: input.turnPace ?? (input.pacedTargetTurn == true ? .original180 : nil))
        }
        case .watchBreak: watchBreak(animated: input.animated, duration: input.breakPullbackSeconds)
        case .observeCloth:
            if let point = input.point {
                observeCloth(point, animated: input.animated, fixedOrbit: input.fixedClothOrbit == true)
            }
        case .beginObservation: beginObservation()
        case .pan: pan(input.delta)
        case .pinch: pinch(input.scale, preservingPitch: input.preservePinchPitch == true, clear: clear)
        case .view:
            if let view = input.view {
                _ = select(view, animated: input.animated, shot: input.shot, turnPace: input.turnPace,
                           resetThirdPerson: input.resetThirdPerson == true, naturalStance: input.naturalStance == true)
            }
        case .aim: if let shot=input.shot { updateShot(shot,manuallyAimed:true) }
        case .shot: if let shot=input.shot { updateShot(shot,manuallyAimed:false) }
        case .release: release()
        case .layout: if let layout=input.layout { setLayout(layout) }
        case .context: if let context=input.context { setContext(context) }
        }
    }
    static func angleDelta(_ a: Float, _ b: Float) -> Float { atan2(sin(b-a),cos(b-a)) }
}

private extension SIMD4 where Scalar == Float {
    var allFinite: Bool { x.isFinite && y.isFinite && z.isFinite && w.isFinite }
}

// MARK: - Virtual cue observation (XZ metres, yaw from the anchor toward the eye)
extension P01CameraMotion {
    struct ClothObservation: Codable, Equatable {
        var point: SIMD2<Float>
        var gap: Float
        var yaw: Float
        var height: Float
        var fov: Float
        var turnSign: Float
        // A gesture can take ownership before the new point has reached its framing.
        var handoff: SIMD4<Float> = .zero // eye XZ residual, yaw and pitch residual
        // Gap chooses the tap destination. Once there, orbit the virtual cue just like
        // the real one. A nil radius preserves the geometry of v83 recordings.
        var orbitRadius: Float? = nil

        static let defaultGap: Float = 0.8
        static func limits(_ layout: Layout) -> ClosedRange<Float>? {
            let room = layout.roomHalfExtents - layout.tableHalfExtents
            let upper = min(room.x, room.y) - 0.01
            return upper >= 0.24 ? 0.24...upper : nil
        }

        func camera(_ layout: Layout) -> Pose? {
            guard let limits = Self.limits(layout), limits.contains(gap),
                  abs(point.x) < layout.tableHalfExtents.x, abs(point.y) < layout.tableHalfExtents.y,
                  yaw.isFinite, height.isFinite, fov > 1, fov < 170, handoff.allFinite else { return nil }
            let base: SIMD2<Float>
            if let orbitRadius {
                guard orbitRadius.isFinite, orbitRadius > 0 else { return nil }
                base = point + SIMD2(cos(yaw), sin(yaw)) * orbitRadius
            } else {
                base = RailTrack(half: layout.tableHalfExtents, gap: gap).intersection(point, yaw: yaw)
            }
            let eyeXZ = base + SIMD2(handoff.x, handoff.y)
            let eye = SIMD3(eyeXZ.x, layout.surfaceY + height, eyeXZ.y)
            guard layout.legalEye(eye) else { return nil }
            let pitch = atan2(layout.ballRadius - height, simd_distance(point, eyeXZ))
                + atan(0.34 * tan(fov * .pi / 360))
            return .looking(eye: eye, yaw: yaw + handoff.z, pitch: pitch + handoff.w, verticalFOV: fov)
        }
    }

    /// Arc length starts at the middle of the +X end rail, increasing toward +Z.
    /// Reflect one straight–quarter circle–straight quadrant to cover the whole table.
    struct RailTrack: Codable {
        let half: SIMD2<Float>
        let gap: Float
        var quarter: Float { half.x + half.y + .pi / 2 * gap }

        func distance(_ eye: SIMD2<Float>) -> Float {
            simd_length(simd_max(simd_abs(eye) - half, .zero))
        }

        func intersection(_ point: SIMD2<Float>, yaw: Float) -> SIMD2<Float> {
            let axis = SIMD2(cos(yaw), sin(yaw))
            var lo: Float = 0, hi = 2 * simd_length(half) + gap
            for _ in 0..<24 {
                let d = (lo + hi) / 2
                if distance(point + axis * d) < gap { lo = d } else { hi = d }
            }
            return point + axis * hi
        }

        func station(_ p: SIMD2<Float>) -> Float {
            let q = simd_abs(p) - half
            let s: Float
            if q.y <= 0 && q.y <= q.x { s = abs(p.y) }
            else if q.x <= 0 { s = quarter - abs(p.x) }
            else { s = half.y + gap * atan2(q.y, q.x) }
            return (p.y < 0 ? -1 : 1) * (p.x < 0 ? 2 * quarter - s : s)
        }

        func eye(at distance: Float) -> SIMD2<Float> {
            let d = distance.remainder(dividingBy: 4 * quarter)
            let s = min(abs(d), 2 * quarter - abs(d))
            let signs = SIMD2<Float>(abs(d) > quarter ? -1 : 1, d < 0 ? -1 : 1)
            if s <= half.y { return signs * SIMD2(half.x + gap, s) }
            if s >= quarter - half.x { return signs * SIMD2(quarter - s, half.y + gap) }
            let a = (s - half.y) / gap
            return signs * (half + SIMD2(cos(a), sin(a)) * gap)
        }
    }

    struct Walk: Codable {
        var track: RailTrack
        var start: Float
        var travel: Float
        var approach: Float
        // Optional so snapshots of pre-v83.4 walks finish on their original path.
        var destination: SIMD2<Float>?
        var entrySpan: Float?
        var pacedEntry: Bool?

        init(track: RailTrack, from origin: SIMD2<Float>, to end: SIMD2<Float>, turnSign: Float) {
            self.track = track
            start = track.station(origin)
            let projected = track.eye(at: start)
            approach = simd_distance(origin, projected)
            travel = (track.station(end) - start).remainder(dividingBy: 4 * track.quarter)
            if abs(abs(travel) - 2 * track.quarter) < 0.00001 { travel = abs(travel) * turnSign }
            // A shared supporting half-plane of the table is convex. Move both axes
            // together there, including an exit above the table via the nearest side.
            let foot = simd_clamp(projected, -track.half, track.half)
            let normal = (projected - foot) / track.gap
            let endFoot = simd_clamp(end, -track.half, track.half)
            let clearance = min(track.gap, track.distance(origin)) - 0.00001
            if simd_dot(end - foot, normal) >= clearance
                || simd_dot(origin - endFoot, (end - endFoot) / track.gap) >= clearance
                || abs(travel) < 0.00001 {
                destination = end
            } else {
                // Fade the offset while already walking. It and its derivative
                // vanish by the join, within one radian of the starting normal.
                entrySpan = min(track.gap, abs(travel))
            }
        }

        func eye(from origin: SIMD2<Float>, blend: Float) -> SIMD2<Float> {
            if let destination { return origin + (destination - origin) * blend }
            if let entrySpan {
                let along: Float
                if pacedEntry == true {
                    // Spread a long approach over a matching fraction of the time lookup.
                    // The path stays identical even for a very short arc near a rail.
                    let position = (abs(travel) + approach) * blend
                    let join = entrySpan + approach
                    along = position < join ? position * entrySpan / join : position - approach
                } else {
                    along = abs(travel) * blend
                }
                let rail = track.eye(at: start + (travel < 0 ? -along : along))
                let remaining = max(0, 1 - along / entrySpan)
                guard remaining > 0 else { return rail }
                // From beyond the rail, stay in the convex hull of the current
                // eye and the legal rail point, even when starting at a wall.
                let base = track.distance(origin) > track.gap + 0.00001 ? rail : track.eye(at: start)
                return rail + (origin - base) * (remaining * remaining)
            }
            let along = (approach + abs(travel)) * blend - approach
            if along < 0 { return origin + (track.eye(at: start) - origin) * (1 + along / approach) }
            return track.eye(at: start + (travel < 0 ? -along : along))
        }

        // Reuse the transition's distance lookup only for a curved entry with
        // changing clearance. Straight lines and constant-gap rails have unit speed.
        func pacing(from origin: SIMD2<Float>) -> (metres: Float, distances: [Double]?) {
            if let destination { return (simd_distance(origin, destination), nil) }
            guard approach > 0.00001 else { return (abs(travel), nil) }
            let count = max(64, Int(ceil((abs(travel) + (pacedEntry == true ? approach : 0)) / 0.01)))
            var previous = origin, distances = [0.0]
            distances.reserveCapacity(count + 1)
            var total = 0.0
            for i in 1...count {
                let point = eye(from: origin, blend: Float(i) / Float(count))
                total += Double(simd_distance(previous, point))
                distances.append(total)
                previous = point
            }
            return (Float(total), distances)
        }
    }

    @discardableResult
    mutating func observeCloth(_ p: SIMD3<Float>, animated: Bool, fixedOrbit: Bool = true) -> Bool {
        guard state.view != .firstPerson, state.watchingBreak != true,
              abs(p.y - layout.surfaceY) < 0.002, let limits = ClothObservation.limits(layout) else { return false }
        let point = SIMD2(p.x, p.z)
        let old = state.cloth
        if let old, simd_distance(old.point, point) < 0.001 { return false }
        let gap = min(limits.upperBound, old?.gap ?? ClothObservation.defaultGap)
        // A tap changes the anchor, keeping the visible heading even during an unfinished walk.
        var observation = ClothObservation(point: point, gap: gap, yaw: pose.yaw,
            height: pose.eye.y - layout.surfaceY, fov: pose.verticalFOV, turnSign: old?.turnSign ?? 1)
        let track = RailTrack(half: layout.tableHalfExtents, gap: gap)
        if fixedOrbit {
            let station = track.intersection(point, yaw: observation.yaw)
            observation.orbitRadius = min(simd_distance(point, station), layout.orbitClearance(around: point))
        }
        guard let target = observation.camera(layout) else { return false }
        let from = SIMD2(pose.eye.x, pose.eye.z), to = SIMD2(target.eye.x, target.eye.z)
        // A room-limited endpoint may sit inside the requested rail contour.
        // Use its actual contour for the walk, or a straight approach above the table.
        let clearance = track.distance(to)
        let approach = fixedOrbit && clearance > 0.0001 && clearance < gap - 0.00001
            ? RailTrack(half: track.half, gap: clearance) : track
        var walk = Walk(track: approach, from: from, to: to, turnSign: observation.turnSign)
        if fixedOrbit && (clearance <= 0.0001 || track.distance(from) == 0) { walk.destination = to }
        if fixedOrbit && walk.entrySpan != nil { walk.pacedEntry = true }
        if abs(walk.travel) > 0.0001 { observation.turnSign = walk.travel < 0 ? -1 : 1 }
        state.view = .thirdPerson
        state.lastAimView = .thirdPerson
        state.focusPoint = nil
        state.cloth = observation
        diagnostic = nil
        headBase = nil
        transition = nil
        let (metres, distances) = walk.pacing(from: from)
        if animated && (metres > 0.0001 || abs(target.pitch - pose.pitch) > 0.0001) {
            let seconds = max(0.32, 0.16 + Double(metres) / 3)
            transition = .init(origin: pose, start: time, duration: seconds, lift: 0,
                targetYaw: pose.yaw, previousTargetYaw: target.yaw,
                fixedTarget: target, walk: walk, rampSeconds: 0.16, channelTimes: distances)
        } else { pose = target }
        return true
    }

    private mutating func takeOverWalk() {
        guard transition?.walk != nil, var observation = state.cloth else { return }
        let eye = SIMD2(pose.eye.x, pose.eye.z)
        let delta = eye - observation.point
        observation.yaw = atan2(delta.y, delta.x)
        let shift: SIMD2<Float>
        if let targetRadius = observation.orbitRadius {
            let visibleRadius = simd_length(delta)
            let radius = visibleRadius > 0.0001 ? min(visibleRadius, layout.orbitClearance(around: observation.point)) : targetRadius
            observation.orbitRadius = radius
            shift = delta - SIMD2(cos(observation.yaw), sin(observation.yaw)) * radius
        } else {
            let track = RailTrack(half: layout.tableHalfExtents, gap: observation.gap)
            shift = eye - track.intersection(observation.point, yaw: observation.yaw)
        }
        observation.handoff = .init(shift.x, shift.y, Self.angleDelta(observation.yaw, pose.yaw), 0)
        if let base = observation.camera(layout) {
            observation.handoff.w = pose.pitch - base.pitch
            state.cloth = observation
            transition = nil
        }
    }

    private mutating func moveCloth(delta: SIMD2<Float> = .zero, scale: Float = 1) {
        takeOverWalk()
        guard var observation = state.cloth, let limits = ClothObservation.limits(layout) else { return }
        let yawChange = delta.x * Self.panRadiansPerPoint
        if yawChange != 0 { observation.turnSign = yawChange > 0 ? 1 : -1 }
        observation.height = Self.adjusted(observation.height + delta.y * 0.67 / layout.viewport.y,
            from: observation.height, within: 0.18...min(1.8, layout.ceilingY - layout.surfaceY - 0.2))
        let gap = min(limits.upperBound, max(limits.lowerBound, observation.gap / scale))
        if let radius = observation.orbitRadius, scale != 1 {
            // Carry the zoom preference across taps, without resampling the rail
            // at the new heading or accumulating input beyond the room wall.
            let limit = layout.orbitClearance(around: observation.point)
            let next = min(limit, max(min(radius, limits.lowerBound), radius + (gap - observation.gap)))
            observation.gap = min(limits.upperBound, max(limits.lowerBound, observation.gap + (next - radius)))
            observation.orbitRadius = next
        } else {
            observation.gap = gap
        }
        // As the framing offset settles, only horizontal input may change the visible yaw.
        let heading = observation.yaw + observation.handoff.z + yawChange
        observation.handoff *= exp(-simd_length(delta) / 65 - abs(log(scale)) * 4)
        observation.yaw = Self.angleDelta(0, heading - observation.handoff.z)
        guard let target = observation.camera(layout) else { return }
        state.cloth = observation
        pose = target
    }
}
