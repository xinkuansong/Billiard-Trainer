"""Launch the hands-on session separately from Instruments, with neither a timed exit nor injected shots."""
import hashlib,time,sys,subprocess,json
from pathlib import Path
h=Path(__file__).resolve().parent
a=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
assert a.name in ('manual','rack')
base=Path((a/'run.txt').read_text().strip())
ev=a/'device'
bid='com.youbilliards.w64rack' if a.name=='rack' else 'com.youbilliards.w63power'
src=(h.parent/'w55/device.py').read_text()
exec(src[src.index('def read('):src.index('def freeze()')])
assert (base/'evidence/manual.py').exists()
assert read(base/'evidence/app.json')['id']==bid and ('球迹 W64 满桌' if a.name=='rack' else '球迹 W63 手测') in (ev/'installed.txt').read_text()
unlocked('hands-lock.txt')
args=read(base/'evidence/args.json')+['-manual63']
verify='--check' in sys.argv
if a.name=='rack':
    args=[z for z in args if not z.startswith('-dailyClearance.fixture')]
    if verify:args.append('-verify64')
assert all(s in args for s in ['-daily.directRenderingTrial','-v50.inMemoryStore','-freeLayout.ephemeral','-v53.authenticatedProfileFixture'])
folder=ev/('check' if verify else 'hands')
folder.mkdir()
save(folder/'args.json',args)
device(folder/'launch.log','process launch','--terminate-existing','--json-output',str(folder/'launch.json'),bid,'--',*args,timeout=45)
pid=read(folder/'launch.json')['result']['process']['processIdentifier']
print('handed to user',pid)
time.sleep(10)
for i in range(18):
    f=folder/f'check{i}.json'
    try:pull(folder,'W51/direct.json',f)
    except subprocess.CalledProcessError:
        time.sleep(2)
        continue
    state=read(f)
    assert state['pid']==pid
    if verify and state['status']=='rack-result':
        print('break check',pid,state['startRack'],state['runner'],state['afterPhase'],state['afterBreak'])
        save(folder/'ready.json',state)
        pull(folder,'W63/block-1001.json',folder/'break.json')
        break
    if state['status']=='manual':
        print(state['status'],state['size'],state['rate'],state['msaa'],state['samples'][-1])
        save(folder/'ready.json',state)
        if a.name=='rack':assert len(state['startRack'])==16 and state['breakMode']
        assert state['direct'] and state['samples'][-1]['active'] and state['samples'][-1]['attached']
        break
    assert state['status'] in ('entered','rack-check'),state['status']
    time.sleep(2)
else:raise RuntimeError('No ready receipt yet')
