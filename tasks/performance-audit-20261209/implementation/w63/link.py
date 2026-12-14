"""The match uses the real daily controller. Mark contact and settlement in the isolated VM."""
shutil.copy2(h/'Match.swift.in',ev/'Match.swift.in')
shutil.copy2(h/'link.py',ev/'link.py')
probe=probe[:probe.index('        func note(')]+(ev/'Match.swift.in').read_text()+probe[probe.index('\n    }\n}\n\n// Serialize'):]
probe=probe.replace('        let original:[UInt32]=','        let _:[UInt32]=').replace('        let loop=','        let _=').replace('        let pilot=','        let _=')
t=t.replace('    weak var bridge:AngleSceneView.Coordinator?', '    weak var daily63:DailyClearanceController?\n    var ticks63=[String:Double]()\n    weak var bridge:AngleSceneView.Coordinator?')
vm=src/'CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
vv=src/'CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
def after(p,key,line):
    contents=p.read_text()
    assert contents.count(key)==1
    p.write_text(contents.replace(key,key+'\n'+line))
after(vv,'Follow51.shared.started = true','                Follow51.shared.daily63 = dailyController')
after(vm,'private func launchBalls(solved: SolvedShot, recorder: TrajectoryRecorder) {','        Follow51.shared.ticks63["contact"]=CACurrentMediaTime()')
after(vm,'private func finishStrike() {','        Follow51.shared.ticks63["stop"]=CACurrentMediaTime()')
save(ev/'match.json',{str(f.relative_to(src)):sha(f) for f in (vm,vv,ev/'Match.swift.in') if f.is_relative_to(src)})
