"""Inject observation and a deterministic callback driver only into the test copy."""
import json,struct
from candidate import candidate,diff
def prepare(src,original,patch,base,ev):
    page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
    vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
    view='CuePhys/Core/Scene/AngleSceneView.swift'
    wheel='CuePhys/Core/Components/BTAimWheel.swift'
    hud='CuePhys/Core/Components/BTAimCloseupHUD.swift'
    assert diff(src)==(base/'candidate.patch').read_text()
    p,v=candidate((src/page).read_text(),(src/vm).read_text())
    (src/page).write_text(p)
    (src/vm).write_text(v)
    # Keep the control on the original publisher with exactly the same ownership and inputs.
    patch(page,'guard daily else {','guard daily && !DailyReplay47.shared.control else {')
    patch(page,'if self.model.consumeDailyAimUpdate() { return }',
          'if self.model.consumeDailyAimUpdate() { DailyReplay47.shared.local += 1; return }')
    patch(page,'    var body: some View {\n        Group {\n            if isMultiBall {','''    var body: some View {
        let _ = DailyReplay47.shared.pages += 1
        Group {
            if isMultiBall {''')
    key='            applyPagePreferences()\n            if isShotSimulation'
    patch(page,key,'''            if isDailyClearance && !DailyReplay47.shared.started {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                    if !is3D { toggleDailyCamera() }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        if vm.aimMode != .free { vm.setPreferredAimMode(.free) }
                        _ = vm.requestPlayerView(.firstPerson)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                            Task { @MainActor in
                                let a = pageUpdates.objectWillChange.sink { DailyReplay47.shared.forwards += 1 }
                                let b = vm.objectWillChange.sink { DailyReplay47.shared.published += 1 }
                                await DailyReplay47.shared.replay(vm) { enabled in
                                    setPagePreference(.closeup, enabled ? 1 : 0)
                                }
                                a.cancel()
                                b.cancel()
                            }
                        }
                    }
                }
            }
'''+key)
    patch(vm,'    private func requestLiveTrajectoryPreview(preservingObservation: Bool) {','''    private func requestLiveTrajectoryPreview(preservingObservation: Bool) {
        DailyReplay47.shared.intents += 1''')
    patch(view,'        context.coordinator.scnView = scnView','''        context.coordinator.scnView = scnView
        DailyReplay47.shared.bridge = context.coordinator''')
    patch(view,'    func updateUIView(_ uiView: SCNView, context: Context) {','''    func updateUIView(_ uiView: SCNView, context: Context) {
        DailyReplay47.shared.draws += 1''')
    patch(wheel,'    var body: some View {\n        GeometryReader { geo in\n            let h = max(1, geo.size.height - (showsDirectionLabel ? 24 : 0))','''    var body: some View {
        let _ = DailyReplay47.shared.wheel = self
        GeometryReader { geo in
            let h = max(1, geo.size.height - (showsDirectionLabel ? 24 : 0))''')
    patch(hud,'        let _ = projectionObserver.revision','''        let _ = projectionObserver.revision
        let _ = DailyReplay47.shared.visible += (isVisible ? 1 : 0)''')
    motion=original/'isolated/evidence/T1/motion.json'
    import hashlib
    assert hashlib.sha256(motion.read_bytes()).hexdigest()=='6890a8f2df513154445659b131ad6753651fee698beec480b7f982ceb70fcc2f'
    inputs=sorted([e for e in json.loads(motion.read_bytes())['events'] if e['k']=='input'],key=lambda e:e['i'])
    assert [e['i'] for e in inputs]==list(range(78))
    bits=[struct.unpack('I',struct.pack('f',e['delta']))[0] for e in inputs]
    (ev/'input.json').write_text(json.dumps(bits))
    with (src/view).open('a') as f:
        f.write('\n'+(base/'Replay.swift').read_text().replace('INPUT47',str(bits)))
