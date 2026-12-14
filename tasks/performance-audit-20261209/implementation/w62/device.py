"""One controlled screen run per scene. Only the separate diagnostic app is installed and removed."""
from pathlib import Path
import json,subprocess,time,sys,hashlib,plistlib,shutil
h=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
base=Path((out/'run.txt').read_text().strip())
proof=base/'evidence'
prod=base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
bid='com.youbilliards.w62joint'
src=(h.parent/'w55/device.py').read_text()
exec(src[src.index('def read('):src.index('def freeze()')])
ev=out/'device'
ev.mkdir()
shutil.copyfile(__file__,ev/'device.py')
assert read(base/'run.json')['hold'] and 'BUILD SUCCEEDED' in (proof/'build.log').read_text()
assert read(proof/'app.json')==dict(id=bid,sha=hashlib.sha256((prod/'CuePhys').read_bytes()).hexdigest())
assert plistlib.loads((prod/'Info.plist').read_bytes())['CFBundleIdentifier']==bid
subprocess.run(['codesign','--verify','--deep',prod],check=True)
details=device(ev/'connection.txt','info details')
assert all(t in details for t in ('Transport Type: localNetwork','Pairing State: paired','iPad (A16)'))
for i in range(50):
    apps=inventory('availability.txt')
    if 'com.youbilliards.lampcheck1212' not in apps:break
    if i==0:print('Other diagnostic in use; waiting for removal.')
    time.sleep(7)
else:raise RuntimeError('another device research in progress')
before=inventory('before.txt')
assert bid not in before and 'com.youbilliards.cuephys ' in before
unlocked('lock.txt')
def run(key):
    folder=ev/key
    folder.mkdir()
    args=read(proof/'args.json')+(['-fixed62'] if key=='third' else [])
    save(folder/'args.json',args)
    unlocked(key+'-lock.txt')
    device(folder/'launch.log','process launch','--terminate-existing','--json-output',str(folder/'launch.json'),bid,'--',*args,timeout=40)
    pid=read(folder/'launch.json')['result']['process']['processIdentifier']
    print('Started',key,pid)
    time.sleep(11)
    state=None
    for i in range(23):
        f=folder/('read'+str(i)+'.json')
        if i:time.sleep(3)
        try:pull(folder,'W51/direct.json',f)
        except subprocess.CalledProcessError:continue
        current=read(f)
        if current['pid']!=pid:continue
        if not state or current['status']!=state['status']:print(key,current['status'],len(current['samples']))
        state=current
        if state['status']not in ('entered','warm','half'):break
    assert state
    save(folder/'state.json',state)
    if state['status']=='complete':
        pull(folder,key,folder/'result')
        print('Saved',key,[z.name for z in (folder/'result').glob('*.png')])
    return state['status']
results={}
try:
    device(ev/'install.log','install app',str(prod),timeout=185)
    assert bid in inventory('installed.txt').split()
    for key in ('first','third'):
        results[key]=run(key)
        if 'thermal' in results[key]:break
finally:
    if bid in inventory('cleanup.txt').split():
        device(ev/'remove.log','uninstall app',bid,timeout=55)
    after=inventory('after.txt')
    save(ev/'close.json',dict(removed=bid not in after,inventory=after==before,results=results))
    print('cleanup',read(ev/'close.json'))
    assert bid not in after and before==after
assert results=={'first':'complete','third':'complete'}
