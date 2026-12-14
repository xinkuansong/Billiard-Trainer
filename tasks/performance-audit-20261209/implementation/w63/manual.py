"""No automated gameplay or camera requests. Only the initial 3D deep-link and passive counters."""
shutil.copy2(h/'manual.py',ev/'manual.py')
vm=src/'CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
vv=src/'CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
def after(p,key,line):
    contents=p.read_text()
    assert contents.count(key)==1
    p.write_text(contents.replace(key,key+'\n'+line))
after(vv,'Follow51.shared.started = true','                Follow51.shared.daily63 = dailyController')
after(vm,'private func launchBalls(solved: SolvedShot, recorder: TrajectoryRecorder) {','        Follow51.shared.mark63("contact")')
after(vm,'private func finishStrike() {','        Follow51.shared.mark63("stop")')
after(vm,'        onShotWillStart?()\n        let generation = UUID()','        Follow51.shared.mark63("strike")')
after(vm,'turnPace: P01CameraMotion.TurnPace? = nil) -> Bool {','        Follow51.shared.mark63(view == .thirdPerson ? "toThird":"toFirst")')
t=t.replace('ProcessInfo.processInfo.arguments.contains("-daily.directRenderingTrial")','true')
t=t.replace('    weak var bridge:AngleSceneView.Coordinator?', '''    weak var daily63: DailyClearanceController?
    private var marks63=[[String:Any]]()
    func mark63(_ name:String) {
        if logging63 {marks63.append(["action":name,"t":CACurrentMediaTime()])}
    }
    private var logging63=false
    weak var bridge:AngleSceneView.Coordinator?''')
t=t.replace('        guard armed,model === liveModel else {return}','        if logging63 {mark63("aim")}\n        guard armed,model === liveModel else {return}')
i=t.index('        UIDevice.current.isBatteryMonitoringEnabled=true',t.index('    func run(_ model:PositionPlayViewModel'))
j=t.index('    private weak var liveModel:',i)
t=t[:i]+'''        guard ProcessInfo.processInfo.arguments.contains("-manual63") else {return}
        UIDevice.current.isBatteryMonitoringEnabled=true
        save("entered")
        await pause(3500)
        if model.cameraMode != .perspective3D {toggle()}
        await pause(1950)
        if model.aimMode != .free {model.setPreferredAimMode(.free)}
        await settle(model)
        guard let v=model.scene.closeupViewport, let direct=v.activeDirectTable else {save("no direct");return}
        meta["direct"]=true
        meta["rate"]=UserPreferences.shared.renderFrameRate.rawValue
        meta["msaa"]=v.antialiasingMode == .multisampling4X
        meta["size"]=[direct.metal.drawableSize.width,direct.metal.drawableSize.height]
        meta["closeup"]=model.scene.tablePreferences?.enabled(.closeup) == true
        let folder=FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent("W63")
        do {try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)}
        catch {save("storage");return}
        logging63=true
        frames.tag(1)
        for i in 0...600 {
            var item=conditions()
            item["wall"]=Date().timeIntervalSince1970
            item["t"]=CACurrentMediaTime()
            item["first"]=model.scene.cameraRig?.playerView == .firstPerson
            item["playing"]=model.isPlaying
            item["drag"]=model.isAimTableDragging
            item["count"]=daily63?.shotCount ?? -1
            item["active"]=UIApplication.shared.applicationState == .active
            item["attached"]=v.activeDirectTable === direct && v.window != nil
            samples.append(item)
            let stop=i==600 || v.window == nil || UIApplication.shared.applicationState != .active || ProcessInfo.processInfo.thermalState.rawValue>=2
            if i%5==0 || stop {
                storage63.write(folder,i,frames.drain(),marks63)
                marks63=[]
                meta["records"]=storage63.count()
                save(stop ? "ended":"manual")
            }
            if stop {break}
            await pause(1000)
        }
        frames.tag(0)
        logging63=false
    }
''' +t[j:]
probe=probe[probe.index('\n    }\n}\n\n// Serialize'):]
