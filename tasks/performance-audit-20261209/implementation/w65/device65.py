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
bid='com.youbilliards.w65queue'
assert out.name=='rack' and out.parent.name=='performance-daily-wave65-20261214'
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
assert step in ('A','B')
assert bid in inventory(step+'-installed.txt').split()
if step=='B':
    assert read(ev/'A/state.json')['status']=='done'
folder=ev/step
folder.mkdir()
arm=1 if step=='A' else 2
args=read(proof/'args.json')
args[args.index('-dailyClearance.fixture=selection')]='-dailyClearance.fixture=recommendationFullTable'
args+=['-manual63']+(['-bounded65'] if arm==2 else [])
assert all(arg in args for arg in ['-daily.directRenderingTrial','-v50.inMemoryStore','-freeLayout.ephemeral','-v53.authenticatedProfileFixture','-dailyClearance.resetState'])
save(folder/'args.json',args)
device(folder/'launch.log','process launch','--terminate-existing','--json-output',str(folder/'launch.json'),bid,'--',*args,timeout=45)
pid=read(folder/'launch.json')['result']['process']['processIdentifier']
print('start',step,pid,flush=True)
time.sleep(23)
for i in range(13):
    f=folder/f'state{i}.json'
    pull(folder,'W51/direct.json',f)
    s=read(f)
    assert s['pid']==pid
    print(step,s['status'],len(s['samples']),flush=True)
    if s['status'] not in ('entered','prepared'):break
    time.sleep(3)
save(folder/'state.json',s)
assert s['arm']==arm
if s['status'] in ('done','aborted'):
    pull(folder,'W63/block-'+str(arm)+'.json',folder/'block.json')
    print(s['size'],s['rate'],s['choice'],s['samples'][-1]['pending'],read(folder/'block.json')['inputs'])
assert s['status']=='done' and s['direct'] and s['msaa'] and all(x['active'] and x['attached'] for x in s['samples'])
