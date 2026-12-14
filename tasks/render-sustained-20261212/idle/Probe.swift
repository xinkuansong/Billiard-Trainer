import UIKit
import SceneKit

final class Recorder: NSObject, SCNSceneRendererDelegate {
    struct Event: Codable {
        let key: String
        let t, value, stamp: Double
    }
    static let shared = Recorder()
    private let lock = NSLock()
    private var rows = [Event]()
    var box: SCNNode!
    func mark(_ key: String, _ value: Double = 0, _ stamp: Double = 0) {
        let row = Event(key: key, t: CACurrentMediaTime(), value: value, stamp: stamp)
        lock.lock()
        rows.append(row)
        lock.unlock()
    }
    func renderer(_ renderer: SCNSceneRenderer, willRenderScene scene: SCNScene, atTime time: TimeInterval) {
        mark("will", Double(box.presentation.position.x), time)
    }
    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
        mark("did", Double(box.presentation.position.x), time)
    }
    func save() throws {
        lock.lock()
        let snapshot = rows
        lock.unlock()
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try JSONEncoder().encode(snapshot).write(to: docs.appendingPathComponent("events.json"), options: .atomic)
    }
}

final class Stage: SCNView {
    override func setNeedsDisplay() {
        Recorder.shared.mark("display")
        super.setNeedsDisplay()
    }
    override func setNeedsDisplay(_ rect: CGRect) {
        Recorder.shared.mark("rect")
        super.setNeedsDisplay(rect)
    }
}

final class Root: UIViewController {
    private let log = Recorder.shared
    private let stage = Stage(frame: .zero)
    private let overlay = UIView()
    private let label = UILabel()
    private var trial = 0
    private var running = false
    private var x: Float = 0
    override func viewDidLoad() {
        super.viewDidLoad()
        let scene = SCNScene()
        let node = SCNNode(geometry: SCNBox(width: 1, height: 1, length: 1, chamferRadius: 0))
        node.geometry!.firstMaterial!.lightingModel = .constant
        node.geometry!.firstMaterial!.diffuse.contents = UIColor.systemGreen
        log.box = node
        scene.rootNode.addChildNode(node)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position.z = 5
        scene.rootNode.addChildNode(camera)
        stage.scene = scene
        stage.pointOfView = camera
        stage.delegate = log
        stage.allowsCameraControl = false
        stage.antialiasingMode = .multisampling4X
        stage.rendersContinuously = false
        stage.isPlaying = false
        stage.preferredFramesPerSecond = 30
        for v in [stage as UIView, overlay] {
            v.frame = view.bounds
            v.autoresizingMask = [.flexibleWidth,.flexibleHeight]
            view.addSubview(v)
            v.addGestureRecognizer(UIPanGestureRecognizer(target:self, action:#selector(drag(_:))))
        }
        overlay.isHidden = true
        label.frame = CGRect(x:80,y:60,width:500,height:44)
        label.text = "Boot"
        label.isAccessibilityElement = true
        label.accessibilityIdentifier = "phase"
        view.addSubview(label)
        DispatchQueue.main.asyncAfter(deadline:.now()+1.5) { self.automatic() }
    }
    func automatic() {
        start()
        DispatchQueue.main.asyncAfter(deadline:.now()+1.2) { self.releasePan() }
    }
    @objc func drag(_ pan: UIPanGestureRecognizer) {
        switch pan.state {
        case .began:
            precondition((pan.view === overlay) == (trial == 2))
            log.mark(pan.view === overlay ? "sibling" : "direct")
            start()
        case .ended: releasePan()
        case .failed, .cancelled: log.mark("cancel")
        default: break
        }
    }
    func start() {
        precondition(!running)
        running = true
        log.mark("begin",Double(trial))
        if trial != 4 {
            stage.preferredFramesPerSecond = 60
            stage.isPlaying = true
        }
        log.mark("settings",Double(stage.preferredFramesPerSecond),stage.isPlaying ? 1 : 0)
    }
    func edit() {
        x = x == 0 ? 0.5 : 0
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        log.box.position.x = x
        SCNTransaction.commit()
        log.mark("write",Double(x))
    }
    func releasePan() {
        precondition(running)
        let now = DispatchTime.now()
        log.mark("release",Double(trial))
        if trial >= 5 {
            DispatchQueue.main.asyncAfter(deadline:now+0.030) { self.edit() }
        }
        DispatchQueue.main.asyncAfter(deadline:now+0.055) {
            if self.stage.isPlaying { self.stage.isPlaying = false }
            if self.trial != 3 && self.stage.preferredFramesPerSecond != 30 {
                self.stage.preferredFramesPerSecond = 30
            }
            self.log.mark("idle", Double(self.stage.preferredFramesPerSecond), self.stage.isPlaying ? 1 : 0)
        }
        if trial >= 6 {
            DispatchQueue.main.asyncAfter(deadline:now+0.302) {
                self.edit()
                self.log.mark("request")
                self.stage.setNeedsDisplay()
            }
        }
        DispatchQueue.main.asyncAfter(deadline:now+1.05) {
            self.log.mark("end", Double(self.trial), self.stage.rendersContinuously ? 1 : 0)
            self.trial += 1
            self.running = false
            do { try self.log.save() } catch { fatalError(String(describing:error)) }
            self.overlay.isHidden = self.trial != 2
            if self.trial == 4 { self.stage.preferredFramesPerSecond = 30 }
            self.label.text = "Phase \(self.trial)"
            if self.trial == 7 {
                DispatchQueue.main.asyncAfter(deadline:.now()+1.0) { self.automatic() }
            }
        }
    }
}

@main
final class Delegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey:Any]?) -> Bool {
        let w = UIWindow(frame:UIScreen.main.bounds)
        window = w
        w.rootViewController = Root()
        w.makeKeyAndVisible()
        return true
    }
}
