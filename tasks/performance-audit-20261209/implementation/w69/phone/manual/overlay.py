last=root/'output/local-test-runs/15def2abdd8c42d79e70bcacd78ae8b5/evidence'
for k in ['phone.patch','probe.patch','landscape.patch','target.json']:
    assert q.digest(last/k)==read(last.parent/'run.json')['evidence_sha256'][k]
for k in ['phone.patch','probe.patch']:
    assert q.digest(ev/k)==q.digest(last/k)
shutil.copyfile(last/'landscape.patch',ev/'landscape.patch')
subprocess.run(['patch','-s','-p1','-f','-F','0','-i',str(ev/'landscape.patch')],cwd=src,check=True)
expected=read(last/'target.json')['target']
assert all(q.digest(src/k)==v for k,v in expected.items())
edits={}
t=(src/scene).read_text()
t=one(t,'        Frames66.shared.track(output,start)','        HandsFrames.shared.track(output, layer:self, began:start)\n        Frames66.shared.track(output,start)')
t=one(t,'    func mark(_ name:String) {','    func mark(_ name:String) {\n        HandsFrames.shared.mark(name)\n        HandsJournal.shared.sample(name)')
t=one(t,'            save(identity ? "manualR21":"manualStock")',(ev/'verify.swift.in').read_text().rstrip())
put(scene,t+'\n'+(ev/'Hands.swift.in').read_text())
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
t=(src/vm).read_text()
for kind,flag in [('table','isAimTableDragging'),('wheel','isAimWheelDragging')]:
    x=f'        {flag} = active'
    t=one(t,x,f'        if {flag} != active {{HandsFrames.shared.mark(active ? "{kind}+" : "{kind}-")}}\n'+x)
    x=f'\n        {flag} = false\n'
    t=one(t,x,f'\n        if {flag} {{HandsFrames.shared.mark("{kind}-")}}'+x)
for state,mark in [('true','+'),('false','-')]:
    x=f'\n        isPowerDragging = {state}\n'
    t=one(t,x,f'\n        if isPowerDragging != {state} {{HandsFrames.shared.mark("power{mark}")}}'+x)
for name,mark in [('begin','+'),('end','-')]:
    x=f'    func {name}CameraObservation() {{'
    t=one(t,x,x+f'\n        HandsFrames.shared.mark("observe{mark}")')
x='    private func nudgeFreeAim(byDegrees delta: Float, tableAimCamera: CameraRig?) {\n        guard !isPlaying, delta.isFinite, delta != 0 else { return }'
put(vm,one(t,x,x+'\n        HandsFrames.shared.mark("aim")'))
cam='CuePhys/Core/Scene/CameraRig.swift'
t=(src/cam).read_text()
x='            let pending = p01Camera?.hasPendingMotion == true'
t=one(t,x,x+'\n            HandsFrames.shared.turn(pending)')
x='            if pending && p01Camera?.hasPendingMotion != true { onPlayerTransitionEnded?() }'
put(cam,one(t,x,x.replace('onPlayerTransitionEnded?()', 'HandsFrames.shared.turn(false); onPlayerTransitionEnded?()')))
(ev/'hands.patch').write_text(''.join(''.join(v)for v in edits.values()))
