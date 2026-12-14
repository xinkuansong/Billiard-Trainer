"""One managed R23 run. No access to other jobs' workspaces, no automatic retries."""
import json,os,signal,subprocess,sys,shutil,time
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
uid,=sys.argv[1:]
h=Path(__file__).resolve().parent
out=Path('output/performance-daily-wave75-20261214')
r=Path('tasks/render-sustained-20261212/sun23')
def free():return shutil.disk_usage('.').free/(1024**3)
def busy():
    return any(subprocess.run(['pgrep','-x',k],stdout=subprocess.DEVNULL).returncode==0 for k in
               ['devicectl','xcodebuild','xctrace','swift-frontend'])
def write(path,data):path.write_text(json.dumps(data,indent=1)+'\n')
assert not (out/'managed.log').exists()
pre=[]
for j in range(150):
    level=free()
    pre.append([time.time(),level,busy()])
    if j>=2 and all(x[1]>=8 and not x[2] for x in pre[-3:]) and abs(pre[-3][1]-level)<.10:break
    time.sleep(4)
else:
    write(out/'wait-2.json',pre)
    raise SystemExit('resource conflict, nothing launched')
write(out/'start-conditions.json',pre)
subprocess.run([sys.executable,'-B',h/'preflight.py',uid],check=True)
assert not busy() and free()>=8
cmd=[sys.executable,'-B','scripts/local_test_lifecycle.py','run','--task','render-r23-single',
     '--',sys.executable,'-B',str(r/'prepare23.py'),'--window',uid]
write(out/'cmd.json',cmd)
with (out/'managed.log').open('x') as log,(out/'free.tsv').open('x') as data:
    job=subprocess.Popen(cmd,stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
    low=free()
    aborted=False
    while job.poll() is None:
        disk=free()
        low=min(low,disk)
        print(time.time(),disk,sep='\t',file=data,flush=True)
        if disk<5.55 and not aborted:
            print('low space, stop only this managed process group',disk,flush=True)
            os.killpg(job.pid,signal.SIGINT)
            aborted=True
        time.sleep(1)
    write(out/'resource.json',dict(minGiB=min(low,free()),endGiB=free(),exit=job.returncode,aborted=aborted))
    print('exit',job.returncode,'min',low,flush=True)
    sys.exit(job.returncode)
