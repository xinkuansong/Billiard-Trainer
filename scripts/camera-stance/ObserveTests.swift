
extension NaturalPreviewTests {
    func testLookClockAndEndpoints() throws {
        let c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        let target = c.shot.cue
        let pocket = SIMD3<Float>(0.35, 0.8, 0.35 * sqrt(3))
        var old = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: true))
        var trial = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket,
                                                               animated: true, natural: true))
        for entering in [true, false] {
            old.setHeld(entering, animated: true)
            trial.setHeld(entering, animated: true)
            XCTAssertEqual(old.pose, trial.pose)
            var frames = 0, oldFrames = 0
            let start = trial.pose.yaw
            var previous = start
            let seconds = entering ? 1.025 : 0.95
            while old.moving && oldFrames < 2400 { old.advance(0.001); oldFrames += 1 }
            while trial.moving && frames < 2400 {
                trial.advance(0.001); frames += 1
                XCTAssertEqual(trial.pose.eye.y, c.pose.eye.y)
                XCTAssertEqual(trial.pose.verticalFOV, c.pose.verticalFOV)
                let yaw = trial.pose.yaw
                XCTAssertLessThan(abs(yaw - previous), 0.00211)
                previous = yaw
                if frames == Int(seconds * 500) {
                    XCTAssertEqual(abs(yaw - start) / (.pi / 3), entering ? 0.54 : 0.47, accuracy: 0.003)
                }
            }
            print("60-degree look", entering, "milliseconds", oldFrames, frames)
            XCTAssertEqual(Double(frames) / 1000, seconds, accuracy: 0.002)
            XCTAssertEqual(trial.pose, old.pose)
        }
        XCTAssertEqual(trial.pose, c.pose)
    }

    func testLookReversalVelocityAndCancellation() throws {
        for first in [true, false] {
            var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
            if first { XCTAssertTrue(c.select(.firstPerson, animated: false)) }
            for target in [SIMD3<Float>(0.4, 0.828575, 0.05), .init(-1.18, 0.828575, 0.54)] {
                let pocket = SIMD3<Float>(0, 0.8, -0.676)
                var v = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket,
                                                                    animated: true, natural: true))
                v.advance(0.42)
                let before = v.pose.eye
                v.advance(0.001)
                let current = v.pose
                v.setHeld(false, animated: true)
                XCTAssertEqual(current, v.pose)
                v.advance(0.001)
                XCTAssertLessThan(simd_distance(v.pose.eye - current.eye, current.eye - before), 0.00006)
                for i in 0..<12 {
                    v.advance(0.021)
                    let prior = v.pose
                    v.setHeld(i.isMultiple(of: 2), animated: true)
                    XCTAssertEqual(prior, v.pose)
                }
                v.advance(3)
                XCTAssertTrue(v.finished)
                XCTAssertEqual(v.pose, c.pose)
                v.setHeld(true, animated: true)
                v.advance(0.14)
                v.setHeld(false, animated: false)
                XCTAssertEqual(v.pose, c.pose)
                XCTAssertTrue(v.finished)
            }
        }
    }
}
