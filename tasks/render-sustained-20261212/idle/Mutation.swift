// Shares Recorder and Stage with the first experiment. No input gesture or game code.
final class Root: UIViewController {
    private let log = Recorder.shared
    private let stage = Stage(frame:.zero)
    private let label = UILabel()
    private var trial = 0
    private var twin: SCNNode!
    override func viewDidLoad() {
        super.viewDidLoad()
        let scene = SCNScene()
        let node = SCNNode(geometry:SCNBox(width:1,height:1,length:1,chamferRadius:0))
        node.geometry!.firstMaterial!.lightingModel = .constant
        node.geometry!.firstMaterial!.diffuse.contents = UIColor.systemGreen
        log.box = SCNNode()
        log.box.addChildNode(node)
        scene.rootNode.addChildNode(log.box)
        twin = node.clone()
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
        stage.frame = view.bounds
        stage.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        view.addSubview(stage)
        label.frame = CGRect(x:80,y:60,width:500,height:44)
        label.text = "Boot"
        label.isAccessibilityElement = true
        label.accessibilityIdentifier = "phase"
        view.addSubview(label)
        DispatchQueue.main.asyncAfter(deadline:.now()+1.5) { self.start() }
    }
    func start() {
        log.mark("begin",Double(trial))
        stage.preferredFramesPerSecond = 60
        stage.isPlaying = true
        log.mark("settings",Double(stage.preferredFramesPerSecond),stage.isPlaying ? 1 : 0)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.7) { self.releasePan() }
    }
    func edit() {
        let node = log.box!
        let next: Float = node.position.x == 0 ? 0.5 : 0
        log.mark("editBegin",Double(trial))
        if trial == 0 || trial == 8 {
            log.mark("request")
            stage.setNeedsDisplay()
        } else if trial == 3 {
            node.position.x = next
        } else {
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            if trial == 2 { SCNTransaction.animationDuration = 0 }
            log.mark("transaction",SCNTransaction.animationDuration,SCNTransaction.disableActions ? 1 : 0)
            switch trial {
            case 1:
                let old = node.position
                node.position = old
            case 2,9: node.position.x = next
            case 4:
                node.childNodes[0].removeFromParentNode()
                node.addChildNode(twin)
            case 5:
                twin.isHidden = true
                twin.isHidden = false
            case 6:
                let old = twin.opacity
                twin.opacity = old
            case 7: twin.opacity = 0.7
            default: preconditionFailure()
            }
            SCNTransaction.commit()
        }
        log.mark("editEnd",Double(node.position.x))
    }
    func releasePan() {
        let now = DispatchTime.now()
        log.mark("release",Double(trial))
        DispatchQueue.main.asyncAfter(deadline:now+(trial >= 8 ? 0.302 : 0.030)) { self.edit() }
        DispatchQueue.main.asyncAfter(deadline:now+0.055) {
            self.stage.isPlaying = false
            self.stage.preferredFramesPerSecond = 30
            self.log.mark("idle",Double(self.stage.preferredFramesPerSecond),self.stage.isPlaying ? 1 : 0)
        }
        DispatchQueue.main.asyncAfter(deadline:now+1.05) {
            self.log.mark("end",Double(self.trial),self.stage.rendersContinuously ? 1 : 0)
            self.trial += 1
            do { try self.log.save() } catch { fatalError(String(describing:error)) }
            if self.trial < 10 { self.start() }
            else { self.label.text = "Complete" }
        }
    }
}
