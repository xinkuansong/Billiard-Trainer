"""Upgrade only our own W69 independent phone fixture."""
import gate as g
from gate import *
import plistlib,time
if not __debug__:raise RuntimeError('assertions required')
base=Path((out/'run.txt').read_text().strip())
proof=base/'evidence'
prod=base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
run=read(base/'run.json')
assert run['task']=='w69-hands' and run['state']=='complete' and run['hold'] and 'BUILD SUCCEEDED'in(proof/'build.log').read_text()
assert all(sha(Path(k))==v for k,v in read(proof/'identity.json').items())
assert all(sha(proof/k)==run['evidence_sha256'][k]for k in ['app.json','delta.json','args.json','phone.patch','landscape.patch','hands.patch','probe.patch','frozen.json','identity.json'])
f=read(proof/'frozen.json')
assert sha(proof/'probe.patch')==f['overlaySHA']
assert all(read(proof/'delta.json')[k]['sha256']==v for k,v in read(proof/'target.json')['target'].items())
assert read(proof/'app.json')==dict(id=bid,sha=sha(prod/'CuePhys'))
info=plistlib.loads((prod/'Info.plist').read_bytes())
assert info['CFBundleIdentifier']==bid and info['CFBundleDisplayName']=='球迹满桌'
subprocess.run(['codesign','--verify','--deep',prod],check=True)
args=read(proof/'args.json')
assert args==read(out.parent/'performance-daily-wave69-20261214/device/A1/args.json')[:-1] and '-daily.directRenderingTrial' not in args
assert args[args.index('-renderFrameRate')+1]=='60' and '-v50.inMemoryStore' in args and '-native66' in args
pids=[63301]  # Identified separate production PID. Install only. Never send it a process command.
ev=g.ev=out/'device'
ev.mkdir(exist_ok=True)
check('first',pids)
before=inventory('before.txt')
assert before==(out/'preinstall.txt').read_text() and bid in before and 'com.youbilliards.cuephys 'in before
if (ev/'first-apps.txt').read_text().count('CuePhys.app/CuePhys'):
    assert '74646B09-A87A-4D13-82D6-7CE82260368A/CuePhys.app/CuePhys' in (ev/'first-apps.txt').read_text()
    assert not any('/AB4D9DB5-5CCC-4580-B71A-3474EB67F79E/' in line for line in (ev/'first-apps.txt').read_text().splitlines())
device(ev/'version.txt','info apps','--bundle-id',bid,'--include-container-paths','--json-output',str(ev/'version.json'))
previous=read(ev/'timeout180/version.json')['result']['apps']
assert len(previous)==1 and previous==read(ev/'version.json')['result']['apps']
assert not (ev/'install.log').exists()
device(ev/'install.log','install app','--log-output',str(ev/'transfer.log'),'--json-output',str(ev/'install.json'),str(prod),timeout=420)
assert 'bundleID: '+bid in (ev/'install.log').read_text()
after=inventory('installed.txt')
assert inventorySet(after)==inventorySet(before)|{bid} and '球迹满桌' in after
save(ev/'retained.json',dict(id=bid,display=info['CFBundleDisplayName'],allExistingPreserved=True,sha=sha(prod/'CuePhys')))
print('installed',bid,flush=True)
