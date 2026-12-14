"""Only after W74 and W75 are released; keep the managed work held for device.py."""
from pathlib import Path
import time,subprocess,signal,sys,json,os,shutil,hashlib
if not __debug__:raise RuntimeError('assertions required')
obs=Path(__file__).resolve().parent
h=obs.parent
out=Path('output/performance-daily-wave76-observed-20261214')
uid,=sys.argv[1:]
def busy():
    return any(subprocess.run(['pgrep','-x',k],stdout=subprocess.DEVNULL).returncode==0
               for k in ['xcodebuild','devicectl','xctrace','swift-frontend'])
def free():return shutil.disk_usage(out).free/1024**3
def read(p):return json.loads(p.read_bytes())
def save(p,x):p.write_text(json.dumps(x,indent=1)+'\n')
assert not(out/'run.txt').exists() and not (out/'managed.log').exists()
prior=Path('output/local-test-runs/2590fb1c33ee47baa5bed3896ecdce7d')
assert read(prior/'run.json')['state']=='reclaimed'and (prior/'evidence/pre.txt').read_bytes()==(prior/'evidence/after.txt').read_bytes()
assert all(hashlib.sha256(Path(k).read_bytes()).hexdigest()==v for k,v in read(h/'tools.json').items())
for key in ('37e632c952b346588bf0e3edf6349e07','d396e8825f06478fb880f2c1e38cd847'):
    old=prior.parent/key
    assert read(old/'run.json')['state']=='reclaimed' and not (old/'work').exists()
assert read(out.parent/'performance-daily-wave74-20261214/device/close.json')==dict(removed=True,same=True)
assert read(out.parent/'performance-daily-wave76-20261214/device/close.json')==dict(removed=True,same=True)
assert all(hashlib.sha256(Path(k).read_bytes()).hexdigest()==v for k,v in read(obs/'identity.json').items())
history=[]
for i in range(145):
    history.append((time.time(),free(),busy()))
    if len(history)>=4 and all(not t[2] and t[1]>=9 for t in history[-4:]):
        values=[t[1]for t in history[-4:]]
        if max(values)-min(values)<.1:break
    time.sleep(4)
else:
    save(out/'occupied.json',history)
    raise SystemExit('no idle window yet')
save(out/'stable.json',history)
subprocess.run([sys.executable,'-B',obs/'device.py',out,uid,'--preflight'],check=True)
assert not busy() and free()>=9
cmd=[sys.executable,'-B','scripts/local_test_lifecycle.py','run','--task','w76-observed','--hold',
     'W76 native ABBA arm receipt and owned device cleanup','--',sys.executable,'-B',str(obs/'build.py'),str(out),uid]
with (out/'managed.log').open('x') as log,(out/'free.tsv').open('x') as data:
    job=subprocess.Popen(cmd,stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
    low=free();aborted=False
    while job.poll() is None:
        disk=free()
        low=min(low,disk)
        print(time.time(),disk,sep='\t',file=data,flush=True)
        if disk<5.55 and not aborted:
            os.killpg(job.pid,signal.SIGINT)
            aborted=True
        time.sleep(1)
    save(out/'build-resource.json',dict(minGiB=min(low,free()),endGiB=free(),exit=job.returncode,aborted=aborted))
    print('build exit',job.returncode,'min',low,flush=True)
    sys.exit(job.returncode)
