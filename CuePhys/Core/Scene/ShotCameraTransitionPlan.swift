import Foundation
import SceneKit

/// A presentation decision from one accepted, complete shot. It never runs physics.
/// Build on the solve worker; the render/main threads consume only this small value.
struct ShotCameraTransitionPlan: Equatable, Sendable {
    enum Reason: String, Sendable { case targetPocket, targetCushion, targetRest, shotEnd }
    enum Target: Equatable, Sendable { case nominated(String), firstContact }
    struct Event: Equatable, Sendable {
        enum Kind: Equatable, Sendable {
            case contact(String, String), cushion(String), pocket(String)
        }
        let time: Float
        let kind: Kind
    }
    struct Facts: Sendable {
        var complete: Bool
        var duration: Float
        var balls: Set<String>
        var events: [Event]
        /// Zero denotes a ball that was stationary throughout, not a stopping event.
        var finalRest: [String: Float]
        var unknownCushionBalls: Set<String> = []
    }

    let reason: Reason
    let time: Float
    let targets: Set<String>
    let requiredBallNames: Set<String>

    static func make(facts: Facts, target: Target) -> Self? {
        guard facts.complete, facts.duration.isFinite, facts.duration >= 0 else { return nil }
        let events = facts.events.filter { $0.time.isFinite && $0.time >= 0 && $0.time <= facts.duration }
        let cue = ShotInput.cueBallName
        func end(_ targets: Set<String> = []) -> Self {
            .init(reason: .shotEnd, time: facts.duration, targets: targets, requiredBallNames: facts.balls)
        }
        guard let first = events.compactMap({ event -> Float? in
            if case let .contact(a, b) = event.kind, a == cue || b == cue { return event.time }
            return nil
        }).min() else { return end() }
        // Match the engine's connected simultaneous contact group, independent of ordering.
        let tolerance = max(Float(SpatialQuizJudgement.contactTimeGroup), first.ulp)
        let simultaneous = events.filter { abs($0.time - first) <= tolerance }
        var connected: Set<String> = [cue]
        var changed = true
        while changed {
            changed = false
            for event in simultaneous {
                guard case let .contact(a, b) = event.kind,
                      connected.contains(a) || connected.contains(b) else { continue }
                changed = connected.insert(a).inserted || changed
                changed = connected.insert(b).inserted || changed
            }
        }
        connected.remove(cue)
        connected.formIntersection(facts.balls)
        let targets: Set<String>
        switch target {
        case .firstContact: targets = connected
        case .nominated(let name):
            guard connected.contains(name) else { return end() }
            targets = [name]
        }
        guard !targets.isEmpty else { return end() }
        func earliest(_ matches: (Event.Kind) -> Bool) -> Float? {
            events.filter { $0.time >= first - tolerance && matches($0.kind) }.map(\.time).min()
        }
        if let pot = earliest({ if case .pocket(let ball) = $0 { return targets.contains(ball) }; return false }) {
            return .init(reason: .targetPocket, time: pot, targets: targets, requiredBallNames: targets)
        }
        // Missing material provenance cannot prove either "first rail" or "no rail".
        guard targets.isDisjoint(with: facts.unknownCushionBalls) else { return end(targets) }
        if let rail = earliest({ if case .cushion(let ball) = $0 { return targets.contains(ball) }; return false }) {
            return .init(reason: .targetCushion, time: rail, targets: targets, requiredBallNames: targets)
        }
        let rests = targets.compactMap { facts.finalRest[$0] }
        guard rests.count == targets.count, rests.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= facts.duration }),
              let rest = rests.max(), rest > first else { return end(targets) }
        return .init(reason: .targetRest, time: rest, targets: targets, requiredBallNames: targets)
    }

    /// Planar presentation uses authoritative event frames, not sampled screen positions.
    static func make(prediction: ShotPrediction, target: Target) -> Self? {
        guard prediction.hasFinalTableState, let recorder = prediction.recorder else { return nil }
        var facts = Facts(complete: true, duration: prediction.duration,
                          balls: Set(recorder.framesByBallName.keys), events: [], finalRest: [:])
        for (name, frames) in recorder.framesByBallName {
            if let rest = finalRest(in: frames) { facts.finalRest[name] = rest }
        }
        let geometry = TableGeometry.chineseEightBallCuePhys(surfaceY: BTTablePhysics.surfaceY)
        for event in prediction.events {
            switch event.kind {
            case let .ballBall(a, b): facts.events.append(.init(time: event.time, kind: .contact(a, b)))
            case let .pocket(ball, _): facts.events.append(.init(time: event.time, kind: .pocket(ball)))
            case .ballCushion(let ball):
                // Local contacts carry their own material and incoming interval below.
                if recorder.localStaticContacts.contains(where: {
                    $0.ballName == ball && Float($0.contact.time) == event.time
                }) { continue }
                guard let index = event.cushionIndex, index >= 0,
                      index < geometry.linearCushions.count + geometry.circularCushions.count,
                      recorder.contactSounds.contains(where: {
                          $0.ball == ball && $0.time == event.time && $0.other == "cushion_\(index)"
                              && $0.approachSpeed.isFinite && $0.approachSpeed > 0
                      }) else { facts.unknownCushionBalls.insert(ball); continue }
                // contactSounds is the recorded physical impulse, never the audio playback clock.
                let material = geometry.linearCushions.indices.contains(index)
                    ? geometry.linearCushions[index].soundSurface : .jaw
                if material == .cushion || material == .jaw {
                    facts.events.append(.init(time: event.time, kind: .cushion(ball)))
                } else if material != .liner { facts.unknownCushionBalls.insert(ball) }
            }
        }
        if !recorder.localStaticContacts.isEmpty {
            recorder.prepareLocalIntervalIndex()
            do {
                let surfaces = try PocketGeometryAsset.load().surfaceRoles()
                let exteriorCount = try SpatialPracticeGeometry.exteriorSurfaces().count
                for event in recorder.localStaticContacts {
                    let contact = event.contact
                    guard event.geometryID == "table-contact-geometry", contact.surface >= 0,
                          contact.surface < surfaces.count + exteriorCount,
                          [contact.normal.x, contact.normal.y, contact.normal.z].allSatisfy(\.isFinite),
                          simd_length_squared(contact.normal) > 0 else {
                        facts.unknownCushionBalls.insert(event.ballName); continue
                    }
                    guard surfaces.indices.contains(contact.surface), surfaces[contact.surface] == .cushion,
                          contact.time > 0 else { continue }
                    guard let incoming = recorder.localInterval(ballName: event.ballName, time: contact.time, incoming: true)?
                        .sample(at: contact.time, beforeEndpoint: true) else {
                        facts.unknownCushionBalls.insert(event.ballName); continue
                    }
                    let approach = -simd_dot(incoming.velocity, contact.normal)
                    guard approach.isFinite else { facts.unknownCushionBalls.insert(event.ballName); continue }
                    if approach > 0 {
                        facts.events.append(.init(time: Float(contact.time), kind: .cushion(event.ballName)))
                    }
                }
            } catch {
                facts.unknownCushionBalls.formUnion(recorder.localStaticContacts.map(\.ballName))
            }
        }
        return make(facts: facts, target: target)
    }

    /// Last submitted state wins equal timestamps. A later impact invalidates an earlier rest.
    static func finalRest(in frames: [BallFrame]) -> Float? {
        var committed: [Float: BallFrame] = [:]
        for frame in frames {
            guard frame.time.isFinite, frame.time >= 0 else { return nil }
            committed[frame.time] = frame
        }
        let ordered = committed.keys.sorted().compactMap { committed[$0] }
        guard ordered.last?.state == .stationary else { return nil }
        guard let lastActive = ordered.lastIndex(where: { $0.state != .stationary }) else { return 0 }
        guard lastActive + 1 < ordered.count else { return nil }
        return ordered[lastActive + 1].time
    }
}

