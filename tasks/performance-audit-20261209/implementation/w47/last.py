"""Only the combined renderer still needs a fixed presentation and the idle refresh check."""
import sys,os,subprocess,json,hashlib
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
ev=Path((home/'run.txt').read_text().strip())/'evidence'
r=json.loads((ev.parent/'run.json').read_text())
assert r['task']=='daily-w47-native' and r['state']=='complete' and r['hold']
work=ev.parent/'work'
dd=work/'DerivedData'
src=work/'source'
out=home/'display'
out.mkdir()
before=json.loads((ev/'before.json').read_bytes())
current=json.loads((home/'production-inputs.json').read_bytes())
assert (home/'production.json').exists() and q.working_files(src,q.ROOTS)==current
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
view='CuePhys/Core/Scene/AngleSceneView.swift'
close='CuePhys/Core/Geometry/AimCloseupCoords.swift'
proj='CuePhys.xcodeproj/project.pbxproj'
plist='CuePhys/Resources/Info.plist'
bid='com.youbilliards.w47checks'
# This reverse patch is confined to the lifecycle copy in work/source.
assert src==ev.parent/'work/source' and src.resolve()!=Path.cwd()
subprocess.run(['/usr/bin/patch','-p1','-f','-R','-i',str(home/'native/candidate.patch')],cwd=src,check=True)
def verify(delta):
    files=q.working_files(src,q.ROOTS)
    wanted={**before,**delta}
    diff=[k for k in set(wanted)|set(files) if files.get(k)!=wanted.get(k)]
    assert all(k.startswith('CuePhysUITests/')for k in diff),diff
verify({})
def patch(rel,needle,new,n=1):
    path=src/rel
    t=path.read_text()
    assert t.count(needle)==n,(rel,needle,t.count(needle))
    path.write_text(t.replace(needle,new))
o=Path(sys.argv[3])
b=Path(sys.argv[4])
for ev0,f in [(o,'probe.py'),(o,'LampMotion.swift'),(b,'preview.py')]:
    assert q.digest(ev0/f)==json.loads((ev0.parent/'run.json').read_bytes())['evidence_sha256'][f]
def take(f): return (o/f).read_text()
original=(ev/'build.py').read_text()
exec(original[original.index("patch(proj,"):original.index("scene='CuePhys/Core/Scene")],globals())
from patch import prepare
prepare(src,o,patch,base,out)
verify(json.loads((home/'native/delta.json').read_text()))
driver=(ev/'Replay.swift').read_text().replace('INPUT47',str(json.loads((ev/'input.json').read_text())))
patch(view,driver[driver.index('            final["before"]='):driver.index('        } catch {save(')],(base/'Visual.swift.in').read_text())
verify(json.loads((home/'visual/delta.json').read_text()))
patch(view,'            results["foreground"]=UIApplication.shared.applicationState == .active',(base/'Idle.swift.in').read_text()+'            results["foreground"]=UIApplication.shared.applicationState == .active')
code=take('probe.py')
exec(code[code.index('for path in (scene,close):'):code.index('# Patch only the copy in the managed workspace.')],globals())
preview=(b/'preview.py').read_text()
exec(preview[preview.index("s=take('LampMotion.swift')"):preview.index("key='            applyPagePreferences()")],globals())
script=(base/'incremental.py').read_text()
exec(script[script.index('aft=q.working_files'):],globals())
