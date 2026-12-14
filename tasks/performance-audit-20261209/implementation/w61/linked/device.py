"""Re-use W55's fixture transport. Only the actual renderer flag selects both changes."""
from pathlib import Path
import sys,json
sys.path.insert(0,'scripts')
import mac_mini_queue as q
h=Path(__file__).resolve().parent
original=h.parent.parent/'w55/device.py'
a,b=map(Path,sys.argv[1:3])
assert b.name=='linked' and b.parent.name=='performance-daily-wave61-20261214'
assert not (b/'run.txt').exists()
before=json.loads((Path((b.parent/'run.txt').read_text().strip())/'evidence/before.json').read_bytes())
old=json.loads((Path((a/'trace/run.txt').read_text().strip())/'evidence/before.json').read_bytes())
prev=Path((b/'missing-order/run.txt').read_text().strip())
now=json.loads((prev/'evidence/before.json').read_bytes())
assert json.loads((prev/'evidence/native/state.json').read_bytes())['status']=='missingOrder'
assert (prev/'evidence/before.txt').read_bytes()==(prev/'evidence/after.txt').read_bytes()
drift=sorted(k for k in now.keys()|before.keys() if now.get(k)!=before.get(k))
print('Changes since this morning’s gesture capture',drift,flush=True)
reviewed=json.loads((h/'source-drift.json').read_bytes())
assert {k:now.get(k,{}).get('sha256') for k in drift}==reviewed
assert set(drift).isdisjoint(json.loads((h/'fixed.json').read_bytes())['base'])
(b/'drift-build.json').write_text(json.dumps(sorted(k for k in old.keys()|now.keys() if old.get(k)!=now.get(k))))
src=original.read_text().replace('performance-daily-wave55-20261213','linked').replace('w55checks','w61linked').replace('球迹 W55 对照','球迹 W61 对照')
def edit(x,y):
    global src
    assert src.count(x)==1,x
    src=src.replace(x,y)
# Use the frozen first build for unchanged files and original live bytes for the patched set.
edit("    now=q.working_files(root,q.ROOTS)","    now=frozen")
edit("        q.copy_file(root/k,f)","""        candidate=root/k if k in fixed['base'] or k in ('CuePhys.xcodeproj/project.pbxproj','CuePhys/Resources/Info.plist') else previous/'work/source'/k
        assert q.digest(candidate)==row['sha256'], k
        q.copy_file(candidate,f)""")
edit("if which=='D':args.append('-w55UseD')","if which=='native':args.remove('-daily.directRenderingTrial')")
edit("pull(folder,'W51/direct.json',f)","pull(folder,'W51/direct.json' if which=='linked' else 'W51/native.json',f)")
edit("state['routeD']==(which=='D')","state['routeD']==state['direct']==(which=='linked') and state['native']!=state['direct']")
edit("('W52C','D')","('native','linked')")
edit("here/'Replay.swift.in'","here/'candidate.patch'")
edit("    detail=device(ev/'device.txt'","    (ev/'driver.py').write_text(source)\n    detail=device(ev/'device.txt'")
exec(compile(src,str(h/'device.py'),'exec'),dict(__name__='__main__',__file__=str(h/'device.py'),source=src,previous=prev,frozen=now))
