"""Only the missing native idle control, using the same held sources and board."""
from pathlib import Path
import sys,subprocess,json
sys.path.insert(0,'scripts')
import mac_mini_queue as q
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
ev=Path((home/'run.txt').read_text().strip())/'evidence'
r=json.loads((ev.parent/'run.json').read_text())
assert r['task']=='daily-w47-native' and r['state']=='complete' and r['hold']
uid=sys.argv[2]
out=home/'idleNative'
out.mkdir()
work=ev.parent/'work'
dd=work/'DerivedData'
src=work/'source'
before=json.loads((ev/'before.json').read_bytes())
view='CuePhys/Core/Scene/AngleSceneView.swift'
native={**before,**json.loads((home/'visual/delta.json').read_text())}
def patch(rel,needle,new,n=1):
    path=src/rel
    text=path.read_text()
    assert text.count(needle)==n
    path.write_text(text.replace(needle,new))
for f in ['CuePhys/Core/Scene/AngleTrainingScene.swift','CuePhys/Core/Geometry/AimCloseupCoords.swift',view,'CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift']:
    (src/f).write_bytes(Path(f).read_bytes())
patch('CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift','    private func requestLiveTrajectoryPreview(preservingObservation: Bool) {','    private func requestLiveTrajectoryPreview(preservingObservation: Bool) {\n        DailyReplay47.shared.intents += 1')
patch(view,'        context.coordinator.scnView = scnView','        context.coordinator.scnView = scnView\n        DailyReplay47.shared.bridge = context.coordinator')
patch(view,'    func updateUIView(_ uiView: SCNView, context: Context) {','    func updateUIView(_ uiView: SCNView, context: Context) {\n        DailyReplay47.shared.draws += 1')
driver=(ev/'Replay.swift').read_text().replace('INPUT47',str(json.loads((ev/'input.json').read_text())))
with (src/view).open('a') as f:f.write('\n'+driver)
patch(view,driver[driver.index('            final["before"]='):driver.index('        } catch {save(')],(base/'Visual.swift.in').read_text())
actual=q.working_files(src,q.ROOTS)
assert all(f.startswith('CuePhysUITests/') or actual[f]==native[f] for f in actual)
text=(src/view).read_text()
prior=text[text.index('            final["before"]='):text.index('            results["foreground"]=UIApplication.shared.applicationState == .active')]
# The matching state is the initial along-cue first person pose. No drag replay or wheel tests.
patch(view,prior,(base/'Idle.swift.in').read_text())
script=(base/'incremental.py').read_text()
exec(script[script.index('aft=q.working_files'):],globals())
