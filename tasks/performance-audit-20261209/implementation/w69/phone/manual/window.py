from pathlib import Path
import time,subprocess,signal,sys,json,os,shutil,hashlib
if not __debug__:raise RuntimeError('assertions required')
obs=Path(__file__).resolve().parent
h=obs.parent
out=Path('output/performance-phone-hands-20261214')
uid,=sys.argv[1:]
def busy():
    return any(subprocess.run(['pgrep','-x',k],stdout=subprocess.DEVNULL).returncode==0
               for k in ['xcodebuild','devicectl','xctrace','swift-frontend'])
def free():return shutil.disk_usage(out).free/1024**3
def read(p):return json.loads(p.read_bytes())
def save(p,x):p.write_text(json.dumps(x,indent=1)+'\n')
assert not(out/'run.txt').exists() and not (out/'managed.log').exists()
assert all(hashlib.sha256(Path(k).read_bytes()).hexdigest()==v for k,v in read(obs/'identity.json').items())
history=[]
for i in range(145):
    history.append((time.time(),free(),busy()))
    if len(history)>=4 and all(not t[2] and t[1]>=8 for t in history[-4:]):
        values=[t[1]for t in history[-4:]]
        if max(values)-min(values)<.1:break
    time.sleep(4)
else:
    save(out/'occupied.json',history)
    raise SystemExit('no idle window yet')
save(out/'stable.json',history)
subprocess.run([sys.executable,'-B',obs/'gate.py',uid],check=True)
assert not busy() and free()>=8
cmd=[sys.executable,'-B','scripts/local_test_lifecycle.py','run','--task','w69-hands','--hold',
     'W69 iPhone signed app installation and launch checks','--',sys.executable,'-B',str(obs/'build.py'),str(out),uid]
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
