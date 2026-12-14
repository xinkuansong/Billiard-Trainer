"""Control first. Only isolate when unseen snapshot writes are confirmed."""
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

    first=[r for r in d if z<=r.get('t',0)<z+0.09]
    states=[r for r in first if r['k']=='state45']
    hud=[r for r in first if r['k']=='hud45']
    writes=[r for r in first if r['k']=='write45']
    display=[r for r in first if (r['k']=='ui44'and r['name'] in ('loupeCanvas','project','placement')) or (r['k']=='span'and r['name']=='loupe')]
    print('First 90ms',collections.Counter(r.get('name',r['k']) for r in first if r['k']in ('ui44','hud45','state45','write45')),flush=True)
    print('first HUD',hud[:1],'page',states[:1],flush=True)
    assert all(r['stored']for r in d if r['k']=='write45')
    return bool(states and hud and writes and not display and all(r['off'] for r in writes)
            and all(r['daily'] and r['view3D'] and r['configured'] and not r['enabled'] and r['observers']==0 for r in states)
            and all(not r['visible'] and not r['enabled'] for r in hud))
off=run(ev)
assert read(ev/'T1/probe45.json')==dict(isolated=False)
if not off:
    print('Detected visible, missing, or unconfigured overlay. Do not initiate a hidden-only test.',flush=True)
    raise SystemExit(0)
assert read(ev/'T1/config.json')['thermal']==0 and next(r for r in read(ev/'T1/motion.json')['events'] if r['k']=='after')['thermal']==0
dest=ev/'isolated/evidence'
dest.mkdir(parents=True)
for f in ['buildcmd.json','before.json','identity0.json','LampMotion.swift','Surface.swift','projection.swift','probe.py','gesture.swift','gesture.py','setup.py','marks.swift','candidate.patch','probe.patch','device.py']:
    shutil.copy2(ev/f,dest/f)
(dest/'args.json').write_text(json.dumps(read(ev/'args.json')+['-w45Hidden'],indent=2))
print('First 90ms of hidden snapshot updates confirmed. Start isolated notification variant.',flush=True)
assert run(dest)
assert read(dest/'T1/probe45.json')==dict(isolated=True)
for key in ['CuePhys.uuid','CuePhysUITests-Runner.uuid']:
    assert (dest/key).read_bytes()==(ev/key).read_bytes()
