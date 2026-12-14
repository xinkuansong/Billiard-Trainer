"""One missing observation: state of the main thread inside the RBLayer span. No timing A/B."""
from pathlib import Path
import sys,json,hashlib,shutil
prior,dst=map(Path,sys.argv[1:])
assert prior.parent.name=='c201f46181ab41ae872831bd86feaa61'
hashes=json.loads((prior.parent/'run.json').read_text())['evidence_sha256']
def take(name):
    raw=(prior/name).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==hashes[name]
    return raw
for name in ('Surface.swift','args.json','projection.swift','LampMotion.swift','probe.py','gesture.swift','records.swift','gesture.py','identity0.json'):
    (dst/name).write_bytes(take(name))
shutil.copyfile(__file__,dst/'setup.py')
run=take('run.py').decode().replace("'SCHEME=CuePhys'","'SCHEME=CuePhysUITour'").replace('for i in range(2):','for i in range(1):')
run=run.split('    for _ in range(180):')[0]+'    raise SystemExit(code)\n'
run=run.replace("    print('build',i,flush=True)",'''    assert (ev/'identity0.json').read_bytes()==(base/'identity0.json').read_bytes()
    print("Same original tree and same ten changed files as W41",flush=True)''')
assert 'Same original tree' in run and 'SCHEME=CuePhysUITour' in run
(dst/'run.py').write_text(run)
device=take('device.py').decode()
device=device.replace("'Metal System Trace','--instrument','Points of Interest'","'System Trace','--instrument','Metal Application','--instrument','Points of Interest'")
device=device.replace('via Metal System Trace','via System Trace').replace('for n in range(45):','for n in range(2):')
device=device.replace("    with (ev/'make-device.log')", """    device('install.txt',['install','app',str(prod/'CuePhys.app')],150)
    with (ev/'make-device.log')""")
assert "'System Trace'" in device and "'install.txt'" in device
(dst/'device.py').write_text(device)