/// SceneKit may apply different ball nodes on its render thread. Schedule only after every
/// relevant node has applied the threshold; recheck cancellation when the main actor consumes.
final class ShotCameraTransitionPlayback: @unchecked Sendable {
    let id = UUID()
    let plan: ShotCameraTransitionPlan
    private let lock = NSLock()
    private var applied: [String: Float] = [:]
    private var scheduled = false
    private var consumed = false
    private var cancelled = false

    init(plan: ShotCameraTransitionPlan) { self.plan = plan }

    var appliedSimulationTimes: [String: Float] {
        lock.lock(); defer { lock.unlock() }
        return applied
    }

    func didApply(ballName: String, time: Float) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard !cancelled, !consumed, time.isFinite, time >= 0,
              plan.requiredBallNames.contains(ballName) else { return false }
        applied[ballName] = max(applied[ballName] ?? 0, time)
        guard !scheduled, !plan.requiredBallNames.isEmpty,
              plan.requiredBallNames.allSatisfy({ (applied[$0] ?? -.infinity) >= plan.time }) else { return false }
        scheduled = true
        return true
    }

    /// Also used at the real completion boundary when a node had no playable frames.
    func consume() -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard !cancelled, !consumed else { return false }
        consumed = true
        return true
    }

    var isPending: Bool {
        lock.lock(); defer { lock.unlock() }
        return !cancelled && !consumed
    }

    func cancel() { lock.lock(); cancelled = true; lock.unlock() }
}
