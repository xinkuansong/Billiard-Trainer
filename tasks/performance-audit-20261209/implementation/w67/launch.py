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
assert out.name=='launch' and out.parent.name=='performance-daily-wave67-20261214'
prior=Path((out.parent/'run.txt').read_text().strip())/'evidence'
for key in ['args.json','probe.patch','delta.json','build.py','Native67.swift.in']:
    assert (prior/key).read_bytes()==(proof/key).read_bytes(),key
initial,second=(json.loads((f/'before.json').read_bytes()) for f in (prior,proof))
assert {k for k in initial.keys()|second.keys() if initial.get(k)!=second.get(k)} <= {'CuePhysUITests/CueLanguageUITests.swift'}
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
    assert bid not in (ev/'before.txt').read_text() and ('bundleID: '+bid) in (ev/'install.log').read_text()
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
assert args==read(out.parent.parent/'performance-daily-wave65-20261214/rack/device/A/args.json')[:-2]+['-native66']
folder=ev/step
folder.mkdir()
save(folder/'args.json',args)
# Direct launch, no attach, no synthetic launch receipt. Only read the app's own container.
assert shutil.disk_usage(folder).free>5*1024**3
cmd=['xcrun','xctrace','record','--device',uid,'--template','Metal System Trace','--instrument','Points of Interest',
     '--instrument','Thread Activity','--recording-options',str(h/'options.json'),'--time-limit','38s',
     '--output',str(folder/'first.trace'),'--launch','--',bid,*args]
save(folder/'record.json',cmd)
old=read(out.parent/'device/shot/ready.json')
earlier=read(out.parent.parent/'performance-daily-wave66-20261214/device/shot/state.json')
def snapshot(name):
    path=folder/(name+'.json')
    try:
        device(folder/(name+'.log'),'copy from','--domain-type','appDataContainer','--domain-identifier',bid,
            '--source','Documents/state66.json','--destination',str(path),timeout=7)
    except subprocess.CalledProcessError:
        return None
    return read(path)
prepared=None
with (folder/'record.log').open('w') as log:
    proc=subprocess.Popen(cmd,stdout=log,stderr=subprocess.STDOUT)
    try:
        time.sleep(11)
        for n in range(25):
            if proc.poll() is not None:break
            v=snapshot('stage'+str(n))
            if v:
                assert v['pid']>0 and v['pid']!=old['pid'] and v['stamp']>=old['stamp']
                if v['status']=='prepared':
                    prepared=v
                    break
                assert v['status']=='entered',v['status']
            time.sleep(.7)
        assert prepared is not None
        pid=prepared['pid']
        save(folder/'ready.json',prepared)
        ready=prepared['samples'][0]
        assert all(prepared[k]==earlier[k] for k in ['size','msaa','native','choice','maxRate','closeup'])
        assert all(ready[k]==earlier['samples'][0][k] for k in ('board','pose','aim','velocity','first','target'))
        assert ready['thermal']<2 and ready['active'] and ready['attached'] and not ready['lowPower']
        assert proc.poll() is None
        print('app prepared and W66 matched',pid,flush=True)
        trigger=folder/'record67.go'
        trigger.write_text(str(pid))
        device(folder/'signal.txt','copy to','--domain-type','appDataContainer','--domain-identifier',bid,
            '--source',str(trigger),'--destination','Documents/record67.go',timeout=8)
        print('signal delivered once',flush=True)
    finally:
        code=proc.wait(timeout=180)
assert prepared
for i in range(12):
    state=snapshot('end'+str(i))
    if state and state['status']!='prepared':break
    time.sleep(1.2)
assert state and state['pid']==pid
save(folder/'state.json',state)
if state['status'] in ('done','aborted'):
    pull(folder,'block-66.json',folder/'block.json')
    print(state['status'],pid,state['size'],read(folder/'block.json')['inputs'],flush=True)
assert code==0 and state['status']=='done' and all(x['active'] and x['attached'] for x in state['samples'])
