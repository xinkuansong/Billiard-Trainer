"""Incrementally build the isolated app without the probes or the page driver. Never install it."""
import sys,subprocess,json,plistlib
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
run=Path((home/'run.txt').read_text().strip())
read=lambda p:json.loads(p.read_bytes())
assert read(run/'run.json')['task']=='daily-w50-surface' and read(run/'run.json')['hold']
ev=run/'evidence'
work=run/'work'
dd=work/'DerivedData'
src=work/'source'
out=home/'stage'
out.mkdir()
before=read(ev/'before.json')
trial=read(home/'delta.json')
clean=read(ev/'clean.json')
assert q.working_files(src,q.ROOTS)=={**before,**trial}
for f in ('measurement.patch','build.inc'):
    assert q.digest(ev/f)==read(run/'run.json')['evidence_sha256'][f]
# Keep only the isolated app identity, never sign a replacement for the user's app.
patch=(ev/'measurement.patch').read_text().split('--- a/CuePhys.xcodeproj/')[0]
assert patch.count('--- a/')==2
subprocess.run(['/usr/bin/patch','-R','-p1','-f'],input=patch,text=True,cwd=src,check=True)
keep={'CuePhys.xcodeproj/project.pbxproj','CuePhys/Resources/Info.plist'}
assert q.working_files(src,q.ROOTS)=={**before,**clean,**{k:trial[k] for k in keep}}
assert all('Daily50.shared' not in (src/k).read_text() and 'Frames50' not in (src/k).read_text() for k in clean)
exec((ev/'build.inc').read_text(),globals())
