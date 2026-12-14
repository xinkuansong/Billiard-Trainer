"""Assemble the isolated, non-instrumented W50 candidate, then add trial-only probes."""
import difflib
from pathlib import Path
base=Path(__file__).resolve().parent
view='CuePhys/Core/Scene/AngleSceneView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
def sub(s,key,new,n=1):
    assert s.count(key)==n,(key,s.count(key))
    return s.replace(key,new)
def diff(old,new,path):
    return ''.join(difflib.unified_diff(old.splitlines(True),new.splitlines(True),'a/'+path,'b/'+path))
def candidate(v,m,p):
    key='    @Binding var cameraMode: AngleTrainingScene.CameraMode'
    v=sub(v,key,key+'\n    var isDailyViewport = false')
    v=sub(v,'TableViewportFactory.make(scene: scene,','TableViewportFactory.make(daily: isDailyViewport,')
    key='            pocketDisplayOrientation: pocketOrientation,'
    p=sub(p,key,'            isDailyViewport: isDailyClearance,\n'+key)

    v=v[:v.index('@MainActor private enum TableViewportFactory')]+(base/'Surface.swift.in').read_text()+'\n'+v[v.index('// SceneKit may post changes'):]
    v=sub(v,'        context.coordinator.bindP01ViewSelection()', '''        (uiView as? DailyTableSurface)?.select(
            perspective: isDailyViewport && cameraMode == .perspective3D,
            color: backgroundColor)
        context.coordinator.bindP01ViewSelection()''')
    v=sub(v,'        coordinator.stopRenderLoop()', '''        coordinator.stopRenderLoop()
        uiView.activeDirectTable?.retireDraws()
        if coordinator.scene.closeupViewport === uiView { coordinator.scene.closeupViewport = nil }''')
    for child in ('overlay','imageView'):
        v=sub(v,'view.insertSubview('+child+', at: 0)','view.insertSubview('+child+', at: view is DailyTableSurface ? 1 : 0)')
    v=sub(v,'scnView as? DirectTableView','scnView?.activeDirectTable')
    m=sub(m,'scene.closeupViewport as? DirectTableView','scene.closeupViewport?.activeDirectTable')
    v=sub(v,'    private let core: TableDrawQueue','''    private let core: TableDrawQueue
    var onDrawFailure: (() -> Void)?
    private var token: TableDrawToken?
    func retireDraws() {
        token?.retire()
        token = nil
    }
    deinit { token?.retire() }''')
    v=sub(v,'            if changed { resetObserverOwner() }','            if changed { retireDraws(); resetObserverOwner() }',2)
    v=sub(v,'        if let window {contentScaleFactor=window.screen.scale}', '''        retireDraws()
        if let window {contentScaleFactor=window.screen.scale}''')
    v=sub(v,'        core.issue(metal)','''        if token == nil {
            token = TableDrawToken { [weak self] in self?.onDrawFailure?() }
        }
        if let token { core.issue(metal, token: token) }''')
    v=sub(v,'    func issue(_ layer: CAMetalLayer) {','    func issue(_ layer: CAMetalLayer, token: TableDrawToken) {')
    v=sub(v,'autoreleasepool { draw(layer) }','autoreleasepool { draw(layer, token: token) }')
    v=sub(v,'''    private func draw(_ layer: CAMetalLayer) {
        guard let d=layer.nextDrawable(),
              let (ms,depth)=attachments(d.texture),let cmd=commands.makeCommandBuffer() else { return }''','''    private func draw(_ layer: CAMetalLayer, token: TableDrawToken) {
        guard token.current else { return }
        guard let d = layer.nextDrawable() else { token.fail(); return }
        guard token.current else { return }
        guard let (ms, depth) = attachments(d.texture),
              let cmd = commands.makeCommandBuffer() else { token.fail(); return }
        guard token.current else { return }''')
    v=sub(v,'        cmd.present(d)\n        cmd.commit()', '''        guard token.current else { return }
        cmd.addCompletedHandler { command in
            if command.status == .error { token.fail() }
        }
        cmd.present(d)
        cmd.commit()''')
    return v,m,p

def trial(v,p):
    v=sub(v,'        context.coordinator.scnView = scnView','''        context.coordinator.scnView = scnView
        if scnView is DailyTableSurface { Daily50.shared.bridge = context.coordinator }''')
    v=sub(v,'    func issue(_ layer: CAMetalLayer, token: TableDrawToken) {','''    func issue(_ layer: CAMetalLayer, token: TableDrawToken) {
        let trace = Frames50.shared.issue()''')
    v=sub(v,'draw(layer, token: token)','draw(layer, token: token, trace: trace)')
    v=sub(v,'private func draw(_ layer: CAMetalLayer, token: TableDrawToken) {','''private func draw(_ layer: CAMetalLayer, token: TableDrawToken, trace: Int) {''')
    v=sub(v,'        guard let (ms, depth) = attachments(d.texture),','''        if Frames50.shared.failOnce() { token.fail(); return }
        guard let (ms, depth) = attachments(d.texture),''')
    v=sub(v,'        renderer.render(atTime:start,viewport:', '''        Frames50.shared.begin(trace, renderer)
        renderer.render(atTime:start,viewport:''')
    v=sub(v,'        cmd.present(d)','''        if trace > 0 {
            Frames50.shared.mark(trace,"submit")
            d.addPresentedHandler { output in Frames50.shared.mark(trace,"present",output.presentedTime) }
            cmd.addCompletedHandler { output in
                Frames50.shared.mark(trace,"gpuStart",output.gpuStartTime)
                Frames50.shared.mark(trace,"gpuEnd",output.gpuEndTime)
            }
        }
        cmd.present(d)''')
    for hook,phase in [('willRenderScene','will'),('didRenderScene','did')]:
        key='    func renderer(_ renderer: SCNSceneRenderer, '+hook+' scene: SCNScene, atTime time: TimeInterval) {'
        v=sub(v,key,key+'\n        Frames50.shared.capture(renderer,"'+phase+'")')
    prefix=(base.parent/'w47/Replay.swift').read_text().split('@MainActor final class DailyReplay47')[0]
    v+='\n'+prefix+(base/'Probe.swift.in').read_text()+'\n#endif\n'
    key='            applyPagePreferences()\n            if isShotSimulation'
    p=sub(p,key,'''            if isDailyClearance && !Daily50.shared.started {
                Daily50.shared.started = true
                Task { @MainActor in
                    await Daily50.shared.run(vm) { toggleDailyCamera() }
                }
            }
'''+key)
    return v,p
