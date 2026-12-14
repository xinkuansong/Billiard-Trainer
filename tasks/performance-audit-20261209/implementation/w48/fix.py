"""Correct the diagnostic reference type in the held test copy, never the project sources."""
import sys,os,subprocess,json,hashlib,shutil,plistlib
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
out=home
before=json.loads((ev/'before.json').read_bytes())
view='CuePhys/Core/Scene/AngleSceneView.swift'
assert q.working_files(src,q.ROOTS)=={**before,**json.loads((home/'delta.json').read_bytes())}
for n in ['delta.json','build.log']:(home/n).rename(home/('diagnostic-'+n))
v=(src/view).read_text()
assert v.count('let native48=Host38(')==1
v=v.replace('let native48=Host38(','let native48=SCNView(').replace('.backFaceCulling:false]) ?? []','.backFaceCulling:false])')
needle='            results["hits"]=hits48\n'
assert v.count(needle)==1
(src/view).write_text(v.replace(needle,needle+(base/'Defaults.swift.in').read_text()))
script=(ev/'incremental.py').read_text()
exec(script[script.index('aft=q.working_files'):].replace('com.youbilliards.w47checks','com.youbilliards.w48checks'),globals())
