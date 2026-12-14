"""Run only the isolated W63 on the paired iPad. Keep the trace independent from app logs."""
from pathlib import Path
import sys,shutil,subprocess,time,hashlib,plistlib,json,signal,os
h=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
step=sys.argv[3]
base=Path((out/'run.txt').read_text().strip())
proof=base/'evidence'
prod=base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
bid='com.youbilliards.w64rack' if out.name=='rack' else 'com.youbilliards.w63power'
src=(h.parent/'w55/device.py').read_text()
exec(src[src.index('def read('):src.index('def freeze()')])
ev=out/'device'
ev.mkdir(exist_ok=True)
assert read(base/'run.json')['hold'] and 'BUILD SUCCEEDED' in (proof/'build.log').read_text()
assert read(proof/'app.json')==dict(id=bid,sha=hashlib.sha256((prod/'CuePhys').read_bytes()).hexdigest())
assert plistlib.loads((prod/'Info.plist').read_bytes())['CFBundleIdentifier']==bid
details=device(ev/(step+'-connection.txt'),'info details')
assert all(t in details for t in ('Transport Type: localNetwork','Pairing State: paired','iPad (A16)'))
if step=='close':
    assert bid not in (ev/'before.txt').read_text()
    if bid in inventory('cleanup.txt').split():device(ev/'remove.log','uninstall app',bid,timeout=60)
    after=inventory('after.txt')
    save(ev/'close.json',dict(removed=bid not in after,same=after==(ev/'before.txt').read_text()))
    print(read(ev/'close.json'))
    assert bid not in after
    sys.exit()
unlocked(step+'-lock.txt')
if step=='install':
    assert not (ev/'before.txt').exists()
    before=inventory('before.txt')
    assert bid not in before and 'com.youbilliards.cuephys ' in before
    assert 'com.youbilliards.lampcheck1212' not in before
    subprocess.run(['codesign','--verify','--deep',prod],check=True)
    device(ev/'install.log','install app',str(prod),timeout=180)
    print(inventory('installed.txt'))
    assert bid in (ev/'installed.txt').read_text().split()
    sys.exit()
pilot=step.startswith('pilot')
assert pilot or step.startswith('measure')
folder=ev/step
folder.mkdir()
shutil.copy2(__file__,folder/'device.py')
args=read(proof/'args.json')+(['-preflight63']if pilot else [])
assert all(arg in args for arg in ['-daily.directRenderingTrial','-v50.inMemoryStore','-freeLayout.ephemeral','-v53.authenticatedProfileFixture'])
save(folder/'args.json',args)
assert bid in inventory(step+'-installed.txt').split()
old=None
try:
    pull(folder,'W51/direct.json',folder/'previous.json')
    old=read(folder/'previous.json')['pid']
except subprocess.CalledProcessError:pass
pid=None
trace=folder/'power.trace'
cmd=['xcrun','xctrace','record','--template','Activity Monitor','--instrument','Power Profiler','--instrument','Thermal State','--device',uid,'--time-limit','22s' if pilot else ('282s' if out.name=='match' else '718s'),'--output',str(trace),'--launch','--',bid,*args]
save(folder/'record.json',dict(start=time.time(),cmd=cmd))
with (folder/'record.log').open('w') as log:
    proc=subprocess.Popen(cmd,stdout=log,stderr=subprocess.STDOUT)
    try:
        start=time.monotonic()
        time.sleep(10)
        for i in range(25 if pilot else 40):
            f=folder/('read'+str(i)+'.json')
            try:pull(folder,'W51/direct.json',f)
            except subprocess.CalledProcessError:
                print('read error',i)
                time.sleep(3)
                continue
            state=read(f)
            if state['pid']==old:
                if proc.poll()!=None:break
                time.sleep(2)
                continue
            if pid==None:
                pid=state['pid']
                print('Started',pid)
            if state['pid']!=pid:raise RuntimeError('unexpected PID')
            sample=state['samples'][-1] if state['samples'] else {}
            print(step,round(time.monotonic()-start),state['status'],sample.get('second'),{k:sample[k] for k in ('level','brightness','charging','thermal','solves','playing','active') if k in sample},proc.poll())
            if proc.poll()!=None or state['status'] not in ('entered','ready','pilot','idle','drag','rest','match'):
                save(folder/'state.json',state)
                break
            time.sleep(4 if pilot else (26 if state['status']=='drag' else 12))
        if proc.poll()==None and not pilot and time.monotonic()-start<676:
            proc.send_signal(signal.SIGINT)
        print('xctrace',proc.wait(timeout=90))
    finally:
        if proc.poll()==None:proc.send_signal(signal.SIGINT)
if not pilot:
    pull(folder,'W63',folder/'raw')
    print('raw',len(list((folder/'raw').glob('block*'))))
if trace.exists():
    subprocess.run(['xcrun','xctrace','export','--input',trace,'--toc','--output',folder/'toc.xml'],env=dict(os.environ,LIBDISPATCH_COOPERATIVE_POOL_STRICT='1'),check=True)
