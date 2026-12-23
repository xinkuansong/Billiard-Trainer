import Foundation
import simd

typealias Camera = P01CameraMotion
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
var reference = [Camera.Pose]()
for key in ["O", "A", "B", "C"] {
    let file = dir.appendingPathComponent(key + ".json")
    let frames = try JSONDecoder().decode([Camera.Snapshot].self, from: Data(contentsOf: file))
    precondition(frames.count == 6 && frames[0].pose == frames[5].pose && frames[2].pose == frames[3].pose)
    var poses = [Camera.Pose]()
    for index in [1, 4] {
        let frame = frames[index]
        let motion = frame.motion!
        let recording = Camera.Recording(geometryID: "pace", initial: frame, layout: frame.layout!, inputs: [])
        var camera = Camera(recording: recording)!
        for step in 0...240 {
            camera.advance(to: motion.start + motion.duration * Double(step)/240)
            poses.append(camera.pose)
        }
    }
    if reference.isEmpty { reference = poses }
    var eye: Float = 0, rotation: Float = 0, fov: Float = 0
    for (a,b) in zip(reference,poses) {
        eye = max(eye, simd_distance(a.eye,b.eye))
        rotation = max(rotation, simd_distance(a.rotation,b.rotation))
        fov = max(fov, abs(a.verticalFOV-b.verticalFOV))
    }
    print(key, poses.count, "max differences (eye m, quaternion norm, FOV degrees)", eye, rotation, fov)
    precondition(eye < 0.00001 && rotation < 0.00001 && fov < 0.0001)
}
