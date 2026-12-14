"""W64: retain the W62 scene, but signal cue edits from the actual mutations, without KVO on its animated transform."""
shutil.copy2(h/'rack.py',ev/'rack.py')
cue='CuePhys/Core/Scene/CueStick.swift'
f=src/cue
def once(body,key,value):
    assert body.count(key)==1,(key,body.count(key))
    return body.replace(key,value)
u=once(f.read_text(),'    let rootNode: SCNNode','''    let rootNode: SCNNode
    private let cueIdleLock=NSLock()
    private weak var cueIdleTarget:TableIdleSignal?
    func bindCueIdle(_ signal:TableIdleSignal?) {
        cueIdleLock.withLock {cueIdleTarget=signal}
    }
    private func cueChanged() {
        let signal=cueIdleLock.withLock {cueIdleTarget}
        signal?.send()
    }''')
for key in ('    func applyStyle(_ selected: CueStyle) -> Bool {','    func setFadeOpacity(_ opacity: CGFloat) {'):
    u=once(u,key,key+'\n        defer { cueChanged() }')
u=once(u,'        addressTipInset = max(0, min(tipInset, Constants.tipOffset - 0.0005))','        defer { cueChanged() }\n        addressTipInset = max(0, min(tipInset, Constants.tipOffset - 0.0005))')
f.write_text(u)
t=once(t,'        if let cue = table.cueStick?.rootNode { nodes.append(cue) }','''        table.cueStick?.bindCueIdle(signal)
        nodes.removeAll { $0 === table.cueStick?.rootNode || $0.name == "cueStick" }''')
a='        if let token { core.issue(metal, token: token, wake: firstAim ? token.revision : nil) }'
b='        if isPlaying, sinceWake == 1 { retireIdleObservers() }'
t=once(t,a+'\n'+b,b+'\n'+a)
t=once(t,'        if model.aimMode != .free {model.setPreferredAimMode(.free)}','        if !model.isBreakMode && model.aimMode != .free {model.setPreferredAimMode(.free)}')
t=once(t,'        logging63=true','''        func liveKeys64() -> [String] {
            model.scene.allBallNodes.filter { !$0.value.isHidden && $0.value.parent != nil }.map { $0.key }.sorted()
        }
        meta["startRack"]=liveKeys64()
        meta["breakMode"]=model.isBreakMode
        if ProcessInfo.processInfo.arguments.contains("-verify64") {
            guard let runner=model.breakRunner, runner.phase == .racked, liveKeys64().count == 16 else {save("setup-failed");return}
            save("rack-check")
            frames.tag(1)
            runner.breakNow()
            for _ in 0..<165 {
                await pause(100)
                if !model.isBreakMode && !model.isPlaying {break}
                if ProcessInfo.processInfo.thermalState.rawValue>=2 {break}
            }
            await pause(600)
            meta["afterBreak"]=liveKeys64()
            meta["afterPhase"]=String(describing:daily63?.phase)
            meta["runner"]=String(describing:runner.phase)
            meta["postBreak"]=conditions()
            frames.tag(0)
            storage63.write(folder,1001,frames.drain(),[])
            while !storage63.empty() {await pause(50)}
            save("rack-result")
            return
        }
        logging63=true''')
t=once(t,'            item["playing"]=model.isPlaying','''            item["playing"]=model.isPlaying
            item["rack"]=model.isBreakMode
            item["phase"]=String(describing:daily63?.phase)
            item["keys"]=liveKeys64()''')
save(ev/'rack.json',dict(source=sha(root/cue),candidate=sha(f)))
