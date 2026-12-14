"""Run only the single isolated W67 on the paired iPad. Keep the trace independent from app logs."""
from pathlib import Path
import sys,shutil,subprocess,time,hashlib,plistlib,json,signal,os
h=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
step=sys.argv[3]
base=Path((out/'run.txt').read_text().strip())
proof=base/'evidence'
prod=base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
bid='com.youbilliards.w67native'
assert out.name=='performance-daily-wave67-20261214'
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
    assert 'com.youbilliards.w64rack' in before
    subprocess.run(['codesign','--verify','--deep',prod],check=True)
    device(ev/'install.log','install app',str(prod),timeout=180)
    print(inventory('installed.txt'))
    assert bid in (ev/'installed.txt').read_text().split()
    sys.exit()
assert step=='shot' and bid in inventory('shot-installed.txt').split()
args=read(proof/'args.json')
assert '-daily.directRenderingTrial' not in args and all(arg in args for arg in ['-native66','-v50.inMemoryStore','-freeLayout.ephemeral','-v53.authenticatedProfileFixture','-dailyClearance.resetState','-dailyClearance.fixture=recommendationFullTable'])
assert args==read(out.parent/'performance-daily-wave65-20261214/rack/device/A/args.json')[:-2]+['-native66']
folder=ev/step
folder.mkdir()
save(folder/'args.json',args)
device(folder/'launch.log','process launch','--json-output',str(folder/'launch.json'),bid,'--',*args,timeout=45)
pid=read(folder/'launch.json')['result']['process']['processIdentifier']
print('native pid',pid,flush=True)
time.sleep(10)
for i in range(12):
    f=folder/f'pre{i}.json'
    pull(folder,'state66.json',f)
    s=read(f)
    assert s['pid']==pid
    if s['status']!='entered':break
    time.sleep(.8)
assert s['status']=='prepared' and s['native']=='LayoutAwareSceneView'
save(folder/'ready.json',s)
old=read(out.parent/'performance-daily-wave66-20261214/device/shot/state.json')
assert all(s[k]==old[k] for k in ['size','msaa','native','choice','maxRate','closeup'])
ready=s['samples'][0]
assert all(ready[k]==old['samples'][0][k] for k in ['board','pose','aim','velocity','first','target'])
assert ready['thermal']<2 and ready['active'] and ready['attached'] and not ready['lowPower']
assert shutil.disk_usage(folder).free>5*1024**3
print('origin matched; armed',pid,flush=True)
key='com.youbilliards.w67native.trace'+str(pid)
cmd=['xcrun','xctrace','record','--device',uid,'--template','Metal System Trace','--instrument','Points of Interest',
     '--instrument','Thread Activity','--recording-options',str(h/'options.json'),'--time-limit','7s',
     '--notify-tracing-started',key,'--output',str(folder/'first.trace'),'--attach',str(pid)]
save(folder/'record.json',cmd)
sent=False
with (folder/'notify.txt').open('w') as n,(folder/'record.log').open('w') as log:
    listener=subprocess.Popen(['notifyutil','-1',key],stdout=n,stderr=subprocess.STDOUT)
    time.sleep(.15)
    trace=subprocess.Popen(cmd,stdout=log,stderr=subprocess.STDOUT)
    try:
        until=time.monotonic()+44
        while trace.poll() is None and time.monotonic()<until:
            if listener.poll()==0 or 'Recording started' in (folder/'record.log').read_text(errors='replace'):
                signal=folder/'record67.go'
                signal.write_text(str(pid))
                device(folder/'signal.txt','copy to','--domain-type','appDataContainer','--domain-identifier',bid,
                    '--source',str(signal),'--destination','Documents/record67.go',timeout=8)
                print('trace started, signal sent',flush=True)
                sent=True
                break
            time.sleep(.05)
    finally:
        if listener.poll() is None:listener.terminate()
        listener.wait()
        code=trace.wait(timeout=170)
if not sent:
    raise RuntimeError('not triggered; retain recording output')
for i in range(14):
    f=folder/f'end{i}.json'
    pull(folder,'state66.json',f)
    s=read(f)
    assert s['pid']==pid
    if s['status']!='prepared':break
    time.sleep(1.5)
save(folder/'state.json',s)
if s['status'] in ('done','aborted'):
    pull(folder,'block-66.json',folder/'block.json')
    print(s['status'],s['size'],s['choice'],s['native'],read(folder/'block.json')['inputs'])
assert s['status']=='done' and all(x['active'] and x['attached'] for x in s['samples'])
assert code==0
