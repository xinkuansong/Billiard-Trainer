// Diagnostic-only extension in the isolated copy. No extra solve or view mutation.
extension PositionPlayViewModel {
    private struct MatchCommit {
        let generation: Int
        let epoch: Int
        let height: UInt32
        let source: UInt
        let nodes: [UInt]
        let detail: String
        let assists: Bool
    }

    private struct MatchState: Encodable {
        let t: Double
        let scene: UInt
        let version: Int
        let epoch: Int
        let board: BoardSnapshot
        let intent: PlannedShot?
        let height: UInt32
        let nodes: [UInt]
        let attached: [Bool]
        let detail: String
        let assists: Bool
        let flags: [String:Bool]
        let committed: Int?
        let committedEpoch: Int?
        let committedHeight: UInt32?
        let committedNodes: [UInt]?
        let committedDetail: String?
        let committedAssists: Bool?
        let committedSource: UInt?
        let solutionBoard: BoardSnapshot?
        let ballOrder: [String]?
        let solutionIntent: PlannedShot?
        let solutionTime: UInt32?
        let solutionSpeed: UInt32?
        let canPlayResult: Bool
    }

    private func inspectState() -> MatchState {
        let commit = releaseCommit
        let s = solvedShot
        let flags: [String:Bool] = [
            "predictInFlight":predictInFlight, "rerun":predictRerunWanted,
            "hasWork":livePreviewWork != nil, "pending":p01AimSolvePending,
            "computing":isComputing, "playing":isPlaying, "formation":isFormationEditing,
            "autoFeedback":pendingAutomaticPocketFeedback, "mergedEdit":mergedEditNeedsCamera,
            "pendingCamera":pendingCameraTarget != nil, "selection":p01TargetCameraSelection != nil,
            "topDown":temporaryTopDownActive, "adjusting":isAdjustingShot,
            "power":isPowerDragging, "wheel":isAimWheelDragging,
            "cameraMoving":scene.isCameraModeTransitioning || (scene.cameraRig?.isTransitioning ?? false),
            "cameraDamping":scene.cameraRig?.hasPendingDamping ?? false,
            "preview":livePreviewActive, "feasible":isFeasible, "free":aimMode == .free,
            "displayMatch":currentSolvedShotForDisplay != nil,
            "previewMatch":s.map { matchesPreviewContext($0) } ?? false
        ]
        return MatchState(t:CACurrentMediaTime(),scene:D24.id(scene),version:predictGeneration,
            epoch:livePreviewEpoch,board:currentSnapshot(),intent:currentShotIntent(),height:surfaceY.bitPattern,
            nodes:trajectoryNodes.map{D24.id($0)},attached:trajectoryNodes.map{ node in
                var cursor: SCNNode? = node
                while let p = cursor, p !== scene.rootNode { cursor = p.parent }
                return cursor === scene.rootNode
            },
            detail:String(describing:scene.effectiveTrajectoryDetail),assists:showsShotAssists,flags:flags,
            committed:commit?.generation,committedEpoch:commit?.epoch,committedHeight:commit?.height,
            committedNodes:commit?.nodes,committedDetail:commit?.detail,committedAssists:commit?.assists,
            committedSource:commit?.source,solutionBoard:s?.before,
            ballOrder:s.map{$0.before.onTable.keys.filter{$0 != PositionPlayBall.cueKey}},
            solutionIntent:s?.shot,solutionTime:s?.prediction.duration.bitPattern,
            solutionSpeed:s?.prediction.cueFinalSpeed.bitPattern,
            canPlayResult:s.map{$0.prediction.feasible && $0.prediction.hasFinalTableState} ?? false)
    }

    private struct EventBits: Encodable {
        let time: UInt32
        let subjects: [String]
        let normal: [UInt32]?
        let cushion: Int?
    }
    private struct PhysicsBits: Encodable {
        let cue, object: [[UInt32]]
        let extra: [String:[[UInt32]]]
        let final: [String:[UInt32]]
        let strike, contact: [UInt32]?
        let aim: [UInt32]
        let potted: [String]
        let events: [EventBits]
        let counts: [Int]
        let settled, feasible, cuePocketed, objectPocketed: Bool
        init(_ prediction: ShotPrediction) {
            func bits(_ v: SCNVector3) -> [UInt32] { [v.x.bitPattern,v.y.bitPattern,v.z.bitPattern] }
            cue = prediction.cuePath.map(bits)
            object = prediction.objectPath.map(bits)
            extra = prediction.extraBallPaths.mapValues { $0.map(bits) }
            final = prediction.finalPositions.mapValues(bits)
            strike = prediction.strikeDirection.map(bits)
            contact = prediction.firstContact.map(bits)
            aim = bits(prediction.aimDirection)
            potted = prediction.pocketedBalls
            counts = [prediction.cueCushionCount,prediction.objectCushionCount,prediction.cueCushionsBeforeContact]
            settled = prediction.hasFinalTableState
            feasible = prediction.feasible
            cuePocketed = prediction.cuePocketed
            objectPocketed = prediction.objectPocketed
            events = prediction.events.map { event in
                let values:[String]
                switch event.kind {
                case let .ballBall(a,b): values = ["ball",a,b]
                case let .ballCushion(a): values = ["rail",a]
                case let .pocket(a,b): values = ["pocket",a,b]
                }
                return EventBits(time:event.time.bitPattern,subjects:values,normal:event.contactNormal.map(bits),cushion:event.cushionIndex)
            }
        }
    }

    private struct Audit: Encodable {
        let before, after: MatchState
        let oldPhysics, newPhysics: PhysicsBits?
        let samePlan: Bool
    }
    private func recordRelease() {
        let before = inspectState()
        let old = solvedShot?.prediction
        let key = "d24-match-\(before.version).json"
        D24.mark("observeRelease", Double(before.version),source:D24.id(scene))
        DispatchQueue.main.asyncAfter(deadline:.now()+0.95) { [weak self] in
            guard let self else { return }
            let after = self.inspectState()
            let new = self.solvedShot?.prediction
            let audit = Audit(before:before,after:after,oldPhysics:old.map(PhysicsBits.init),
                              newPhysics:new.map(PhysicsBits.init),samePlan:old?.ordinaryShotCameraPlan == new?.ordinaryShotCameraPlan)
            let url = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent(key)
            do { try JSONEncoder().encode(audit).write(to:url,options:.atomic) }
            catch { fatalError(String(describing:error)) }
        }
    }
}
