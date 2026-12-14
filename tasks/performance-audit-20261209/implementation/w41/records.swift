    @MainActor private weak var touch41:UITouch?
    @MainActor private weak var model41:PositionPlayViewModel?
    @MainActor private var counter41=0
    @MainActor private var panIndex41=0
    @MainActor func down41(_ touch:UITouch) {
        touch41=touch
        log(["k":"down41","t":CACurrentMediaTime(),"stamp":touch.timestamp])
    }
    @MainActor func pan41(_ g:UIPanGestureRecognizer) {
        let now=CACurrentMediaTime()
        panIndex41+=1
        log(["k":"pan41","t":now,"pan":panIndex41,"state":g.state.rawValue,
             "stamp":touch41?.timestamp ?? -1,"touches":g.numberOfTouches])
    }
    @MainActor func aim41(_ vm:PositionPlayViewModel,_ delta:Float) {
        let now=CACurrentMediaTime()
        guard vm === model41, let aim=vm.currentPlayerAim,let v=view else {
            log(["k":"failed","t":now,"why":"invalid input host"])
            return
        }
        log(["k":"input","t":now,"pan":panIndex41,"i":counter41,"delta":delta,
             "fps":v.preferredFramesPerSecond,"playing":v.isPlaying,"enabled":vm.canNudgeP01TableAim,
             "pose":bits32(vm.scene.cameraNode.simdTransform),"aim":[aim.x.bitPattern,aim.y.bitPattern,aim.z.bitPattern]])
        counter41+=1
    }
    @MainActor func return41(_ g:UIPanGestureRecognizer) {
        let now=CACurrentMediaTime()
        log(["k":"return41","pan":panIndex41,"t":now,"state":g.state.rawValue])
        guard [.ended,.failed,.cancelled].contains(g.state),let vm=model41 else {return}
        log(["k":"release","t":now,"n":0])
        if let obs=loop36 {CFRunLoopRemoveObserver(CFRunLoopGetMain(),obs,.commonModes);loop36=nil}
        DispatchQueue.main.asyncAfter(deadline:.now()+1.15) {
            self.state(vm,"after",0)
            self.finish("complete")
        }
    }
