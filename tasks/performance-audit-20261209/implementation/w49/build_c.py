from pathlib import Path
import sys,os,json,subprocess,shutil,hashlib,plistlib
sys.path.insert(0,'scripts')
import mac_mini_queue as q
from burst import burst,diff
base=Path(__file__).resolve().parent
root=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
run=Path((root/'run.txt').read_text().strip())
r=json.loads((run/'run.json').read_text())
assert r['task']=='daily-w49-wake' and r['state']=='complete' and r['hold']
ev=run/'evidence'
work=run/'work'
src=work/'source'
dd=work/'DerivedData'
out=root/'short'
out.mkdir()
(out/'run.txt').write_text(str(run)+'\n')
before=json.loads((ev/'before.json').read_bytes())
assert q.working_files(src,q.ROOTS)=={**before,**json.loads((root/'delta.json').read_text())}
view='CuePhys/Core/Scene/AngleSceneView.swift'
v=(root.parent/'performance-daily-wave48-20261213/final-inputs'/view).read_text()
p=burst(v)
t=burst(v,True)
(out/'candidate.patch').write_text(diff(v,p,view))
(out/'measurement.patch').write_text(diff(p,t,view))
(src/view).write_text(t)
exec((ev/'build.inc').read_text(),globals())
