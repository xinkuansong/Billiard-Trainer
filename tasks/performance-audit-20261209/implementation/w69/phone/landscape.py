"""Managed incremental build in this task's held phone-only build cache. No input from production."""
from pathlib import Path
import sys,os,subprocess,plistlib,hashlib,json,shutil,difflib
if not __debug__:raise RuntimeError()
sys.path.insert(0,'scripts')
import mac_mini_queue as q
read=lambda p:json.loads(p.read_bytes())
def save(p,x):p.write_text(json.dumps(x,indent=1)+'\n')
out=Path('output/performance-w69-phone-20261214')
base=Path((out/'run.txt').read_text().strip())
assert base.name=='4d1d40a86764491cab4cecf64f8e8b20'
orig=base/'evidence'
w=base/'work'
src=w/'source'
r=read(base/'run.json')
assert r['hold'] and r['state']=='complete'
assert all(q.digest(orig/k)==v for k,v in r['evidence_sha256'].items())
assert read(out/'device/A1/state.json')['status']=='invalid start' and not (out/'device/A1/block.json').exists()
manual=read(out/'device/manual/state.json')
assert manual['size']==[2622,1206] and manual['bounds']==[874,402]
uid=read(out/'preflight.json')['device']
bid=read(orig/'app.json')['id']
assert bid=='com.youbilliards.w69native'
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
assert not (out/'landscape/run.txt').exists()
(out/'landscape/run.txt').write_text(str(ev.parent)+'\n')
for k in ['args.json','identity.json','probe.patch','phone.patch','frozen.json','delta.json','target.json','command.json','base55.py']:
    shutil.copyfile(orig/k,ev/k)
shutil.copyfile(__file__,ev/'landscape.py')
scene='CuePhys/Core/Scene/AngleSceneView.swift'
expected=read(orig/'before.json')|read(orig/'delta.json')
assert q.working_files(src,q.ROOTS)==expected
p=src/scene
t=p.read_text()
old='v.bounds.height > v.bounds.width'
new='v.bounds.size == CGSize(width:874,height:402), layer.drawableSize == CGSize(width:2622,height:1206)'
assert t.count(old)==1
u=t.replace(old,new)
k='        guard liveKeys64().count==16, daily.phase == .playing, (Phone69.manual || permitted65())'
assert k in u
u=u.replace(k,'''        meta["entryState"]=conditions()
        meta["entryActive"]=UIApplication.shared.applicationState == .active
        meta["entryAttached"]=v.window != nil && model.scene.closeupViewport === v
        meta["entryCount"]=liveKeys64().count
        meta["entryPlaying"]=daily.phase == .playing
        if !Phone69.manual && UIApplication.shared.applicationState != .active {
            save("awaitingForeground")
            for _ in 0..<100 {
                if UIApplication.shared.applicationState == .active {break}
                await pause(200)
            }
        }
        meta["guardState"]=conditions()
        meta["guardActive"]=UIApplication.shared.applicationState == .active
'''+k)
assert u.count('model.play()')==t.count('model.play()')
(ev/'landscape.patch').write_text(''.join(difflib.unified_diff(t.splitlines(True),u.splitlines(True),'a/'+scene,'b/'+scene)))
p.write_text(u)
for name in ['delta.json','target.json']:
    j=read(ev/name)
    if name=='delta.json':j[scene]['sha256']=q.digest(p)
    else:j['target'][scene]=q.digest(p)
    save(ev/name,j)
cmd=read(ev/'command.json')
assert cmd[-1].endswith(uid) and cmd[:3]==['make','-f',str(Path.cwd()/'scripts/Makefile')]
assert shutil.disk_usage(out).free>7.5*1024**3
with (ev/'build.log').open('w')as log:
    subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
assert 'CueLanguageUITests.swift' not in (ev/'build.log').read_text()
assert q.working_files(src,q.ROOTS)==read(orig/'before.json')|read(ev/'delta.json')
local=(ev/'base55.py').read_text()
exec(local[local.index('def verify('):local.index('def run(which):')])
verify(w/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
