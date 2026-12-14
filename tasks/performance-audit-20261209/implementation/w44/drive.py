"""No extra drag unless the unchanged scale really drew repeatedly in the control."""
from pathlib import Path
import os,sys,json,shutil,subprocess,collections,hashlib
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
def read(p):return json.loads(p.read_bytes())
def run(path):
    avail=shutil.disk_usage(path).free/2**30
    print('Available GiB',round(avail,2),'stage',path.parent.name,flush=True)
    assert avail>6
    assert not (path/'device.log').exists()
    subprocess.run([sys.executable,'-B','-u',str(ev/'device.py'),*sys.argv[1:]],
                   env=dict(os.environ,QIUJI_TEST_EVIDENCE=str(path)),check=True)
    assert (path/'before.txt').read_bytes()==(path/'after.txt').read_bytes()
    d=read(path/'T1/motion.json')['events']
    z=next(r['t']for r in d if r['k']=='pan41')
    end=next(r['t']for r in d if r['k']=='release')
    ui=[r for r in d if r['k']in ('ui44','canvas44') and z<=r['t']<end]
    marks=collections.Counter((tuple(r['size']),tuple(r['values']))for r in ui if r['name']=='marks')
    print('ui counts',dict(collections.Counter(r['name']for r in ui)),'marks',marks,flush=True)
    return marks
counts=run(ev)
a=read(ev/'T1/marks44.json')
assert not a['isolated']
rows=a['cases']
assert len(rows)==16 and {(r['i'],r['dark'],r['scale'])for r in rows}=={(i,d,s)for i in range(4) for d in [True,False] for s in [2,3]}
assert all(r['same'] and r['old']==r['new'] and r['oldSHA']==r['newSHA'] for r in rows)
if not any(n>=2 for n in counts.values()):
    print('No repeated draw in control. Stop.',flush=True)
    raise SystemExit(0)
assert read(ev/'T1/config.json')['thermal']==0 and next(r for r in read(ev/'T1/motion.json')['events'] if r['k']=='after')['thermal']==0
dest=ev/'isolated/evidence'
dest.mkdir(parents=True)
for f in ['buildcmd.json','before.json','identity0.json','LampMotion.swift','Surface.swift','projection.swift','probe.py','gesture.swift','gesture.py','setup.py','marks.swift','candidate.patch','probe.patch','device.py']:
    shutil.copy2(ev/f,dest/f)
(dest/'args.json').write_text(json.dumps(read(ev/'args.json')+['-w44Marks'],indent=2))
print('Old marks repeated with same inputs and pixel tests passed. Launch isolated marks.',flush=True)
run(dest)
assert read(dest/'T1/marks44.json')==dict(isolated=True,cases=[])
for key in ['CuePhys.uuid','CuePhysUITests-Runner.uuid']:
    assert (dest/key).read_bytes()==(ev/key).read_bytes()
