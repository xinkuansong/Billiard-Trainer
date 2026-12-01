import Foundation

// A durable copy, never a mutation of the live result. Summary/retry screens keep
// their exact accepted playback until their owning session is released.
extension SeparationShot {
    var withoutReplay: Self {
        var result = self
        result.trajectory = []; result.frames = [:]
        result.captures = []; result.sounds = []
        result.replayDiscarded = true
        return result
    }
}

extension SpatialPracticeRecord.Shot {
    var withoutReplay: Self {
        var result = self
        result.paths = [:]; result.sounds = nil; result.camera = nil
        result.replayDiscarded = true
        return result
    }
}

extension SpatialQuizRecord {
    var retainingRequiredReplays: Self {
        guard status != .active else { return self }
        var result = self
        if var shot = latestShot { shot.physical = shot.physical.withoutReplay; result.latestShot = shot }
        result.bookmark = nil
        return result
    }
}

extension SeparationPracticeRecord {
    var retainingRequiredReplays: Self {
        var result = self
        // The current first answer is used for side-by-side retry comparison.
        // Past questions keep their frozen score/input/events, not their frames.
        result.attempts = attempts.map {
            status == .active && $0.questionID == current?.id ? $0 : $0.withoutReplay
        }
        if status != .active {
            result.latestShot = latestShot?.withoutReplay
            result.initialPoses = [:]; result.finalPoses = [:]
            result.viewBookmark = nil; result.shotBookmark = nil
        }
        return result
    }
}

extension BankPracticeRecord {
    var retainingRequiredReplays: Self {
        guard status != .active else { return self }
        var result = self
        if var shot = latestShot { shot.physical = shot.physical.withoutReplay; result.latestShot = shot }
        result.initialPoses = [:]; result.finalPoses = [:]
        result.viewBookmark = nil; result.shotBookmark = nil
        return result
    }
}

extension KickPracticeRecord {
    var retainingRequiredReplays: Self {
        guard status != .active else { return self }
        var result = self
        if var shot = latestShot { shot.physical = shot.physical.withoutReplay; result.latestShot = shot }
        result.initialPoses = [:]; result.finalPoses = [:]
        result.viewBookmark = nil; result.shotBookmark = nil
        return result
    }
}

extension KBallPracticeRecord {
    var retainingRequiredReplays: Self {
        guard status != .active else { return self }
        var result = self
        if var shot = latestShot { shot.physical = shot.physical.withoutReplay; result.latestShot = shot }
        result.initialPoses = [:]; result.finalPoses = [:]
        result.viewBookmark = nil; result.shotBookmark = nil
        return result
    }
}

extension DefensePracticeRecord {
    var retainingRequiredReplays: Self {
        guard status != .active else { return self }
        var result = self
        if var shot = latestShot { shot.physical = shot.physical.withoutReplay; result.latestShot = shot }
        result.initialPoses = [:]; result.finalPoses = [:]
        result.viewBookmark = nil; result.shotBookmark = nil
        return result
    }
}

extension TwoBallPracticeRecord {
    var retainingRequiredReplays: Self {
        guard status != .active else { return self }
        var result = self
        if var shot = latestShot { shot.physical = shot.physical.withoutReplay; result.latestShot = shot }
        result.initialPoses = [:]; result.finalPoses = [:]
        result.viewBookmark = nil; result.shotBookmark = nil
        return result
    }
}

extension ThreeBallPracticeRecord {
    var retainingRequiredReplays: Self {
        guard status != .active else { return self }
        var result = self
        if var shot = latestShot { shot.physical = shot.physical.withoutReplay; result.latestShot = shot }
        if var checkpoint = firstStageCheckpoint {
            checkpoint.shot.physical = checkpoint.shot.physical.withoutReplay
            checkpoint.initialPoses = [:]; checkpoint.finalPoses = [:]
            checkpoint.viewBookmark = nil; checkpoint.shotBookmark = nil
            result.firstStageCheckpoint = checkpoint
        }
        result.initialPoses = [:]; result.finalPoses = [:]
        result.viewBookmark = nil; result.shotBookmark = nil
        return result
    }
}
