"""Isolate the W48 repro from installed builds. Use W47's capture and W46's E1/F1 unchanged."""
from pathlib import Path
import os,sys,shutil,json,hashlib,subprocess,plistlib,difflib
sys.path.insert(0,'scripts')
import mac_mini_queue as q
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
original=Path(sys.argv[3]).resolve()
b=Path(sys.argv[4]).resolve()
prev=base.parent/'w47'
bid='com.youbilliards.w48checks'
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert not (home/'run.txt').exists()
(home/'run.txt').write_text(str(ev.parent)+'\n')
for f in list(base.glob('*.in'))+[Path(__file__),prev/'patch.py',prev/'Replay.swift',prev/'Visual.swift.in',prev/'Idle.swift.in',prev/'incremental.py',b/'preview.py']:
    shutil.copy2(f,ev/f.name)
assert q.digest(b/'preview.py')==json.loads((b.parent/'run.json').read_bytes())['evidence_sha256']['preview.py']
w46=(b/'preview.py').read_text()
exec(w46[w46.index('known=json.loads'):w46.index('ns={}')].replace('球迹 W46 体验','球迹 W48 核对').replace('w46preview','w48checks'),globals())
prior=json.loads((home.parent/'performance-daily-wave47-20261213/production-inputs.json').read_text())
drift=[k for k in set(prior)|set(before) if before.get(k)!=prior.get(k) and k.startswith(('CuePhys/','CuePhys.xcodeproj/'))]
# Parallel camera work can be compared only after checking the actual pose and settled state.
assert set(drift)<= {'CuePhys/Core/Scene/P01CameraMotion.swift'},drift
(ev/'source-diff.json').write_text(json.dumps({k:[prior[k],before[k]] for k in drift}))
for k in drift:shutil.copy2(src/k,ev/Path(k).name)
wheel='CuePhys/Core/Components/BTAimWheel.swift'
hud='CuePhys/Core/Components/BTAimCloseupHUD.swift'
probe47=(prev/'patch.py').read_text()
portion=probe47[probe47.index('    # Keep the control'):probe47.index('    motion=original')]
exec('if True:\n'+portion,globals())
driver=(prev/'Replay.swift').read_text().replace('INPUT47','[]')
v=(prev/'Visual.swift.in').read_text()
key='            results["foreground"]=UIApplication.shared.applicationState == .active'
v=v.replace(key,(prev/'Idle.swift.in').read_text()+(base/'Check.swift.in').read_text()+key)
driver=driver[:driver.index('            final["before"]=')]+v+driver[driver.index('        } catch {save('):]
with (src/view).open('a') as f:f.write('\n'+driver)
exec(w46[w46.index("code=take('probe.py')"):w46.index("key='            applyPagePreferences()")],globals())
orig=(src/view).read_text()
patch(view,'class Host38:UIView, Projection38 {',(base/'IdleSignal.swift.in').read_text()+'\nclass Host38:UIView, Projection38 {\n'+(base/'Host.swift.in').read_text())
for prop in ('scene','pointOfView'):
    stub='set {core.renderer.'+prop+'=newValue}'
    patch(view,stub,'set {\n            let changed = core.renderer.'+prop+' !== newValue\n            core.renderer.'+prop+'=newValue\n            if changed { bindIdle48() }\n        }')
patch(view,'            if isPlaying { sinceWake=0 }','            if isPlaying { sinceWake=0 }\n            bindIdle48()')
patch(view,'        if let window {contentScaleFactor=window.screen.scale}','        if let window {contentScaleFactor=window.screen.scale}\n        bindIdle48()')
(ev/'idle.patch').write_text(''.join(difflib.unified_diff(orig.splitlines(True),(src/view).read_text().splitlines(True),'a/'+view,'b/'+view)))
dd=work/'DerivedData'
out=home
script=(prev/'incremental.py').read_text()
exec(script[script.index('aft=q.working_files'):].replace('com.youbilliards.w47checks',bid),globals())
