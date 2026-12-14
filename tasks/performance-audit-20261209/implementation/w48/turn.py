"""Use the held copy only. Leave device artifacts from the prior launch immutable."""
import sys,os,subprocess,json,hashlib,shutil,plistlib,difflib
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
ev=Path((home/'run.txt').read_text().strip())/'evidence'
r=json.loads((ev.parent/'run.json').read_text())
assert r['task']=='daily-w48-refresh' and r['state']=='failed' and r['hold']
work=ev.parent/'work'
dd=work/'DerivedData'
src=work/'source'
out=home/'turn'
out.mkdir()
before=json.loads((ev/'before.json').read_bytes())
view='CuePhys/Core/Scene/AngleSceneView.swift'
assert q.working_files(src,q.ROOTS)=={**before,**json.loads((home/'verify/delta.json').read_bytes())}
v=(src/view).read_text()
start=v.index('            final["before"]=')
end=v.index('            results["foreground"]=UIApplication.shared.applicationState == .active',start)
short=(ev/'Idle.swift.in').read_text()
for k in ("idle","changed","awake"):
    short=short.replace('capture(model,"'+k+'")','capture(model,"turn'+k+'")')
short+='            results["opacity"]=[view.isOpaque,view.metal.isOpaque,view.backgroundColor?.cgColor.alpha==1]\n'
short+='            results["adjustments"]=view.opaqueAdjustments48\n'
t=v[:start]+short+v[end:]
assert t[t.index('// SceneKit may post'):]==v[v.index('// SceneKit may post'):]
(src/view).write_text(t)
(out/'turn.patch').write_text(''.join(difflib.unified_diff(v.splitlines(True),t.splitlines(True),'a/'+view,'b/'+view)))
script=(ev/'incremental.py').read_text()
exec(script[script.index('aft=q.working_files'):].replace('com.youbilliards.w47checks','com.youbilliards.w48checks'),globals())
