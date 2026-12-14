"""Run only within the short W73 window, after verifying no conflicting foreground work."""
from pathlib import Path
import hashlib,json,sys,shutil,subprocess,plistlib,time,re
from reduce import collect
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
assert out==Path.cwd()/'output/performance-daily-wave73-20261214'
bid='com.youbilliards.w73native'
src=(h.parent/'w55/device.py').read_text()
exec(src[src.index('def read('):src.index('def freeze()')])
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def check(key):
    assert shutil.disk_usage(out).free>5*1024**3
    text=device(ev/(key+'-connection.txt'),'info details')
    assert all(x in text for x in ('Transport Type: localNetwork','Pairing State: paired','Device State: connected','iPad (A16)','UDID: '+uid))
    unlocked(key+'-lock.txt')
    current=device(ev/(key+'-app.txt'),'info processes','--search','CuePhys')
    def processes(data):return {line.strip()for line in data.splitlines()if re.match(r'^\s*\d+\s+.*CuePhys\.app/CuePhys\s*$',line)}
    existing=processes((out/'preapp.txt').read_text())
    assert all(line.split()[0]in {'598','1161'}for line in existing)
    added=processes(current)-existing
    assert all(int(line.split()[0])in pids for line in added),'new CuePhys process'
pids=[]
if sys.argv[3:]==['--preflight']:
    ev=out
    assert shutil.disk_usage(out).free>9*1024**3
    assert subprocess.run(['pgrep','-x','xcodebuild'],stdout=subprocess.DEVNULL).returncode==1
    check('beforeBuild')
    assert bid not in inventory('preinstall.txt')
    sys.exit()
assert sys.argv[3:]==['--window']
base=Path((out/'run.txt').read_text().strip())
proof=base/'evidence'
prod=base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
ev=out/'device'
ev.mkdir()
frozen=read(proof/'frozen.json')
assert read(base/'run.json')['hold'] and 'BUILD SUCCEEDED' in (proof/'build.log').read_text()
assert frozen==read(h/'frozen.json')and frozen['id']==bid and frozen['order']==['low','third','sparse']
assert all(digest(Path(k))==v for k,v in frozen['inputs'].items())
assert digest(proof/'probe.patch')==frozen['overlaySHA']
assert read(proof/'app.json')==dict(id=bid,sha=digest(prod/'CuePhys'))
assert plistlib.loads((prod/'Info.plist').read_bytes())['CFBundleIdentifier']==bid
subprocess.run(['codesign','--verify','--deep',prod],check=True)
check('first')
before=inventory('before.txt')
assert bid not in before and 'com.youbilliards.cuephys 'in before and 'com.youbilliards.w64rack 'in before
def capture(tag):
    check(tag)
    assert bid in inventory(tag+'-installed.txt').split()
    folder=ev/tag
    folder.mkdir()
    args=frozen['launch'][tag]
    assert args[-2:]==['-w73Arm=A','-r21quality='+tag]
    save(folder/'args.json',args)
    device(folder/'launch.log','process launch','--terminate-existing','--json-output',str(folder/'launch.json'),bid,'--',*args,timeout=45)
    pid=read(folder/'launch.json')['result']['process']['processIdentifier']
    assert pid>0 and pid not in pids
    pids.append(pid)
    print(tag,pid,flush=True)
    time.sleep(22 if tag=='third'else 17)
    name=f'quality21-{tag}-{pid}'
    try:
        for i in range(10):
            path=folder/f'state{i}.json'
            pull(folder,'state66.json',path)
            s=read(path)
            assert s['pid']==pid
            save(folder/'state.json',s)
            if s['status']not in ('entered','quality prepared'):break
            time.sleep(2)
        print(tag,s['status'],flush=True)
    finally:
        try:pull(folder,name,folder/'images')
        except subprocess.CalledProcessError:
            if not (folder/'state.json').exists()or read(folder/'state.json')['status']=='quality captured':raise
    r=collect(folder,frozen)
    print(tag,{k: (v['changed'],v['peak']) for k,v in r['diff'].items()},r.get('reuse'),flush=True)
    assert r['status']=='quality captured' and r['sameAndRestored']
    if tag=='third':assert r['originAfter']
try:
    device(ev/'install.log','install app',str(prod),timeout=180)
    assert 'bundleID: '+bid in (ev/'install.log').read_text()
    for k in frozen['order']:capture(k)
finally:
    if (ev/'install.log').exists()and 'bundleID: '+bid in (ev/'install.log').read_text():
        if bid in inventory('cleanup.txt').split():device(ev/'remove.log','uninstall app',bid,timeout=60)
        after=inventory('after.txt')
        save(ev/'close.json',dict(removed=bid not in after,same=after==before))
        print(read(ev/'close.json'),flush=True)
        assert bid not in after
