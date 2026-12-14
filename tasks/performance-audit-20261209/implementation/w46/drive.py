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

    probe=read(path/'T1/probe46.json')
    active=[r for r in d if z<=r.get('t',0)<end]
    n=collections.Counter(r['name']for r in active if r['k']=='ui44')
    wheel=[r for r in active if r['k']=='gain46' and r['where']=='wheel']
    inputs=[r for r in active if r['k']=='gain46' and r['where']=='input']
    print('W46 delivery',probe,n,'wheels',len(wheel),'inputs',len(inputs),flush=True)
    assert len(inputs)==sum(r['k']=='input' for r in active)
    assert n['publish']==n['forward']+n['local'] and n['eligible']>0
    assert n['local']==(n['eligible'] if probe['isolated'] else 0)
    return wheel and inputs and all(r['off'] and r['table'] for r in inputs) and not any(n[k]for k in ('project','placement','loupeCanvas'))
off=run(ev)
assert read(ev/'T1/probe46.json')==dict(isolated=False)
if not off:
    print('Detected visible, missing, or unconfigured overlay. Do not initiate a hidden-only test.',flush=True)
    raise SystemExit(0)
assert read(ev/'T1/config.json')['thermal']==0 and next(r for r in read(ev/'T1/motion.json')['events'] if r['k']=='after')['thermal']==0
dest=ev/'isolated/evidence'
dest.mkdir(parents=True)
for f in ['buildcmd.json','before.json','identity0.json','LampMotion.swift','Surface.swift','projection.swift','probe.py','gesture.swift','gesture.py','setup.py','marks.swift','candidate.patch','candidate.py','probe.patch','delta.json','device.py']:
    shutil.copy2(ev/f,dest/f)
(dest/'args.json').write_text(json.dumps(read(ev/'args.json')+['-w46Page'],indent=2))
print('Scoped foreground updates confirmed, start new page observation path.',flush=True)
assert run(dest)
assert read(dest/'T1/probe46.json')==dict(isolated=True)
for key in ['CuePhys.uuid','CuePhysUITests-Runner.uuid']:
    assert (dest/key).read_bytes()==(ev/key).read_bytes()
