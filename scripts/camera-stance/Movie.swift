
#if DEBUG && targetEnvironment(simulator)
extension PositionPlayViewModel {
    // Drive the same two requests as the player-view buttons in an idle fixture.
    @MainActor
    private func recordStancePaces() async {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        func write(_ name: String, _ data: Data) throws {
            try data.write(to: dir.appendingPathComponent(name), options: .atomic)
        }
        enum Failure: Error { case unavailable, refused, timeout }
        do {
            try await Task.sleep(nanoseconds: 2_500_000_000)
            guard let rig = scene.cameraRig, rig.dailyStanceTrial, rig.p01AnchoredTransitions,
                  requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true)
            else { throw Failure.unavailable }
            try write("ready", Data())
            var last = ""
            for _ in 0..<6000 {
                try await Task.sleep(nanoseconds: 50_000_000)
                guard let name = try? String(contentsOf: dir.appendingPathComponent("stance-go"), encoding: .utf8),
                      name != last, ["O","A","B","C"].contains(String(name.prefix(1))),
                      name.allSatisfy({ $0.isLetter || $0.isNumber }) else { continue }
                last = name
                UserDefaults.standard.set(String(name.prefix(1)), forKey: "stancePace")
                var frames = [P01CameraMotion.Snapshot]()
                var stamps = [Double]()
                for view in [CameraRig.PlayerView.firstPerson, .thirdPerson] {
                    guard !rig.isTransitioning, let from = rig.p01Snapshot else { throw Failure.unavailable }
                    stamps.append(Date.timeIntervalSinceReferenceDate)
                    guard requestPlayerView(view, resetThirdPerson: view == .thirdPerson && rig.p01AnchoredTransitions),
                          let start = rig.p01Snapshot, start.motion?.stance != nil else { throw Failure.refused }
                    for _ in 0..<500 where rig.isTransitioning {
                        try await Task.sleep(nanoseconds: 10_000_000)
                    }
                    guard !rig.isTransitioning, let end = rig.p01Snapshot else { throw Failure.timeout }
                    stamps.append(Date.timeIntervalSinceReferenceDate)
                    frames += [from, start, end]
                    try await Task.sleep(nanoseconds: view == .firstPerson ? 1_200_000_000 : 850_000_000)
                }
                try write(name + "-time.json", JSONEncoder().encode(stamps))
                try write(name + ".json", JSONEncoder().encode(frames))
            }
        } catch {
            try? write("failure", Data(String(describing: error).utf8))
        }
    }
}
#endif
