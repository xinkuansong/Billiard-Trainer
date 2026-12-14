"""Source, resource and device preflight only. No launch, install or shader regeneration."""
from pathlib import Path
import json,sys,shutil,re,subprocess,hashlib,time
import numpy as np
if not __debug__:raise RuntimeError('assertions required')
sys.path.insert(0,'scripts')
import mac_mini_queue as q
root=Path.cwd()
h=Path(__file__).resolve().parent
r=root/'tasks/render-sustained-20261212/sun23'
ev=root/'output/performance-daily-wave75-20261214'
uid,=sys.argv[1:]
bid='com.youbilliards.lampcheck1212'
src=(h.parent/'w55/device.py').read_text()
exec(src[src.index('def read('):src.index('def freeze()')])
runs=root/'output/local-test-runs'
roll=runs/'1efc32fbb17f49d9aac2a8a581c5ab4b'
run3=runs/'c7014b0e9e2f49628e9e3fd623bd685e'
v3=root/'output/performance-daily-wave73-20261214/device'
assert read(run3/'run.json')['state']=='reclaimed' and not (run3/'work').exists()
assert read(v3/'close.json')==dict(removed=True,same=True)
expected=read(h/'review2.json')
assert q.digest(roll/'evidence/before.json')==expected['w68']==read(roll/'run.json')['evidence_sha256']['before.json']
assert q.digest(r/'prepared23.json')==expected['expected']
for k,v in read(r/'prepared23.json').items():
    if (r/k).is_file():assert q.digest(r/k)==v
ref=read(roll/'evidence/before.json')
now=q.working_files(root,q.ROOTS)
drift={k:dict(w68=ref.get(k),actual=now.get(k)) for k in sorted(now.keys()|ref.keys()) if now.get(k)!=ref.get(k)}
save(ev/'delta-check.json',drift)
assert drift==expected['changed'] and len(now)==expected['count']
before=hashlib.sha256(json.dumps(now,sort_keys=True).encode()).hexdigest()
for name in ['xcodebuild','xctrace','devicectl']:
    assert subprocess.run(['pgrep','-x',name],stdout=subprocess.DEVNULL).returncode==1,name
# Await stable free capacity in either direction, including concurrent reclamation.
levels=[]
for index in range(32):
    levels.append(shutil.disk_usage(ev).free/1024**3)
    if len(levels)>=5 and min(levels[-5:])>=8 and max(levels[-5:])-min(levels[-5:])<.10:break
    time.sleep(3)
else:
    save(ev/'unstable.json',levels)
    raise SystemExit('capacity still changing')
save(ev/'stable.json',levels)
assert all(subprocess.run(['pgrep','-x',name],stdout=subprocess.DEVNULL).returncode==1 for name in ('devicectl','xcodebuild','xctrace','swift-frontend'))
free=shutil.disk_usage(ev).free/1024**3
print('Free GiB',free,flush=True)
assert free>=8
s=read(v3/'sparse/state.json')['samples'][-1]
assert s['active'] and s['thermal']==0 and not s['lowPower'] and s['charging']==1 and s['level']>.2
details=device(ev/'details.txt','info details')
assert all(k in details for k in ('Transport Type: localNetwork','Pairing State: paired','Device State: connected','iPad (A16)','UDID: '+uid))
unlocked('lock.txt')
pre=inventory('pre.txt')
assert bid not in pre and pre==(v3/'after.txt').read_text() and 'com.youbilliards.w64rack ' in pre and 'com.youbilliards.cuephys 'in pre
procs=device(ev/'app.txt','info processes','--search','CuePhys')
assert set(procs.splitlines()[2:])<=set((v3/'first-app.txt').read_text().splitlines()[2:]),'new CuePhys process'
save(ev/'preflight.json',dict(numpy=np.__version__,freeGiB=free,minFreeGiB=5,estimatedAllowanceGiB=3,initialEstimateGiB=4,
     w73Last={k:s[k]for k in ['thermal','level','lowPower','charging','brightness']},beforeSHA=before,
     prepared=read(r/'prepared23.json')))
print('R23 input and safety preflight complete',before)
