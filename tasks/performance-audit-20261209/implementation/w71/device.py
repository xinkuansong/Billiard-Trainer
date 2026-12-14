"""One owned installation and four launches, no retry of any arm. W55 process utilities only."""
from pathlib import Path
import sys,shutil,subprocess,time,hashlib,plistlib,json,os
assert __debug__
h=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
base=Path((out/'run.txt').read_text().strip())
proof=base/'evidence'
prod=base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
bid='com.youbilliards.w71native'
assert out.name=='performance-daily-wave71-20261214'
src=(h.parent/'w55/device.py').read_text()
exec(src[src.index('def read('):src.index('def freeze()')])
ev=out/'device'
ev.mkdir()
ref=out.parent/'performance-daily-wave66-20261214/device/shot'
baseline=read(ref/'state.json')
frozen=read(proof/'frozen.json')
assert read(base/'run.json')['hold'] and 'BUILD SUCCEEDED' in (proof/'build.log').read_text()
assert all(hashlib.sha256(Path(k).read_bytes()).hexdigest()==v for k,v in frozen['inputs'].items())
assert hashlib.sha256((proof/'probe.patch').read_bytes()).hexdigest()==frozen['overlaySHA']
assert read(proof/'app.json')==dict(id=bid,sha=hashlib.sha256((prod/'CuePhys').read_bytes()).hexdigest())
assert plistlib.loads((prod/'Info.plist').read_bytes())['CFBundleIdentifier']==bid
args=read(proof/'args.json')
assert args==read(ref/'args.json') and '-daily.directRenderingTrial' not in args
assert all(k in args for k in ('-native66','-v50.inMemoryStore','-dailyClearance.resetState','-v53.authenticatedProfileFixture','-freeLayout.ephemeral','-dailyClearance.fixture=recommendationFullTable'))
def safety(key):
    assert shutil.disk_usage(out).free>5*1024**3
    details=device(ev/(key+'-connection.txt'),'info details')
    assert all(t in details for t in ('Transport Type: localNetwork','Pairing State: paired','iPad (A16)','UDID: '+uid))
    unlocked(key+'-lock.txt')
safety('first')
before=inventory('before.txt')
assert bid not in before and 'com.youbilliards.cuephys ' in before and 'com.youbilliards.w64rack ' in before
subprocess.run(['codesign','--verify','--deep',prod],check=True)
pids=[]
start=[]
def drag(tag):
    safety(tag)
    assert bid in inventory(tag+'-installed.txt').split()
    folder=ev/tag
    folder.mkdir()
    which=tag[0]
    configured=args+['-w71Arm='+which]
    save(folder/'args.json',configured)
    device(folder/'launch.log','process launch','--terminate-existing','--json-output',str(folder/'launch.json'),bid,'--',*configured,timeout=45)
    pid=read(folder/'launch.json')['result']['process']['processIdentifier']
    print(tag,'native pid',pid,flush=True)
    assert pid not in pids and pid>0
    pids.append(pid)
    time.sleep(18)
    for i in range(10):
        f=folder/f'state{i}.json'
        pull(folder,'state66.json',f)
        s=read(f)
        assert s['pid']==pid
        if s['status'] not in ('entered','prepared'):break
        time.sleep(2)
    save(folder/'state.json',s)
    print(tag,s['status'],s.get('ready69',{}).get('shas'),flush=True)
    if s['status'] in ('done','aborted'):
        pull(folder,'block-'+str(pid)+'.json',folder/'block.json')
    if s['status']=='done':
        for win in ['start','end']:pull(folder,win+'-'+str(pid)+'.png',folder/(win+'.png'))
    assert s['status']=='done' and s['arm']==pid
    assert all(s[k]==baseline[k]for k in ['native','size','msaa','maxRate','choice','lights','lightState','children','keys65','closeup'])
    for k in ['start69','ready69','final69']:
        b=s[k]
        assert b['arm']==which and b['shas']==[frozen['B' if which=='B' else 'N']]
        assert len(b['slotBits'])==64 and b['capacity']==16 and b['lights']==2
        assert all(b[key]==frozen[key] for key in ('geometry','fragment'))
    assert sorted(s['ready69']['byBall'].values())==list(range(16))
    assert all(x['active'] and x['attached'] and x['thermal']==0 and not x['lowPower'] and x['charging']==1 for x in s['samples'])
    ready=s['samples'][1]
    assert ready['first'] and s['normal'] and s['fullPreview'] and not s['closeup']
    assert all(ready[k]==baseline['samples'][0][k] for k in ('board','velocity','target','shot','playing','moving','brightness'))
    steps=s['steps']
    assert not s['invalid'] and [z['index'] for z in steps]==list(range(1,80))
    assert [z['delta'] for z in steps]==frozen['inputBits'] and all(z['drag'] and z['first'] and z['free']for z in steps)
    assert s['begin']<=steps[0]['arrival']<steps[-1]['end']<s['lift']<=s['released']<=s['tick']
    if start:
        assert all(ready[k]==start[0]['samples'][1][k] for k in ('pose','aim','rate'))
        assert all(s[k]==start[0][k] for k in ('cameraFOV','surfY','eye','forward','cue'))
        assert [v['aim']for v in steps]==[v['aim']for v in start[0]['steps']]
        assert abs(ready['level']-start[0]['samples'][1]['level'])<=0.03
    start.append(s)
    b=read(folder/'block.json')
    assert b['events'] and not b['inputs']
    print(tag,'done',len(steps),'inputs',len(s['results71']),'solves',s['rest'],s['samples'][-1]['thermal'],flush=True)
assert frozen['order']==['A1','B1','B2','A2']
try:
    device(ev/'install.log','install app',str(prod),timeout=180)
    assert 'bundleID: '+bid in (ev/'install.log').read_text()
    for tag in frozen['order']:drag(tag)
finally:
    if (ev/'install.log').exists() and 'bundleID: '+bid in (ev/'install.log').read_text():
        if bid in inventory('cleanup.txt').split():device(ev/'remove.log','uninstall app',bid,timeout=60)
        after=inventory('after.txt')
        save(ev/'close.json',dict(removed=bid not in after,same=after==before))
        print(read(ev/'close.json'),flush=True)
        assert bid not in after
